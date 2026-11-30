import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:faunamap/core/constants/app_colors.dart';
import 'package:faunamap/data/local/daos/alerta_dao.dart';
import 'package:faunamap/data/local/daos/avistamiento_dao.dart';
import 'package:faunamap/data/local/daos/config_dao.dart';
import 'package:faunamap/data/local/daos/especie_dao.dart';
import 'package:faunamap/data/local/daos/usuario_dao.dart';
import 'package:faunamap/data/local/export_service.dart';
import 'package:faunamap/models/avistamiento_model.dart';
import 'package:faunamap/models/especie_model.dart';
import 'package:faunamap/models/usuario_model.dart';
import 'package:faunamap/shared/widgets/api_key_config_sheet.dart';
import 'package:faunamap/shared/widgets/status_badge.dart';

class PerfilScreen extends StatefulWidget {
  final String rolActual;

  const PerfilScreen({super.key, required this.rolActual});

  @override
  State<PerfilScreen> createState() => _PerfilScreenState();
}

class _PerfilScreenState extends State<PerfilScreen> {
  final UsuarioDao _usuarioDao = UsuarioDao();
  final AvistamientoDao _avistamientoDao = AvistamientoDao();
  final EspecieDao _especieDao = EspecieDao();
  final AlertaDao _alertaDao = AlertaDao();
  final ConfigDao _configDao = ConfigDao();
  final ExportService _exportService = ExportService();

  UsuarioModel? _usuario;
  List<AvistamientoModel> _misAvistamientos = [];
  Map<int, EspecieModel> _especiesPorId = {};
  ResumenSync _resumenSync = const ResumenSync(
    pendientes: 0,
    sincronizados: 0,
    total: 0,
  );
  String? _apiKeyGuardada;
  int _totalAlertas = 0;
  bool _soloValidadosExport = false;
  bool _sincronizando = false;
  bool _exportando = false;
  bool _cargando = true;
  String? _mensajeEntorno;

  @override
  void initState() {
    super.initState();
    _cargarPerfil();
  }

  String _calcularTitulo(int puntos) {
    if (puntos >= 1000) return 'Naturalista Experto';
    if (puntos >= 600) return 'Guardián de Biodiversidad';
    if (puntos >= 300) return 'Rastreador de Fauna';
    return 'Observador Curioso';
  }

  int _siguienteMeta(int puntos) {
    if (puntos < 300) return 300;
    if (puntos < 600) return 600;
    if (puntos < 1000) return 1000;
    return 1500;
  }

  String _enmascararClave(String? clave) {
    if (clave == null || clave.isEmpty) {
      return 'Sin configurar (solo modo offline)';
    }
    if (clave.length <= 10) return 'Configurada';
    final inicio = clave.substring(0, 6);
    final fin = clave.substring(clave.length - 4);
    return 'Activa ($inicio••••$fin)';
  }

