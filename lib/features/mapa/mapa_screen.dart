import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:faunamap/core/constants/app_colors.dart';
import 'package:faunamap/core/utils/privacy_helper.dart';
import 'package:faunamap/data/local/daos/avistamiento_dao.dart';
import 'package:faunamap/data/local/daos/especie_dao.dart';
import 'package:faunamap/models/avistamiento_model.dart';
import 'package:faunamap/models/especie_model.dart';
import 'package:faunamap/shared/widgets/status_badge.dart';

class MapaScreen extends StatefulWidget {
  final String rolActual;

  const MapaScreen({super.key, required this.rolActual});

  @override
  State<MapaScreen> createState() => _MapaScreenState();
}

class _MapaScreenState extends State<MapaScreen> {
  final AvistamientoDao _avistamientoDao = AvistamientoDao();
  final EspecieDao _especieDao = EspecieDao();
  final TextEditingController _busquedaController = TextEditingController();

  List<AvistamientoModel> _avistamientos = [];
  Map<int, EspecieModel> _especiesPorId = {};
  List<EspecieModel> _catalogoFiltrado = [];

  String _filtroConservacion = 'todos';
  String _textoBusqueda = '';
  bool _cargando = true;
  String? _mensajeEntorno;

  @override
  void initState() {
    super.initState();
    _cargarDatos();
  }

