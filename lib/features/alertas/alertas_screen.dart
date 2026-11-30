import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:faunamap/core/constants/app_colors.dart';
import 'package:faunamap/data/local/daos/alerta_dao.dart';
import 'package:faunamap/data/local/daos/avistamiento_dao.dart';
import 'package:faunamap/data/local/daos/especie_dao.dart';
import 'package:faunamap/models/alerta_model.dart';
import 'package:faunamap/models/avistamiento_model.dart';
import 'package:faunamap/models/especie_model.dart';
import 'package:faunamap/shared/widgets/status_badge.dart';

class AlertasScreen extends StatefulWidget {
  const AlertasScreen({super.key});

  @override
  State<AlertasScreen> createState() => _AlertasScreenState();
}

class _AlertasScreenState extends State<AlertasScreen> {
  final AlertaDao _alertaDao = AlertaDao();
  final AvistamientoDao _avistamientoDao = AvistamientoDao();
  final EspecieDao _especieDao = EspecieDao();

  List<AlertaModel> _alertas = [];
  Map<String, AvistamientoModel> _avistamientosPorId = {};
  Map<int, EspecieModel> _especiesPorId = {};
  bool _cargando = true;
  String? _mensajeEntorno;

  @override
  void initState() {
    super.initState();
    _cargarDatos();
  }

  Future<void> _cargarDatos() async {
    setState(() {
      _cargando = true;
      _mensajeEntorno = null;
    });

    if (kIsWeb) {
      setState(() {
        _cargando = false;
        _mensajeEntorno =
            'Las alertas ambientales se almacenan en SQLite (disponible en Android/APK).';
      });
      return;
    }

    try {
      final alertas = await _alertaDao.obtenerTodas();
      final avistamientos = await _avistamientoDao.obtenerTodos();
      final especies = await _especieDao.obtenerTodas();

      if (!mounted) return;
      setState(() {
        _alertas = alertas;
        _avistamientosPorId = {for (final a in avistamientos) a.id: a};
        _especiesPorId = {
          for (final e in especies)
            if (e.id != null) e.id!: e,
        };
        _cargando = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _cargando = false;
        _mensajeEntorno = 'Error al cargar alertas: $e';
      });
    }
  }

  String _generarTextoReporte(AlertaModel alerta) {
    final av = _avistamientosPorId[alerta.avistamientoId];
    final especie =
        av?.especieId != null ? _especiesPorId[av!.especieId!] : null;

    final nombreEspecie = especie != null
        ? '${especie.nombreComun} (${especie.nombreCientifico ?? 'Sin nombre científico'})'
        : 'Por identificar';
    final coordenadas = (av?.latitud != null && av?.longitud != null)
        ? '${av!.latitud!.toStringAsFixed(5)}, ${av.longitud!.toStringAsFixed(5)}'
        : 'No registradas';

    return '''
REPORTE DE ALERTA DE FAUNA SILVESTRE (CDMB / POLICÍA AMBIENTAL)
---------------------------------------------------------------
ID Alerta: ${alerta.id}
Tipo de alerta: ${alerta.tipoAlerta.toUpperCase()}
Riesgo inmediato: ${alerta.riesgoInmediato ? 'SÍ - ATENCIÓN PRIORITARIA' : 'No'}
Estado del caso: ${alerta.estado.toUpperCase()}
Fecha/Hora registro: ${av?.fechaHora ?? 'No disponible'}
Especie preliminar: $nombreEspecie
Coordenadas GPS: $coordenadas
Sector / Referencia: ${alerta.sectorReferencia ?? 'No especificado'}
Observaciones: ${av?.notas ?? 'Sin notas adicionales'}
Contacto reportante: ${alerta.contactoReportante ?? 'No suministrado'}
''';
  }