  Future<void> _cargarPerfil() async {
    setState(() {
      _cargando = true;
      _mensajeEntorno = null;
    });

    if (kIsWeb) {
      setState(() {
        _cargando = false;
        _mensajeEntorno =
            'El perfil y las estadísticas se calculan desde SQLite (disponible en Android/APK).';
      });
      return;
    }

    try {
      final usuarioBase = await _usuarioDao.obtenerPorId('usr_01');
      final avistamientos = await _avistamientoDao.obtenerPorUsuario('usr_01');
      final especies = await _especieDao.obtenerTodas();
      final alertas = await _alertaDao.obtenerTodas();
      final resumenSync = await _exportService.obtenerResumenSync();
      final apiKey = await _configDao.obtenerGeminiApiKey();

      final validados =
          avistamientos.where((a) => a.estadoValidacion == 'validado').length;
      final avanzados = avistamientos.where((a) => a.habitat != null).length;

      final puntosCalculados = 380 +
          (avistamientos.length * 25) +
          (validados * 50) +
          (avanzados * 15) +
          (alertas.length * 30);
      final tituloCalculado = _calcularTitulo(puntosCalculados);

      if (usuarioBase != null &&
          (usuarioBase.puntos != puntosCalculados ||
              usuarioBase.titulo != tituloCalculado)) {
        await _usuarioDao.actualizarProgreso(
          id: usuarioBase.id,
          puntos: puntosCalculados,
          titulo: tituloCalculado,
        );
      }

      if (!mounted) return;
      setState(() {
        _usuario = usuarioBase != null
            ? UsuarioModel(
                id: usuarioBase.id,
                nombre: usuarioBase.nombre,
                correo: usuarioBase.correo,
                rol: widget.rolActual,
                puntos: puntosCalculados,
                titulo: tituloCalculado,
              )
            : null;
        _misAvistamientos = avistamientos;
        _especiesPorId = {
          for (final e in especies)
            if (e.id != null) e.id!: e,
        };
        _totalAlertas = alertas.length;
        _resumenSync = resumenSync;
        _apiKeyGuardada = apiKey;
        _cargando = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _cargando = false;
        _mensajeEntorno = 'Error al cargar perfil: $e';
      });
    }
  }

