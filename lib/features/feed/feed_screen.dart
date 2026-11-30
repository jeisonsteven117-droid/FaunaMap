import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:faunamap/core/constants/app_colors.dart';
import 'package:faunamap/core/constants/app_strings.dart';
import 'package:faunamap/core/utils/privacy_helper.dart';
import 'package:faunamap/data/local/daos/avistamiento_dao.dart';
import 'package:faunamap/data/local/daos/comentario_dao.dart';
import 'package:faunamap/data/local/daos/especie_dao.dart';
import 'package:faunamap/models/avistamiento_model.dart';
import 'package:faunamap/models/especie_model.dart';
import 'package:faunamap/models/evidencia_model.dart';
import 'package:faunamap/shared/widgets/comentarios_sheet.dart';
import 'package:faunamap/shared/widgets/status_badge.dart';

class FeedScreen extends StatefulWidget {
  final String rolActual;

  const FeedScreen({super.key, required this.rolActual});

  @override
  State<FeedScreen> createState() => _FeedScreenState();
}

class _FeedScreenState extends State<FeedScreen> {
  final AvistamientoDao _avistamientoDao = AvistamientoDao();
  final EspecieDao _especieDao = EspecieDao();
  final ComentarioDao _comentarioDao = ComentarioDao();

  List<AvistamientoModel> _avistamientos = [];
  Map<int, EspecieModel> _especiesPorId = {};
  Map<String, List<EvidenciaModel>> _evidenciasPorAvistamiento = {};
  Map<String, int> _conteoComentarios = {};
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
            'SQLite funciona en dispositivos Android/APK. Compila el APK para probar lectura y escritura local.';
      });
      return;
    }

    try {
      final especies = await _especieDao.obtenerTodas();
      final avistamientos = await _avistamientoDao.obtenerTodos();

      final Map<String, List<EvidenciaModel>> mapaEvidencias = {};
      final Map<String, int> mapaComentarios = {};
      for (final av in avistamientos) {
        mapaEvidencias[av.id] = await _avistamientoDao.obtenerEvidencias(av.id);
        mapaComentarios[av.id] = await _comentarioDao.contarPorAvistamiento(
          av.id,
        );
      }

      if (!mounted) return;
      setState(() {
        _especiesPorId = {
          for (final e in especies)
            if (e.id != null) e.id!: e,
        };
        _evidenciasPorAvistamiento = mapaEvidencias;
        _conteoComentarios = mapaComentarios;
        _avistamientos = avistamientos;
        _cargando = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _cargando = false;
        _mensajeEntorno = 'Error al leer SQLite: $e';
      });
    }
  }

  Future<void> _abrirComentarios(
    AvistamientoModel av,
    EspecieModel? especie,
  ) async {
    if (kIsWeb) return;

    await mostrarComentariosAvistamiento(
      context,
      avistamientoId: av.id,
      rolActual: widget.rolActual,
      tituloAvistamiento: especie?.nombreComun ?? 'Por identificar',
    );

    final totalActualizado = await _comentarioDao.contarPorAvistamiento(av.id);
    if (!mounted) return;
    setState(() {
      _conteoComentarios[av.id] = totalActualizado;
    });
  }

  Future<void> _crearRegistroDePrueba() async {
    if (kIsWeb || _especiesPorId.isEmpty) return;

    final especiesLista = _especiesPorId.values.toList();
    final especie = especiesLista[_avistamientos.length % especiesLista.length];

    final nuevo = AvistamientoModel(
      id: 'av_${DateTime.now().millisecondsSinceEpoch}',
      usuarioId: 'usr_01',
      especieId: especie.id,
      latitud: 7.11935,
      longitud: -73.12274,
      origenGps: 'vivo',
      fechaHora: DateTime.now().toIso8601String(),
      tipoRegistro: 'animal_vivo',
      habitat: 'Zona urbana / borde de escarpa',
      notas: 'Registro guardado localmente en SQLite.',
      estadoValidacion: 'pendiente',
    );

    await _avistamientoDao.guardarAvistamientoConEvidencias(nuevo, []);
    await _cargarDatos();
  }

  Color _colorValidacion(String estado) {
    switch (estado) {
      case 'validado':
        return AppColors.validado;
      case 'rechazado':
        return AppColors.alertaUrgente;
      case 'discrepancia':
        return AppColors.discrepancia;
      default:
        return AppColors.pendiente;
    }
  }

  void _abrirFotoPantallaCompleta(String rutaLocal) {
    final archivo = File(rutaLocal);
    if (!archivo.existsSync()) return;

    showDialog(
      context: context,
      builder: (dialogContext) => Dialog(
        backgroundColor: Colors.black,
        insetPadding: const EdgeInsets.all(12),
        child: Stack(
          children: [
            InteractiveViewer(
              minScale: 0.8,
              maxScale: 4.0,
              child: Center(
                child: Image.file(archivo, fit: BoxFit.contain),
              ),
            ),
            Positioned(
              top: 8,
              right: 8,
              child: IconButton(
                onPressed: () => Navigator.pop(dialogContext),
                icon: const Icon(Icons.close, color: Colors.white),
                style: IconButton.styleFrom(backgroundColor: Colors.black54),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _construirGaleriaFotos(List<EvidenciaModel> evidencias) {
    final fotosValidas =
        evidencias.where((e) => File(e.rutaLocal).existsSync()).toList();

    if (fotosValidas.isEmpty) return const SizedBox.shrink();

    if (fotosValidas.length == 1) {
      final ruta = fotosValidas.first.rutaLocal;
      return Padding(
        padding: const EdgeInsets.only(top: 10),
        child: GestureDetector(
          onTap: () => _abrirFotoPantallaCompleta(ruta),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(12),
            child: Image.file(
              File(ruta),
              height: 200,
              width: double.infinity,
              fit: BoxFit.cover,
            ),
          ),
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.only(top: 10),
      child: SizedBox(
        height: 185,
        child: ListView.separated(
          scrollDirection: Axis.horizontal,
          itemCount: fotosValidas.length,
          separatorBuilder: (_, __) => const SizedBox(width: 8),
          itemBuilder: (context, idx) {
            final ruta = fotosValidas[idx].rutaLocal;
            return GestureDetector(
              onTap: () => _abrirFotoPantallaCompleta(ruta),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: Image.file(
                  File(ruta),
                  width: 240,
                  height: 185,
                  fit: BoxFit.cover,
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  void _mostrarFichaEspecie(EspecieModel especie) {
    showModalBottomSheet(
      context: context,
      showDragHandle: true,
      builder: (context) {
        return Padding(
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                especie.nombreComun,
                style: const TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                  color: AppColors.textPrimary,
                ),
              ),
              if (especie.nombreCientifico != null)
                Text(
                  especie.nombreCientifico!,
                  style: const TextStyle(
                    fontStyle: FontStyle.italic,
                    color: AppColors.textSecondary,
                  ),
                ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  StatusBadge(
                    label: especie.grupoBiologico,
                    color: AppColors.primaryLight,
                  ),
                  StatusBadge(
                    label: especie.estadoConservacion.toUpperCase(),
                    color: AppColors.colorPorConservacion(
                      especie.estadoConservacion,
                    ),
                  ),
                  StatusBadge(
                    label: 'GPS: ${especie.nivelPrivacidadGps}',
                    color: AppColors.textSecondary,
                    icon: Icons.lock_outline,
                  ),
                ],
              ),
              const SizedBox(height: 14),
              Text(
                especie.infoEducativa ??
                    'Sin descripción educativa disponible.',
                style: const TextStyle(fontSize: 14, height: 1.4),
              ),
              const SizedBox(height: 10),
              Text(
                'Consejo de campo: ${AppStrings.consejoParaGrupo(especie.grupoBiologico)}',
                style: const TextStyle(
                  fontSize: 13,
                  color: AppColors.textSecondary,
                ),
              ),
              if (especie.nombreCientifico != null) ...[
                const SizedBox(height: 12),
                Text(
                  'Referencia SiB Colombia:\n${AppStrings.enlaceSiBColombia(especie.nombreCientifico!)}',
                  style: const TextStyle(
                    fontSize: 12,
                    color: AppColors.primaryLight,
                  ),
                ),
              ],
            ],
          ),
        );
      },
    );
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

    if (_avistamientos.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.eco_outlined, size: 56, color: AppColors.accent),
              const SizedBox(height: 12),
              const Text(
                'SQLite conectado sin registros aún',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 6),
              Text(
                'Catálogo precargado: ${_especiesPorId.length} especies de Santander.',
                style: const TextStyle(color: AppColors.textSecondary),
              ),
              const SizedBox(height: 16),
              FilledButton.icon(
                onPressed: _crearRegistroDePrueba,
                icon: const Icon(Icons.add),
                label: const Text('Insertar avistamiento de prueba'),
              ),
            ],
          ),
        ),
      );
    }

    return RefreshIndicator(
      onRefresh: _cargarDatos,
      child: ListView.builder(
        padding: const EdgeInsets.all(12),
        itemCount: _avistamientos.length,
        itemBuilder: (context, index) {
          final av = _avistamientos[index];
          final especie =
              av.especieId != null ? _especiesPorId[av.especieId!] : null;
          final evidencias = _evidenciasPorAvistamiento[av.id] ?? [];
          final totalComentarios = _conteoComentarios[av.id] ?? 0;
          final ubicacionTexto = PrivacyHelper.formatearUbicacion(
            rolUsuario: widget.rolActual,
            avistamiento: av,
            especie: especie,
          );

          return Card(
            margin: const EdgeInsets.only(bottom: 12),
            color: AppColors.surface,
            elevation: 0.5,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
              side: BorderSide(color: Colors.grey.shade200),
            ),
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Expanded(
                        child: Text(
                          especie?.nombreComun ?? 'Especie por identificar',
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                            color: AppColors.textPrimary,
                          ),
                        ),
                      ),
                      if (especie != null)
                        StatusBadge(
                          label: especie.estadoConservacion.toUpperCase(),
                          color: AppColors.colorPorConservacion(
                            especie.estadoConservacion,
                          ),
                        ),
                    ],
                  ),
                  if (especie?.nombreCientifico != null)
                    Text(
                      especie!.nombreCientifico!,
                      style: const TextStyle(
                        fontStyle: FontStyle.italic,
                        fontSize: 13,
                        color: AppColors.textSecondary,
                      ),
                    ),
                  _construirGaleriaFotos(evidencias),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      const Icon(
                        Icons.location_on_outlined,
                        size: 16,
                        color: AppColors.primaryLight,
                      ),
                      const SizedBox(width: 4),
                      Expanded(
                        child: Text(
                          ubicacionTexto,
                          style: const TextStyle(
                            fontSize: 12,
                            color: AppColors.textSecondary,
                          ),
                        ),
                      ),
                    ],
                  ),
                  if (av.iaSugerencia != null &&
                      av.iaSugerencia!.isNotEmpty) ...[
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        const Icon(
                          Icons.psychology_outlined,
                          size: 15,
                          color: AppColors.primary,
                        ),
                        const SizedBox(width: 4),
                        Expanded(
                          child: Text(
                            'Sugerencia (${((av.iaConfianza ?? 0) * 100).round()}%): ${av.iaSugerencia}',
                            style: const TextStyle(
                              fontSize: 12,
                              color: AppColors.primary,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                  if (av.notas != null && av.notas!.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    Text(av.notas!, style: const TextStyle(fontSize: 13)),
                  ],
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      StatusBadge(
                        label: 'Estado: ${av.estadoValidacion}',
                        color: _colorValidacion(av.estadoValidacion),
                      ),
                      const Spacer(),
                      TextButton.icon(
                        onPressed: () => _abrirComentarios(av, especie),
                        icon: const Icon(Icons.chat_bubble_outline, size: 18),
                        label: Text(
                          totalComentarios > 0
                              ? '$totalComentarios'
                              : 'Comentar',
                        ),
                      ),
                      if (especie != null)
                        TextButton(
                          onPressed: () => _mostrarFichaEspecie(especie),
                          child: const Text('Ver ficha'),
                        ),
                    ],
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}
