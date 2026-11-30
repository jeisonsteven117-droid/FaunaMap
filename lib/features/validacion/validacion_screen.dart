import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:faunamap/core/constants/app_colors.dart';
import 'package:faunamap/core/utils/privacy_helper.dart';
import 'package:faunamap/data/local/daos/avistamiento_dao.dart';
import 'package:faunamap/data/local/daos/comentario_dao.dart';
import 'package:faunamap/data/local/daos/especie_dao.dart';
import 'package:faunamap/data/local/daos/validacion_dao.dart';
import 'package:faunamap/models/avistamiento_model.dart';
import 'package:faunamap/models/especie_model.dart';
import 'package:faunamap/models/evidencia_model.dart';
import 'package:faunamap/models/validacion_model.dart';
import 'package:faunamap/shared/widgets/comentarios_sheet.dart';
import 'package:faunamap/shared/widgets/especie_selector_sheet.dart';
import 'package:faunamap/shared/widgets/status_badge.dart';

class ValidacionScreen extends StatefulWidget {
  const ValidacionScreen({super.key});

  @override
  State<ValidacionScreen> createState() => _ValidacionScreenState();
}

class _ValidacionScreenState extends State<ValidacionScreen> {
  final AvistamientoDao _avistamientoDao = AvistamientoDao();
  final EspecieDao _especieDao = EspecieDao();
  final ValidacionDao _validacionDao = ValidacionDao();
  final ComentarioDao _comentarioDao = ComentarioDao();