  @override
  void dispose() {
    _busquedaController.dispose();
    super.dispose();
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
            'El mapa y buscador leen directamente de SQLite (disponible en Android/APK).';
      });
      return;
    }

    try {
      final especies = await _especieDao.obtenerTodas();
      final avistamientos = await _avistamientoDao.obtenerTodos();

      if (!mounted) return;
      setState(() {
        _especiesPorId = {
          for (final e in especies)
            if (e.id != null) e.id!: e,
        };
        _catalogoFiltrado = especies;
        _avistamientos = avistamientos;
        _cargando = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _cargando = false;
        _mensajeEntorno = 'Error al cargar el mapa: $e';
      });
    }
  }

  Future<void> _aplicarBusqueda(String valor) async {
    setState(() => _textoBusqueda = valor.trim());
    if (kIsWeb) return;

    final resultados = valor.trim().isEmpty
        ? await _especieDao.obtenerTodas()
        : await _especieDao.buscarPorTexto(valor);

    if (!mounted) return;
    setState(() {
      _catalogoFiltrado = resultados;
    });
  }

  List<AvistamientoModel> get _avistamientosFiltrados {
    final idsPermitidos =
        _catalogoFiltrado.where((e) => e.id != null).map((e) => e.id!).toSet();

    return _avistamientos.where((av) {
      final especie =
          av.especieId != null ? _especiesPorId[av.especieId!] : null;

      if (_textoBusqueda.isNotEmpty) {
        final coincideEspecie =
            av.especieId != null && idsPermitidos.contains(av.especieId!);
        final coincideNota = (av.notas ?? '')
            .toLowerCase()
            .contains(_textoBusqueda.toLowerCase());
        if (!coincideEspecie && !coincideNota) return false;
      }

      if (_filtroConservacion != 'todos') {
        final estado = especie?.estadoConservacion.toLowerCase() ?? 'comun';
        if (estado != _filtroConservacion) return false;
      }

      return true;
    }).toList();
  }

  /// Convierte lat/lng de Bucaramanga a posición relativa (0.1 a 0.9) en el lienzo
  Offset _calcularPosicionPin(AvistamientoModel av, int index) {
    final lat = av.latitud ?? 7.11935;
    final lng = av.longitud ?? -73.12274;

    // Rango aproximado Área Metropolitana de Bucaramanga
    const minLat = 7.05;
    const maxLat = 7.18;
    const minLng = -73.18;
    const maxLng = -73.06;

    double normX = ((lng - minLng) / (maxLng - minLng)).clamp(0.12, 0.88);
    double normY =
        (1.0 - ((lat - minLat) / (maxLat - minLat))).clamp(0.14, 0.86);

    // Pequeño desplazamiento determinístico si varios registros comparten coordenadas exactas
    final offsetX = ((index % 5) - 2) * 0.035;
    final offsetY = (((index ~/ 5) % 3) - 1) * 0.04;

    return Offset(
      (normX + offsetX).clamp(0.08, 0.92),
      (normY + offsetY).clamp(0.12, 0.88),
    );
  }

  void _mostrarDetallePin(AvistamientoModel av, EspecieModel? especie) {
    final ubicacion = PrivacyHelper.formatearUbicacion(
      rolUsuario: widget.rolActual,
      avistamiento: av,
      especie: especie,
    );

    showModalBottomSheet(
      context: context,
      showDragHandle: true,
      builder: (context) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Text(
                    especie?.nombreComun ?? 'Especie por identificar',
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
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
                  color: AppColors.textSecondary,
                ),
              ),
            const SizedBox(height: 10),
            Row(
              children: [
                const Icon(
                  Icons.location_on_outlined,
                  size: 16,
                  color: AppColors.primaryLight,
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    ubicacion,
                    style: const TextStyle(fontSize: 13),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              'Tipo: ${av.tipoRegistro} • Validación: ${av.estadoValidacion}',
              style: const TextStyle(
                fontSize: 12,
                color: AppColors.textSecondary,
              ),
            ),
            if (av.notas != null && av.notas!.isNotEmpty) ...[
              const SizedBox(height: 8),
              Text(av.notas!, style: const TextStyle(fontSize: 13)),
            ],
          ],
        ),
      ),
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

    final registros = _avistamientosFiltrados;

    return RefreshIndicator(
      onRefresh: _cargarDatos,
      child: ListView(
        padding: const EdgeInsets.all(12),
        children: [
          // Buscador coloquial / científico
          TextField(
            controller: _busquedaController,
            onChanged: _aplicarBusqueda,
            decoration: InputDecoration(
              hintText: 'Buscar especie (ej. chucha, rana, Didelphis)...',
              prefixIcon: const Icon(Icons.search),
              suffixIcon: _textoBusqueda.isNotEmpty
                  ? IconButton(
                      icon: const Icon(Icons.clear),
                      onPressed: () {
                        _busquedaController.clear();
                        _aplicarBusqueda('');
                      },
                    )
                  : null,
              filled: true,
              fillColor: Colors.white,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: BorderSide(color: Colors.grey.shade300),
              ),
              contentPadding: const EdgeInsets.symmetric(vertical: 0),
            ),
          ),
          const SizedBox(height: 10),

          // Filtros de estado de conservación
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                _chipFiltro('todos', 'Todas'),
                const SizedBox(width: 6),
                _chipFiltro('comun', 'Comunes'),
                const SizedBox(width: 6),
                _chipFiltro('nativa', 'Nativas'),
                const SizedBox(width: 6),
                _chipFiltro('amenazada', 'Amenazadas'),
                const SizedBox(width: 6),
                _chipFiltro('invasora', 'Invasoras'),
              ],
            ),
          ),
          const SizedBox(height: 12),

          // Mapa visual offline interactivo
          Container(
            height: 230,
            decoration: BoxDecoration(
              color: const Color(0xFFE5EFE8),
              borderRadius: BorderRadius.circular(16),
              border:
                  Border.all(color: AppColors.accent.withValues(alpha: 0.5)),
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(16),
              child: LayoutBuilder(
                builder: (context, constraints) {
                  return Stack(
                    children: [
                      // Cuadrícula cartográfica estilizada
                      CustomPaint(
                        size: Size(constraints.maxWidth, constraints.maxHeight),
                        painter: _MapaGridPainter(),
                      ),
                      // Etiqueta de zona
                      Positioned(
                        top: 10,
                        left: 12,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.88),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: const Text(
                            'Bucaramanga / Santander (Offline)',
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                              color: AppColors.primary,
                            ),
                          ),
                        ),
                      ),
                      // Pines de avistamientos
                      ...List.generate(registros.length, (index) {
                        final av = registros[index];
                        final especie = av.especieId != null
                            ? _especiesPorId[av.especieId!]
                            : null;
                        final esExacto =
                            PrivacyHelper.puedeVerCoordenadasExactas(
                          rolUsuario: widget.rolActual,
                          avistamiento: av,
                          especie: especie,
                        );
                        final pos = _calcularPosicionPin(av, index);
                        final colorPin = AppColors.colorPorConservacion(
                          especie?.estadoConservacion ?? 'comun',
                        );

                        return Positioned(
                          left: pos.dx * constraints.maxWidth - 16,
                          top: pos.dy * constraints.maxHeight - 16,
                          child: GestureDetector(
                            onTap: () => _mostrarDetallePin(av, especie),
                            child: Tooltip(
                              message:
                                  especie?.nombreComun ?? 'Por identificar',
                              child: Container(
                                width: 32,
                                height: 32,
                                decoration: BoxDecoration(
                                  color: esExacto
                                      ? colorPin
                                      : colorPin.withValues(alpha: 0.35),
                                  shape: BoxShape.circle,
                                  border: Border.all(
                                    color: Colors.white,
                                    width: 2,
                                  ),
                                  boxShadow: [
                                    BoxShadow(
                                      color:
                                          Colors.black.withValues(alpha: 0.2),
                                      blurRadius: 4,
                                      offset: const Offset(0, 2),
                                    ),
                                  ],
                                ),
                                child: Icon(
                                  esExacto ? Icons.place : Icons.shield,
                                  size: 17,
                                  color: Colors.white,
                                ),
                              ),
                            ),
                          ),
                        );
                      }),
                      if (registros.isEmpty)
                        const Center(
                          child: Text(
                            'Sin avistamientos para este filtro',
                            style: TextStyle(
                              color: AppColors.textSecondary,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ),
                    ],
                  );
                },
              ),
            ),
          ),

          const SizedBox(height: 12),

          // Leyenda rápida
          const Wrap(
            spacing: 10,
            runSpacing: 6,
            children: [
              _LeyendaItem(color: AppColors.comun, texto: 'Común'),
              _LeyendaItem(color: AppColors.nativa, texto: 'Nativa'),
              _LeyendaItem(color: AppColors.amenazada, texto: 'Amenazada'),
              _LeyendaItem(color: AppColors.invasora, texto: 'Invasora'),
            ],
          ),

          const SizedBox(height: 16),
          Text(
            'Registros en zona (${registros.length})',
            style: const TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.bold,
              color: AppColors.textPrimary,
            ),
          ),
          const SizedBox(height: 8),

          if (registros.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 20),
              child: Text(
                'No hay avistamientos que coincidan con tu búsqueda.',
                textAlign: TextAlign.center,
                style: TextStyle(color: AppColors.textSecondary),
              ),
            )
          else
            ...registros.map((av) {
              final especie =
                  av.especieId != null ? _especiesPorId[av.especieId!] : null;
              final ubicacion = PrivacyHelper.formatearUbicacion(
                rolUsuario: widget.rolActual,
                avistamiento: av,
                especie: especie,
              );

              return Card(
                margin: const EdgeInsets.only(bottom: 8),
                color: AppColors.surface,
                elevation: 0.4,
                child: ListTile(
                  leading: CircleAvatar(
                    backgroundColor: AppColors.colorPorConservacion(
                      especie?.estadoConservacion ?? 'comun',
                    ).withValues(alpha: 0.16),
                    child: Icon(
                      Icons.pets,
                      color: AppColors.colorPorConservacion(
                        especie?.estadoConservacion ?? 'comun',
                      ),
                      size: 20,
                    ),
                  ),
                  title: Text(
                    especie?.nombreComun ?? 'Especie por identificar',
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                  subtitle: Text(
                    ubicacion,
                    style: const TextStyle(fontSize: 12),
                  ),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => _mostrarDetallePin(av, especie),
                ),
              );
            }),
        ],
      ),
    );
  }

  Widget _chipFiltro(String valor, String etiqueta) {
    return ChoiceChip(
      label: Text(etiqueta),
      selected: _filtroConservacion == valor,
      onSelected: (_) => setState(() => _filtroConservacion = valor),
    );
  }
}

class _LeyendaItem extends StatelessWidget {
  final Color color;
  final String texto;

  const _LeyendaItem({required this.color, required this.texto});

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 10,
          height: 10,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 4),
        Text(
          texto,
          style: const TextStyle(fontSize: 12, color: AppColors.textSecondary),
        ),
      ],
    );
  }
}

class _MapaGridPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final gridPaint = Paint()
      ..color = AppColors.primary.withValues(alpha: 0.08)
      ..strokeWidth = 1;

    const step = 28.0;
    for (double x = 0; x < size.width; x += step) {
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), gridPaint);
    }
    for (double y = 0; y < size.height; y += step) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), gridPaint);
    }

    // Representación estilizada de corredor hídrico / escarpa
    final pathPaint = Paint()
      ..color = AppColors.accent.withValues(alpha: 0.35)
      ..strokeWidth = 6
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;

    final path = Path()
      ..moveTo(0, size.height * 0.72)
      ..quadraticBezierTo(
        size.width * 0.38,
        size.height * 0.45,
        size.width * 0.68,
        size.height * 0.58,
      )
      ..quadraticBezierTo(
        size.width * 0.85,
        size.height * 0.65,
        size.width,
        size.height * 0.32,
      );

    canvas.drawPath(path, pathPaint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