  Future<void> _abrirAjustesApiKey() async {
    final cambio = await mostrarConfiguracionApiKey(context);
    if (cambio == true && mounted) {
      await _cargarPerfil();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Configuración de Gemini AI actualizada.'),
        ),
      );
    }
  }

  Future<void> _sincronizarAhora() async {
    if (_sincronizando || _resumenSync.pendientes == 0) return;

    setState(() => _sincronizando = true);
    final actualizados = await _exportService.sincronizarPendientes();
    if (!mounted) return;

    setState(() => _sincronizando = false);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          '$actualizados registro(s) marcados como sincronizados.',
        ),
      ),
    );
    await _cargarPerfil();
  }

  Future<void> _exportarDatos(String formato) async {
    if (_exportando) return;
    setState(() => _exportando = true);

    try {
      final contenido = formato == 'csv'
          ? await _exportService.exportarCsvDarwinCore(
              rolUsuario: widget.rolActual,
              soloValidados: _soloValidadosExport,
            )
          : await _exportService.exportarJson(
              rolUsuario: widget.rolActual,
              soloValidados: _soloValidadosExport,
            );

      if (!mounted) return;
      setState(() => _exportando = false);

      final messenger = ScaffoldMessenger.of(context);
      await showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        showDragHandle: true,
        builder: (modalContext) {
          return Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 20),
            child: SizedBox(
              height: MediaQuery.of(modalContext).size.height * 0.7,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    formato == 'csv'
                        ? 'Exportación CSV (Darwin Core)'
                        : 'Exportación JSON Científica',
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                      color: AppColors.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Privacidad GPS aplicada según rol: ${widget.rolActual.toUpperCase()}'
                    '${_soloValidadosExport ? ' • Solo validados' : ' • Todos los registros'}',
                    style: const TextStyle(
                      fontSize: 12,
                      color: AppColors.textSecondary,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Expanded(
                    child: Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: Colors.grey.shade100,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: Colors.grey.shade300),
                      ),
                      child: SingleChildScrollView(
                        child: SelectableText(
                          contenido,
                          style: const TextStyle(
                            fontFamily: 'monospace',
                            fontSize: 11.5,
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton.icon(
                      onPressed: () async {
                        await Clipboard.setData(ClipboardData(text: contenido));
                        if (!modalContext.mounted) return;
                        Navigator.pop(modalContext);
                        messenger.showSnackBar(
                          SnackBar(
                            content: Text(
                              '${formato.toUpperCase()} copiado al portapapeles.',
                            ),
                          ),
                        );
                      },
                      icon: const Icon(Icons.copy_rounded),
                      label: Text('Copiar ${formato.toUpperCase()}'),
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      );
    } catch (e) {
      if (!mounted) return;
      setState(() => _exportando = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error al exportar: $e')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_cargando) {
      return const Center(child: CircularProgressIndicator());
    }

    if (_mensajeEntorno != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(
            _mensajeEntorno!,
            textAlign: TextAlign.center,
            style: const TextStyle(color: AppColors.textSecondary),
          ),
        ),
      );
    }

    final usuario = _usuario;
    final puntos = usuario?.puntos ?? 0;
    final meta = _siguienteMeta(puntos);
    final progreso = (puntos / meta).clamp(0.0, 1.0);

    final validados =
        _misAvistamientos.where((a) => a.estadoValidacion == 'validado').length;
    final especiesUnicas = _misAvistamientos
        .where((a) => a.especieId != null)
        .map((a) => a.especieId!)
        .toSet()
        .length;
    final gruposUnicos = _misAvistamientos
        .where(
            (a) => a.especieId != null && _especiesPorId[a.especieId!] != null)
        .map((a) => _especiesPorId[a.especieId!]!.grupoBiologico)
        .toSet()
        .length;
    final tieneAvanzado = _misAvistamientos.any((a) => a.habitat != null);
    final tieneClaveIa = _apiKeyGuardada != null && _apiKeyGuardada!.isNotEmpty;

    return RefreshIndicator(
      onRefresh: _cargarPerfil,
      child: ListView(
        padding: const EdgeInsets.all(14),
        children: [
          // Tarjeta de perfil y nivel
          Card(
            color: AppColors.primary,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
            ),
            child: Padding(
              padding: const EdgeInsets.all(18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      CircleAvatar(
                        radius: 26,
                        backgroundColor: Colors.white.withValues(alpha: 0.18),
                        child: Icon(
                          widget.rolActual == 'experto'
                              ? Icons.verified_user
                              : Icons.person,
                          color: Colors.white,
                          size: 28,
                        ),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              usuario?.nombre ?? 'Usuario local',
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 18,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            Text(
                              usuario?.correo ?? '',
                              style: TextStyle(
                                color: Colors.white.withValues(alpha: 0.8),
                                fontSize: 12,
                              ),
                            ),
                            const SizedBox(height: 6),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 3,
                              ),
                              decoration: BoxDecoration(
                                color: Colors.white.withValues(alpha: 0.18),
                                borderRadius: BorderRadius.circular(20),
                              ),
                              child: Text(
                                '${usuario?.titulo ?? 'Observador'} • ${widget.rolActual.toUpperCase()}',
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 11,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        '$puntos pts',
                        style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.bold,
                          fontSize: 15,
                        ),
                      ),
                      Text(
                        'Siguiente rango: $meta pts',
                        style: TextStyle(
                          color: Colors.white.withValues(alpha: 0.8),
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(8),
                    child: LinearProgressIndicator(
                      value: progreso,
                      minHeight: 8,
                      backgroundColor: Colors.white.withValues(alpha: 0.22),
                      valueColor: const AlwaysStoppedAnimation<Color>(
                        AppColors.accent,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),

          const SizedBox(height: 14),

          // Estadísticas reales desde SQLite
          Row(
            children: [
              Expanded(
                child: _MetricCard(
                  valor: '${_misAvistamientos.length}',
                  etiqueta: 'Avistamientos',
                  icono: Icons.camera_alt_outlined,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _MetricCard(
                  valor: '$validados',
                  etiqueta: 'Validados',
                  icono: Icons.verified_outlined,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: _MetricCard(
                  valor: '$especiesUnicas',
                  etiqueta: 'Especies únicas',
                  icono: Icons.pets_outlined,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _MetricCard(
                  valor: '$_totalAlertas',
                  etiqueta: 'Alertas CDMB',
                  icono: Icons.warning_amber_outlined,
                ),
              ),
            ],
          ),

          const SizedBox(height: 16),

          // Ajustes de IA (Gemini API Key por usuario)
          Card(
            color: AppColors.surface,
            elevation: 0.4,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
              side: BorderSide(color: Colors.grey.shade200),
            ),
            child: ListTile(
              leading: Icon(
                Icons.key_outlined,
                color: tieneClaveIa ? AppColors.validado : AppColors.primary,
              ),
              title: const Text(
                'Ajustes de IA (Gemini API Key)',
                style: TextStyle(fontWeight: FontWeight.w600, fontSize: 14),
              ),
              subtitle: Text(
                _enmascararClave(_apiKeyGuardada),
                style: const TextStyle(fontSize: 12),
              ),
              trailing: TextButton(
                onPressed: _abrirAjustesApiKey,
                child: Text(tieneClaveIa ? 'Cambiar' : 'Configurar'),
              ),
            ),
          ),

          const SizedBox(height: 12),

          // Estado y gestor de sincronización Offline-First
          Card(
            color: AppColors.surface,
            elevation: 0.4,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
              side: BorderSide(color: Colors.grey.shade200),
            ),
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Row(
                children: [
                  Icon(
                    _resumenSync.pendientes == 0
                        ? Icons.cloud_done_outlined
                        : Icons.cloud_upload_outlined,
                    color: _resumenSync.pendientes == 0
                        ? AppColors.validado
                        : AppColors.discrepancia,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Cola Offline-First (SQLite)',
                          style: TextStyle(
                            fontWeight: FontWeight.w600,
                            fontSize: 14,
                          ),
                        ),
                        Text(
                          _resumenSync.pendientes == 0
                              ? 'Al día • ${_resumenSync.sincronizados} sincronizado(s)'
                              : '${_resumenSync.pendientes} pendiente(s) • ${_resumenSync.sincronizados} sincronizado(s)',
                          style: const TextStyle(
                            fontSize: 12,
                            color: AppColors.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (_resumenSync.pendientes > 0)
                    FilledButton.tonal(
                      onPressed: _sincronizando ? null : _sincronizarAhora,
                      child: Text(
                        _sincronizando ? 'Enviando...' : 'Sincronizar',
                      ),
                    ),
                ],
              ),
            ),
          ),

          const SizedBox(height: 12),

          // Exportación científica Darwin Core / JSON
          Card(
            color: AppColors.surface,
            elevation: 0.4,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
              side: BorderSide(color: Colors.grey.shade200),
            ),
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Row(
                    children: [
                      Icon(
                        Icons.dataset_outlined,
                        color: AppColors.primary,
                      ),
                      SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'Exportación científica (Darwin Core)',
                          style: TextStyle(
                            fontWeight: FontWeight.w600,
                            fontSize: 14,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  const Text(
                    'Genera datos compatibles con SiB Colombia / QGIS aplicando automáticamente las reglas de privacidad GPS.',
                    style: TextStyle(
                      fontSize: 12,
                      color: AppColors.textSecondary,
                    ),
                  ),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    dense: true,
                    title: const Text(
                      'Exportar solo registros validados',
                      style: TextStyle(fontSize: 13),
                    ),
                    value: _soloValidadosExport,
                    onChanged: (val) =>
                        setState(() => _soloValidadosExport = val),
                  ),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed:
                              _exportando ? null : () => _exportarDatos('csv'),
                          icon:
                              const Icon(Icons.table_chart_outlined, size: 18),
                          label: const Text('CSV'),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed:
                              _exportando ? null : () => _exportarDatos('json'),
                          icon: const Icon(Icons.code_rounded, size: 18),
                          label: const Text('JSON'),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),

          const SizedBox(height: 16),

          // Insignias de gamificación
          const Text(
            'Insignias de ciencia ciudadana',
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.bold,
              color: AppColors.textPrimary,
            ),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _InsigniaChip(
                titulo: 'Primer Registro',
                desbloqueada: _misAvistamientos.isNotEmpty,
                icono: Icons.flag_outlined,
              ),
              _InsigniaChip(
                titulo: 'Dato Validado',
                desbloqueada: validados > 0,
                icono: Icons.fact_check_outlined,
              ),
              _InsigniaChip(
                titulo: 'Diversidad ($gruposUnicos grupos)',
                desbloqueada: gruposUnicos >= 2,
                icono: Icons.eco_outlined,
              ),
              _InsigniaChip(
                titulo: 'Registro Científico',
                desbloqueada: tieneAvanzado,
                icono: Icons.science_outlined,
              ),
              _InsigniaChip(
                titulo: 'Protector Ambiental',
                desbloqueada: _totalAlertas > 0,
                icono: Icons.health_and_safety_outlined,
              ),
            ],
          ),

          const SizedBox(height: 18),

          // Historial reciente del usuario
          Text(
            'Mis registros recientes (${_misAvistamientos.length})',
            style: const TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.bold,
              color: AppColors.textPrimary,
            ),
          ),
          const SizedBox(height: 8),
          if (_misAvistamientos.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 16),
              child: Text(
                'Aún no tienes avistamientos registrados. Crea uno desde la pestaña Capturar.',
                style: TextStyle(color: AppColors.textSecondary, fontSize: 13),
              ),
            )
          else
            ..._misAvistamientos.take(5).map((av) {
              final especie =
                  av.especieId != null ? _especiesPorId[av.especieId!] : null;
              return Card(
                margin: const EdgeInsets.only(bottom: 8),
                color: AppColors.surface,
                elevation: 0.4,
                child: ListTile(
                  title: Text(
                    especie?.nombreComun ?? 'Especie por identificar',
                    style: const TextStyle(
                      fontWeight: FontWeight.w600,
                      fontSize: 14,
                    ),
                  ),
                  subtitle: Text(
                    'Tipo: ${av.tipoRegistro} • Sync: ${av.syncStatus}',
                    style: const TextStyle(fontSize: 12),
                  ),
                  trailing: StatusBadge(
                    label: av.estadoValidacion.toUpperCase(),
                    color: av.estadoValidacion == 'validado'
                        ? AppColors.validado
                        : AppColors.pendiente,
                  ),
                ),
              );
            }),
        ],
      ),
    );
  }
}

class _MetricCard extends StatelessWidget {
  final String valor;
  final String etiqueta;
  final IconData icono;

  const _MetricCard({
    required this.valor,
    required this.etiqueta,
    required this.icono,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      color: AppColors.surface,
      elevation: 0.4,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: Colors.grey.shade200),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 12),
        child: Row(
          children: [
            Icon(icono, color: AppColors.primaryLight, size: 22),
            const SizedBox(width: 10),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  valor,
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    color: AppColors.textPrimary,
                  ),
                ),
                Text(
                  etiqueta,
                  style: const TextStyle(
                    fontSize: 11,
                    color: AppColors.textSecondary,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _InsigniaChip extends StatelessWidget {
  final String titulo;
  final bool desbloqueada;
  final IconData icono;

  const _InsigniaChip({
    required this.titulo,
    required this.desbloqueada,
    required this.icono,
  });

  @override
  Widget build(BuildContext context) {
    final color = desbloqueada ? AppColors.primary : Colors.grey;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
      decoration: BoxDecoration(
        color: desbloqueada
            ? AppColors.primary.withValues(alpha: 0.12)
            : Colors.grey.shade200,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: desbloqueada
              ? AppColors.primary.withValues(alpha: 0.4)
              : Colors.grey.shade300,
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            desbloqueada ? icono : Icons.lock_outline,
            size: 15,
            color: color,
          ),
          const SizedBox(width: 6),
          Text(
            titulo,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: color,
            ),
          ),
        ],
      ),
    );
  }
}