  void _mostrarReporte(AlertaModel alerta) {
    final reporte = _generarTextoReporte(alerta);

    showDialog(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Reporte para Autoridades'),
        content: SingleChildScrollView(
          child: SelectableText(
            reporte,
            style: const TextStyle(fontFamily: 'monospace', fontSize: 12),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Cerrar'),
          ),
          FilledButton.icon(
            onPressed: () async {
              final messenger = ScaffoldMessenger.of(context);
              final navigator = Navigator.of(dialogContext);
              await Clipboard.setData(ClipboardData(text: reporte));
              if (alerta.estado == 'abierta') {
                await _alertaDao.actualizarEstado(alerta.id, 'remitida');
              }
              navigator.pop();
              await _cargarDatos();
              messenger.showSnackBar(
                const SnackBar(
                  content: Text(
                    'Reporte copiado al portapapeles y marcado como remitido.',
                  ),
                ),
              );
            },
            icon: const Icon(Icons.copy),
            label: const Text('Copiar reporte'),
          ),
        ],
      ),
    );
  }

  Future<void> _abrirFormularioAlerta() async {
    if (kIsWeb) return;

    final sectorController = TextEditingController();
    final contactoController = TextEditingController();
    final notasController = TextEditingController();

    String? avistamientoSeleccionadoId = _avistamientosPorId.keys.isNotEmpty
        ? _avistamientosPorId.keys.first
        : null;
    String tipoAlerta = 'herido';
    bool riesgoInmediato = true;
    bool guardando = false;

    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (modalContext) {
        return StatefulBuilder(
          builder: (modalContext, setModalState) {
            return Padding(
              padding: EdgeInsets.fromLTRB(
                20,
                4,
                20,
                MediaQuery.of(modalContext).viewInsets.bottom + 24,
              ),
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Nueva alerta ambiental',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                        color: AppColors.alertaUrgente,
                      ),
                    ),
                    const SizedBox(height: 6),
                    const Text(
                      'No manipule al animal. Registre la situación desde una distancia segura.',
                      style: TextStyle(
                        fontSize: 12,
                        color: AppColors.textSecondary,
                      ),
                    ),
                    const SizedBox(height: 14),
                    DropdownButtonFormField<String?>(
                      initialValue: avistamientoSeleccionadoId,
                      decoration: const InputDecoration(
                        labelText: 'Avistamiento asociado',
                        border: OutlineInputBorder(),
                      ),
                      items: [
                        const DropdownMenuItem<String?>(
                          value: null,
                          child: Text('Crear registro rápido de emergencia'),
                        ),
                        ..._avistamientosPorId.values.map((av) {
                          final esp = av.especieId != null
                              ? _especiesPorId[av.especieId!]?.nombreComun
                              : 'Sin identificar';
                          return DropdownMenuItem<String?>(
                            value: av.id,
                            child: Text('$esp (${av.id})'),
                          );
                        }),
                      ],
                      onChanged: (val) {
                        setModalState(() => avistamientoSeleccionadoId = val);
                      },
                    ),
                    const SizedBox(height: 12),
                    DropdownButtonFormField<String>(
                      initialValue: tipoAlerta,
                      decoration: const InputDecoration(
                        labelText: 'Tipo de alerta',
                        border: OutlineInputBorder(),
                      ),
                      items: const [
                        DropdownMenuItem(
                          value: 'herido',
                          child: Text('Animal herido'),
                        ),
                        DropdownMenuItem(
                          value: 'atrapado',
                          child: Text('Animal atrapado'),
                        ),
                        DropdownMenuItem(
                          value: 'cautiverio',
                          child: Text('Fauna en cautiverio'),
                        ),
                        DropdownMenuItem(
                          value: 'trafico',
                          child: Text('Posible tráfico ilegal'),
                        ),
                        DropdownMenuItem(
                          value: 'riesgo',
                          child: Text('Riesgo para comunidad o fauna'),
                        ),
                      ],
                      onChanged: (val) {
                        if (val != null) {
                          setModalState(() => tipoAlerta = val);
                        }
                      },
                    ),
                    const SizedBox(height: 8),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text('Requiere atención inmediata'),
                      value: riesgoInmediato,
                      activeThumbColor: AppColors.alertaUrgente,
                      onChanged: (val) {
                        setModalState(() => riesgoInmediato = val);
                      },
                    ),
                    TextField(
                      controller: sectorController,
                      decoration: const InputDecoration(
                        labelText: 'Municipio, sector y referencia',
                        hintText: 'Ej. Bucaramanga, vía al norte, km 2...',
                        border: OutlineInputBorder(),
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: contactoController,
                      decoration: const InputDecoration(
                        labelText: 'Medio de contacto del reportante',
                        hintText: 'Teléfono o correo (uso confidencial)',
                        border: OutlineInputBorder(),
                      ),
                    ),
                    if (avistamientoSeleccionadoId == null) ...[
                      const SizedBox(height: 12),
                      TextField(
                        controller: notasController,
                        maxLines: 2,
                        decoration: const InputDecoration(
                          labelText: 'Descripción breve del hallazgo',
                          border: OutlineInputBorder(),
                        ),
                      ),
                    ],
                    const SizedBox(height: 18),
                    SizedBox(
                      width: double.infinity,
                      height: 46,
                      child: FilledButton.icon(
                        style: FilledButton.styleFrom(
                          backgroundColor: AppColors.alertaUrgente,
                        ),
                        onPressed: guardando
                            ? null
                            : () async {
                                final sector = sectorController.text.trim();
                                if (sector.isEmpty) {
                                  ScaffoldMessenger.of(modalContext)
                                      .showSnackBar(
                                    const SnackBar(
                                      content: Text(
                                        'Indica el sector o referencia del lugar.',
                                      ),
                                    ),
                                  );
                                  return;
                                }

                                setModalState(() => guardando = true);
                                final navigator = Navigator.of(modalContext);
                                final ahora = DateTime.now();

                                String avId = avistamientoSeleccionadoId ??
                                    'av_alerta_${ahora.millisecondsSinceEpoch}';

                                if (avistamientoSeleccionadoId == null) {
                                  final avRapido = AvistamientoModel(
                                    id: avId,
                                    usuarioId: 'usr_01',
                                    latitud: 7.11935,
                                    longitud: -73.12274,
                                    origenGps: 'manual',
                                    fechaHora: ahora.toIso8601String(),
                                    estadoAparente: tipoAlerta == 'herido' ||
                                            tipoAlerta == 'atrapado'
                                        ? tipoAlerta
                                        : 'desconocido',
                                    contexto: 'rescate',
                                    notas: notasController.text.trim().isEmpty
                                        ? 'Registro rápido creado desde módulo de alertas.'
                                        : notasController.text.trim(),
                                  );
                                  await _avistamientoDao
                                      .guardarAvistamientoConEvidencias(
                                    avRapido,
                                    [],
                                  );
                                }

                                final nuevaAlerta = AlertaModel(
                                  id: 'alt_${ahora.millisecondsSinceEpoch}',
                                  avistamientoId: avId,
                                  tipoAlerta: tipoAlerta,
                                  riesgoInmediato: riesgoInmediato,
                                  sectorReferencia: sector,
                                  contactoReportante:
                                      contactoController.text.trim().isEmpty
                                          ? null
                                          : contactoController.text.trim(),
                                  estado: 'abierta',
                                );

                                await _alertaDao.guardarAlerta(nuevaAlerta);
                                navigator.pop();
                                await _cargarDatos();
                              },
                        icon: const Icon(Icons.warning_amber_rounded),
                        label: Text(
                          guardando ? 'Guardando...' : 'Registrar alerta',
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );

    sectorController.dispose();
    contactoController.dispose();
    notasController.dispose();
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

    return Scaffold(
      backgroundColor: AppColors.background,
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: AppColors.alertaUrgente,
        foregroundColor: Colors.white,
        onPressed: _abrirFormularioAlerta,
        icon: const Icon(Icons.add_alert),
        label: const Text('Nueva alerta'),
      ),
      body: _alertas.isEmpty
          ? const Center(
              child: Padding(
                padding: EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.health_and_safety_outlined,
                      size: 54,
                      color: AppColors.accent,
                    ),
                    SizedBox(height: 12),
                    Text(
                      'No hay alertas ambientales registradas',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    SizedBox(height: 6),
                    Text(
                      'Usa el botón inferior para reportar fauna herida, atrapada o en riesgo.',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: AppColors.textSecondary),
                    ),
                  ],
                ),
              ),
            )
          : RefreshIndicator(
              onRefresh: _cargarDatos,
              child: ListView.builder(
                padding: const EdgeInsets.fromLTRB(12, 12, 12, 84),
                itemCount: _alertas.length,
                itemBuilder: (context, index) {
                  final alerta = _alertas[index];
                  return Card(
                    margin: const EdgeInsets.only(bottom: 12),
                    color: AppColors.surface,
                    elevation: 0.5,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                      side: BorderSide(
                        color: alerta.riesgoInmediato
                            ? AppColors.alertaUrgente.withValues(alpha: 0.45)
                            : Colors.grey.shade200,
                      ),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.all(14),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              StatusBadge(
                                label: alerta.tipoAlerta.toUpperCase(),
                                color: AppColors.alertaUrgente,
                                icon: Icons.warning_amber_rounded,
                              ),
                              StatusBadge(
                                label: alerta.estado.toUpperCase(),
                                color: alerta.estado == 'remitida'
                                    ? AppColors.validado
                                    : AppColors.discrepancia,
                              ),
                            ],
                          ),
                          const SizedBox(height: 10),
                          if (alerta.riesgoInmediato)
                            const Padding(
                              padding: EdgeInsets.only(bottom: 4),
                              child: Text(
                                'ATENCIÓN INMEDIATA REQUERIDA',
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.bold,
                                  color: AppColors.alertaUrgente,
                                ),
                              ),
                            ),
                          Text(
                            'Sector: ${alerta.sectorReferencia ?? 'No especificado'}',
                            style: const TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            'Avistamiento vinculado: ${alerta.avistamientoId}',
                            style: const TextStyle(
                              fontSize: 12,
                              color: AppColors.textSecondary,
                            ),
                          ),
                          const SizedBox(height: 10),
                          Align(
                            alignment: Alignment.centerRight,
                            child: OutlinedButton.icon(
                              onPressed: () => _mostrarReporte(alerta),
                              icon: const Icon(Icons.description_outlined),
                              label: const Text('Generar reporte CDMB'),
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
    );
  }
}