  List<AvistamientoModel> _todos = [];
  Map<int, EspecieModel> _especiesPorId = {};
  Map<String, List<EvidenciaModel>> _evidenciasPorAvistamiento = {};
  Map<String, int> _conteoComentarios = {};
  String _filtroEstado = 'pendiente';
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
            'El módulo de validación lee y escribe en SQLite (disponible en Android/APK).';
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
        _todos = avistamientos;
        _cargando = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _cargando = false;
        _mensajeEntorno = 'Error al cargar registros: $e';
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
      rolActual: 'experto',
      tituloAvistamiento: especie?.nombreComun ?? 'Por identificar',
    );

    final totalActualizado = await _comentarioDao.contarPorAvistamiento(av.id);
    if (!mounted) return;
    setState(() {
      _conteoComentarios[av.id] = totalActualizado;
    });
  }

  List<AvistamientoModel> get _filtrados {
    if (_filtroEstado == 'todos') return _todos;
    return _todos.where((a) => a.estadoValidacion == _filtroEstado).toList();
  }

  Color _colorEstado(String estado) {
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
                style: IconButton.styleFrom(
                  backgroundColor: Colors.black54,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _abrirPanelRevision(AvistamientoModel av) async {
    final historial = await _validacionDao.obtenerHistorialPorAvistamiento(
      av.id,
    );
    final evidencias = _evidenciasPorAvistamiento[av.id] ?? [];
    if (!mounted) return;

    final motivoController = TextEditingController();
    String decision = av.especieId == null ? 'corregido' : 'validado';
    String nivelCerteza = 'confirmado';
    EspecieModel? especieSeleccionada =
        av.especieId != null ? _especiesPorId[av.especieId!] : null;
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
                      'Revisión científica',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Registro: ${av.id}',
                      style: const TextStyle(
                        fontSize: 12,
                        color: AppColors.textSecondary,
                      ),
                    ),
                    if (evidencias.isNotEmpty) ...[
                      const SizedBox(height: 12),
                      const Text(
                        'Evidencia fotográfica (toca para hacer zoom)',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: AppColors.textSecondary,
                        ),
                      ),
                      const SizedBox(height: 6),
                      SizedBox(
                        height: 120,
                        child: ListView.separated(
                          scrollDirection: Axis.horizontal,
                          itemCount: evidencias.length,
                          separatorBuilder: (_, __) => const SizedBox(width: 8),
                          itemBuilder: (_, idx) {
                            final ruta = evidencias[idx].rutaLocal;
                            final archivo = File(ruta);
                            final existe = archivo.existsSync();
                            return GestureDetector(
                              onTap: existe
                                  ? () => _abrirFotoPantallaCompleta(ruta)
                                  : null,
                              child: ClipRRect(
                                borderRadius: BorderRadius.circular(10),
                                child: existe
                                    ? Image.file(
                                        archivo,
                                        width: 120,
                                        height: 120,
                                        fit: BoxFit.cover,
                                      )
                                    : Container(
                                        width: 120,
                                        height: 120,
                                        color: Colors.grey.shade200,
                                        child: const Icon(
                                          Icons.broken_image_outlined,
                                          color: Colors.grey,
                                        ),
                                      ),
                              ),
                            );
                          },
                        ),
                      ),
                    ],
                    if (av.iaSugerencia != null &&
                        av.iaSugerencia!.isNotEmpty) ...[
                      const SizedBox(height: 12),
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: AppColors.primary.withValues(alpha: 0.08),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(
                            color: AppColors.primary.withValues(alpha: 0.25),
                          ),
                        ),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Icon(
                              Icons.psychology_outlined,
                              size: 18,
                              color: AppColors.primary,
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                'Sugerencia preliminar (${((av.iaConfianza ?? 0) * 100).round()}%):\n${av.iaSugerencia}',
                                style: const TextStyle(fontSize: 12),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                    const SizedBox(height: 14),
                    DropdownButtonFormField<String>(
                      initialValue: decision,
                      decoration: const InputDecoration(
                        labelText: 'Decisión',
                        border: OutlineInputBorder(),
                      ),
                      items: const [
                        DropdownMenuItem(
                          value: 'validado',
                          child: Text('Validar identificación'),
                        ),
                        DropdownMenuItem(
                          value: 'corregido',
                          child: Text('Asignar / corregir especie y validar'),
                        ),
                        DropdownMenuItem(
                          value: 'rechazado',
                          child: Text('No validar (rechazar)'),
                        ),
                      ],
                      onChanged: (val) {
                        if (val != null) {
                          setModalState(() => decision = val);
                        }
                      },
                    ),
                    if (decision == 'corregido' || av.especieId == null) ...[
                      const SizedBox(height: 12),
                      InkWell(
                        onTap: () async {
                          final elegida = await mostrarSelectorEspecie(
                            modalContext,
                            permitirCrear: true,
                          );
                          if (elegida != null) {
                            setModalState(() {
                              especieSeleccionada = elegida;
                            });
                            if (elegida.id != null && mounted) {
                              setState(() {
                                _especiesPorId[elegida.id!] = elegida;
                              });
                            }
                          }
                        },
                        child: InputDecorator(
                          decoration: const InputDecoration(
                            labelText: 'Especie asignada (buscar o crear)',
                            border: OutlineInputBorder(),
                            suffixIcon: Icon(Icons.search),
                          ),
                          child: Text(
                            especieSeleccionada != null
                                ? '${especieSeleccionada!.nombreComun} (${especieSeleccionada!.grupoBiologico})'
                                : 'Tocar para buscar o crear especie...',
                            style: TextStyle(
                              color: especieSeleccionada != null
                                  ? AppColors.textPrimary
                                  : AppColors.textSecondary,
                            ),
                          ),
                        ),
                      ),
                    ],
                    const SizedBox(height: 12),
                    DropdownButtonFormField<String>(
                      initialValue: nivelCerteza,
                      decoration: const InputDecoration(
                        labelText: 'Nivel de certeza',
                        border: OutlineInputBorder(),
                      ),
                      items: const [
                        DropdownMenuItem(
                          value: 'confirmado',
                          child: Text('Confirmado'),
                        ),
                        DropdownMenuItem(
                          value: 'probable',
                          child: Text('Probable'),
                        ),
                        DropdownMenuItem(
                          value: 'posible',
                          child: Text('Posible'),
                        ),
                        DropdownMenuItem(
                          value: 'no_identificable',
                          child: Text('No identificable'),
                        ),
                      ],
                      onChanged: (val) {
                        if (val != null) {
                          setModalState(() => nivelCerteza = val);
                        }
                      },
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: motivoController,
                      maxLines: 3,
                      decoration: const InputDecoration(
                        labelText: 'Justificación científica (obligatoria)',
                        hintText:
                            'Describe los rasgos diagnósticos o el motivo de la decisión...',
                        border: OutlineInputBorder(),
                      ),
                    ),
                    if (historial.isNotEmpty) ...[
                      const SizedBox(height: 16),
                      const Text(
                        'Historial de revisiones',
                        style: TextStyle(
                          fontWeight: FontWeight.w600,
                          fontSize: 13,
                        ),
                      ),
                      const SizedBox(height: 6),
                      ...historial.map(
                        (h) => Container(
                          width: double.infinity,
                          margin: const EdgeInsets.only(bottom: 6),
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: AppColors.background,
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                            '${h.decision.toUpperCase()} (${h.nivelCerteza})\n${h.motivo}',
                            style: const TextStyle(fontSize: 12),
                          ),
                        ),
                      ),
                    ],
                    const SizedBox(height: 18),
                    SizedBox(
                      width: double.infinity,
                      height: 46,
                      child: FilledButton.icon(
                        onPressed: guardando
                            ? null
                            : () async {
                                final motivo = motivoController.text.trim();
                                if (motivo.isEmpty) {
                                  ScaffoldMessenger.of(modalContext)
                                      .showSnackBar(
                                    const SnackBar(
                                      content: Text(
                                        'Debes escribir la justificación científica.',
                                      ),
                                    ),
                                  );
                                  return;
                                }

                                setModalState(() => guardando = true);
                                final navigator = Navigator.of(modalContext);

                                final nuevaValidacion = ValidacionModel(
                                  id: 'val_${DateTime.now().millisecondsSinceEpoch}',
                                  avistamientoId: av.id,
                                  expertoId: 'usr_01',
                                  especiePropuestaId: especieSeleccionada?.id,
                                  nivelCerteza: nivelCerteza,
                                  decision: decision,
                                  motivo: motivo,
                                  fechaRevision:
                                      DateTime.now().toIso8601String(),
                                );

                                await _validacionDao.registrarValidacion(
                                  nuevaValidacion,
                                );

                                navigator.pop();
                                await _cargarDatos();
                              },
                        icon: const Icon(Icons.fact_check_outlined),
                        label: Text(
                          guardando ? 'Guardando...' : 'Guardar validación',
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

    motivoController.dispose();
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

    final lista = _filtrados;

    return Column(
      children: [
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.fromLTRB(12, 12, 12, 6),
          child: Row(
            children: [
              _chipFiltro('pendiente', 'Pendientes'),
              const SizedBox(width: 8),
              _chipFiltro('validado', 'Validados'),
              const SizedBox(width: 8),
              _chipFiltro('rechazado', 'Rechazados'),
              const SizedBox(width: 8),
              _chipFiltro('todos', 'Todos'),
            ],
          ),
        ),
        Expanded(
          child: lista.isEmpty
              ? const Center(
                  child: Text(
                    'No hay registros en esta categoría.',
                    style: TextStyle(color: AppColors.textSecondary),
                  ),
                )
              : RefreshIndicator(
                  onRefresh: _cargarDatos,
                  child: ListView.builder(
                    padding: const EdgeInsets.all(12),
                    itemCount: lista.length,
                    itemBuilder: (context, index) {
                      final av = lista[index];
                      final especie = av.especieId != null
                          ? _especiesPorId[av.especieId!]
                          : null;
                      final evidencias =
                          _evidenciasPorAvistamiento[av.id] ?? [];
                      final totalComentarios = _conteoComentarios[av.id] ?? 0;
                      final primeraRuta = evidencias.isNotEmpty
                          ? evidencias.first.rutaLocal
                          : null;
                      final archivoMiniatura =
                          primeraRuta != null ? File(primeraRuta) : null;
                      final tieneFoto = archivoMiniatura != null &&
                          archivoMiniatura.existsSync();

                      final ubicacion = PrivacyHelper.formatearUbicacion(
                        rolUsuario: 'experto',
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
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  if (tieneFoto) ...[
                                    ClipRRect(
                                      borderRadius: BorderRadius.circular(10),
                                      child: Image.file(
                                        archivoMiniatura,
                                        width: 64,
                                        height: 64,
                                        fit: BoxFit.cover,
                                      ),
                                    ),
                                    const SizedBox(width: 12),
                                  ],
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Row(
                                          mainAxisAlignment:
                                              MainAxisAlignment.spaceBetween,
                                          children: [
                                            Expanded(
                                              child: Text(
                                                especie?.nombreComun ??
                                                    'Especie por identificar',
                                                style: const TextStyle(
                                                  fontSize: 16,
                                                  fontWeight: FontWeight.bold,
                                                ),
                                              ),
                                            ),
                                            StatusBadge(
                                              label: av.estadoValidacion
                                                  .toUpperCase(),
                                              color: _colorEstado(
                                                av.estadoValidacion,
                                              ),
                                            ),
                                          ],
                                        ),
                                        const SizedBox(height: 6),
                                        Text(
                                          'GPS exacto: $ubicacion',
                                          style: const TextStyle(
                                            fontSize: 12,
                                            color: AppColors.textSecondary,
                                          ),
                                        ),
                                        Text(
                                          'Tipo: ${av.tipoRegistro} • Estado: ${av.estadoAparente}',
                                          style: const TextStyle(
                                            fontSize: 12,
                                            color: AppColors.textSecondary,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                              if (av.notas != null && av.notas!.isNotEmpty) ...[
                                const SizedBox(height: 8),
                                Text(
                                  av.notas!,
                                  style: const TextStyle(fontSize: 13),
                                ),
                              ],
                              const SizedBox(height: 10),
                              Row(
                                mainAxisAlignment: MainAxisAlignment.end,
                                children: [
                                  TextButton.icon(
                                    onPressed: () =>
                                        _abrirComentarios(av, especie),
                                    icon: const Icon(
                                      Icons.chat_bubble_outline,
                                      size: 18,
                                    ),
                                    label: Text(
                                      totalComentarios > 0
                                          ? '$totalComentarios'
                                          : 'Comentar',
                                    ),
                                  ),
                                  const SizedBox(width: 6),
                                  FilledButton.tonalIcon(
                                    onPressed: () => _abrirPanelRevision(av),
                                    icon:
                                        const Icon(Icons.rate_review_outlined),
                                    label: const Text('Revisar / Validar'),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                ),
        ),
      ],
    );
  }

  Widget _chipFiltro(String valor, String etiqueta) {
    final seleccionado = _filtroEstado == valor;
    return ChoiceChip(
      label: Text(etiqueta),
      selected: seleccionado,
      onSelected: (_) => setState(() => _filtroEstado = valor),
    );
  }
}
