import 'package:flutter/material.dart';
import 'package:faunamap/core/constants/app_colors.dart';
import 'package:faunamap/data/local/daos/especie_dao.dart';
import 'package:faunamap/models/especie_model.dart';

/// Abre un modal para buscar especies/taxones en SQLite y, opcionalmente, crear uno nuevo.
/// Devuelve la [EspecieModel] seleccionada o recién creada, o null si se cancela.
Future<EspecieModel?> mostrarSelectorEspecie(
  BuildContext context, {
  bool permitirCrear = true,
}) {
  return showModalBottomSheet<EspecieModel>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (context) => _EspecieSelectorSheet(permitirCrear: permitirCrear),
  );
}

class _EspecieSelectorSheet extends StatefulWidget {
  final bool permitirCrear;

  const _EspecieSelectorSheet({required this.permitirCrear});

  @override
  State<_EspecieSelectorSheet> createState() => _EspecieSelectorSheetState();
}

class _EspecieSelectorSheetState extends State<_EspecieSelectorSheet> {
  final EspecieDao _especieDao = EspecieDao();
  final TextEditingController _busquedaController = TextEditingController();

  // Controladores para crear nuevo taxón
  final TextEditingController _nombreComunController = TextEditingController();
  final TextEditingController _nombreCientificoController =
      TextEditingController();
  final TextEditingController _coloquialesController = TextEditingController();

  List<EspecieModel> _resultados = [];
  bool _cargando = true;
  bool _modoCrear = false;
  bool _guardando = false;

  String _grupoBiologico = 'Insectos y Artrópodos';
  String _rangoTaxonomico = 'especie';
  String _estadoConservacion = 'nativa';
  String _nivelPrivacidadGps = 'publica';

  static const List<String> _grupos = [
    'Aves',
    'Mamíferos',
    'Reptiles',
    'Anfibios',
    'Insectos y Artrópodos',
    'Peces',
    'Moluscos',
    'Otros',
  ];

  @override
  void initState() {
    super.initState();
    _buscar('');
  }

  @override
  void dispose() {
    _busquedaController.dispose();
    _nombreComunController.dispose();
    _nombreCientificoController.dispose();
    _coloquialesController.dispose();
    super.dispose();
  }

  Future<void> _buscar(String texto) async {
    setState(() => _cargando = true);
    final lista = texto.trim().isEmpty
        ? await _especieDao.obtenerTodas()
        : await _especieDao.buscarPorTexto(texto);
    if (!mounted) return;
    setState(() {
      _resultados = lista;
      _cargando = false;
    });
  }

  void _abrirFormularioCreacion() {
    _nombreComunController.text = _busquedaController.text.trim();
    setState(() => _modoCrear = true);
  }

  String _etiquetaRango(String rango) {
    switch (rango) {
      case 'orden':
        return 'Orden';
      case 'familia':
        return 'Familia';
      case 'genero':
        return 'Género';
      default:
        return 'Especie';
    }
  }

  Future<void> _guardarNuevaEspecie() async {
    final nombre = _nombreComunController.text.trim();
    if (nombre.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('El nombre común es obligatorio.')),
      );
      return;
    }

    setState(() => _guardando = true);
    final navigator = Navigator.of(context);

    final nueva = EspecieModel(
      nombreComun: nombre,
      nombreCientifico: _nombreCientificoController.text.trim().isEmpty
          ? null
          : _nombreCientificoController.text.trim(),
      nombresColoquiales: _coloquialesController.text.trim().isEmpty
          ? null
          : _coloquialesController.text.trim(),
      grupoBiologico: _grupoBiologico,
      rangoTaxonomico: _rangoTaxonomico,
      estadoConservacion: _estadoConservacion,
      nivelPrivacidadGps: _nivelPrivacidadGps,
    );

    final nuevoId = await _especieDao.insertarEspecie(nueva);

    final especieCreada = EspecieModel(
      id: nuevoId,
      nombreComun: nueva.nombreComun,
      nombreCientifico: nueva.nombreCientifico,
      nombresColoquiales: nueva.nombresColoquiales,
      grupoBiologico: nueva.grupoBiologico,
      rangoTaxonomico: nueva.rangoTaxonomico,
      estadoConservacion: nueva.estadoConservacion,
      nivelPrivacidadGps: nueva.nivelPrivacidadGps,
    );

    navigator.pop(especieCreada);
  }

  @override
  Widget build(BuildContext context) {
    final consulta = _busquedaController.text.trim();

    return Padding(
      padding: EdgeInsets.fromLTRB(
        18,
        4,
        18,
        MediaQuery.of(context).viewInsets.bottom + 20,
      ),
      child: _modoCrear ? _buildFormularioCrear() : _buildBuscador(consulta),
    );
  }

  Widget _buildBuscador(String consulta) {
    return SizedBox(
      height: MediaQuery.of(context).size.height * 0.68,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Buscar especie o taxón en el catálogo',
            style: TextStyle(
              fontSize: 17,
              fontWeight: FontWeight.bold,
              color: AppColors.textPrimary,
            ),
          ),
          const SizedBox(height: 10),
          TextField(
            controller: _busquedaController,
            autofocus: true,
            onChanged: _buscar,
            decoration: InputDecoration(
              hintText: 'Ej. Mantis, Mantodea, zarigüeya, rana...',
              prefixIcon: const Icon(Icons.search),
              suffixIcon: consulta.isNotEmpty
                  ? IconButton(
                      icon: const Icon(Icons.clear),
                      onPressed: () {
                        _busquedaController.clear();
                        _buscar('');
                      },
                    )
                  : null,
              border: const OutlineInputBorder(),
              contentPadding: const EdgeInsets.symmetric(vertical: 0),
            ),
          ),
          const SizedBox(height: 10),
          Expanded(
            child: _cargando
                ? const Center(child: CircularProgressIndicator())
                : _resultados.isEmpty
                    ? Center(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(
                              Icons.search_off,
                              size: 42,
                              color: AppColors.textSecondary,
                            ),
                            const SizedBox(height: 8),
                            Text(
                              consulta.isEmpty
                                  ? 'No hay especies registradas.'
                                  : 'No se encontró "$consulta" en el catálogo.',
                              textAlign: TextAlign.center,
                              style: const TextStyle(
                                color: AppColors.textSecondary,
                              ),
                            ),
                            if (widget.permitirCrear) ...[
                              const SizedBox(height: 14),
                              FilledButton.icon(
                                onPressed: _abrirFormularioCreacion,
                                icon: const Icon(Icons.add),
                                label: Text(
                                  consulta.isEmpty
                                      ? 'Agregar nuevo taxón'
                                      : 'Agregar "$consulta" al catálogo',
                                ),
                              ),
                            ],
                          ],
                        ),
                      )
                    : ListView.separated(
                        itemCount: _resultados.length,
                        separatorBuilder: (_, __) => const Divider(height: 1),
                        itemBuilder: (context, index) {
                          final especie = _resultados[index];
                          return ListTile(
                            contentPadding: const EdgeInsets.symmetric(
                              horizontal: 4,
                              vertical: 2,
                            ),
                            title: Text(
                              especie.nombreComun,
                              style: const TextStyle(
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            subtitle: Text(
                              [
                                if (especie.nombreCientifico != null &&
                                    especie.nombreCientifico!.isNotEmpty)
                                  especie.nombreCientifico!,
                                _etiquetaRango(especie.rangoTaxonomico),
                                especie.grupoBiologico,
                              ].join(' • '),
                              style: const TextStyle(fontSize: 12),
                            ),
                            trailing: const Icon(
                              Icons.chevron_right,
                              size: 20,
                            ),
                            onTap: () => Navigator.pop(context, especie),
                          );
                        },
                      ),
          ),
          if (widget.permitirCrear && _resultados.isNotEmpty) ...[
            const Divider(height: 12),
            SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                onPressed: _abrirFormularioCreacion,
                icon: const Icon(Icons.add),
                label: Text(
                  consulta.isEmpty
                      ? '¿No está en la lista? Crear nuevo taxón'
                      : 'Crear "$consulta" en el catálogo',
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildFormularioCrear() {
    return SingleChildScrollView(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              IconButton(
                onPressed: () => setState(() => _modoCrear = false),
                icon: const Icon(Icons.arrow_back),
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(),
              ),
              const SizedBox(width: 8),
              const Text(
                'Nuevo taxón en catálogo',
                style: TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.bold,
                  color: AppColors.textPrimary,
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          TextField(
            controller: _nombreComunController,
            textCapitalization: TextCapitalization.sentences,
            decoration: const InputDecoration(
              labelText: 'Nombre común *',
              hintText: 'Ej. Mantis (ninfa / sin especie)',
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _nombreCientificoController,
            decoration: const InputDecoration(
              labelText: 'Nombre científico o taxón (opcional)',
              hintText: 'Ej. Mantodea, Mantidae o Stagmomantis sp.',
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 12),
          DropdownButtonFormField<String>(
            initialValue: _rangoTaxonomico,
            decoration: const InputDecoration(
              labelText: 'Nivel taxonómico',
              border: OutlineInputBorder(),
            ),
            items: const [
              DropdownMenuItem(
                value: 'especie',
                child: Text('Especie (identificación completa)'),
              ),
              DropdownMenuItem(
                value: 'genero',
                child: Text('Género (ej. Stagmomantis sp.)'),
              ),
              DropdownMenuItem(
                value: 'familia',
                child: Text('Familia (ej. Mantidae)'),
              ),
              DropdownMenuItem(
                value: 'orden',
                child: Text('Orden (ej. Mantodea — útil para ninfas)'),
              ),
            ],
            onChanged: (val) {
              if (val != null) setState(() => _rangoTaxonomico = val);
            },
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _coloquialesController,
            decoration: const InputDecoration(
              labelText: 'Nombres coloquiales (opcional)',
              hintText: 'Ej. Mamboretá, tatadiós, rezadora',
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 12),
          DropdownButtonFormField<String>(
            initialValue: _grupoBiologico,
            decoration: const InputDecoration(
              labelText: 'Grupo biológico',
              border: OutlineInputBorder(),
            ),
            items: _grupos
                .map((g) => DropdownMenuItem(value: g, child: Text(g)))
                .toList(),
            onChanged: (val) {
              if (val != null) setState(() => _grupoBiologico = val);
            },
          ),
          const SizedBox(height: 12),
          DropdownButtonFormField<String>(
            initialValue: _estadoConservacion,
            decoration: const InputDecoration(
              labelText: 'Estado de conservación',
              border: OutlineInputBorder(),
            ),
            items: const [
              DropdownMenuItem(value: 'comun', child: Text('Común')),
              DropdownMenuItem(value: 'nativa', child: Text('Nativa')),
              DropdownMenuItem(value: 'amenazada', child: Text('Amenazada')),
              DropdownMenuItem(value: 'invasora', child: Text('Invasora')),
            ],
            onChanged: (val) {
              if (val != null) {
                setState(() {
                  _estadoConservacion = val;
                  if (val == 'amenazada') {
                    _nivelPrivacidadGps = 'generalizada';
                  }
                });
              }
            },
          ),
          const SizedBox(height: 12),
          DropdownButtonFormField<String>(
            initialValue: _nivelPrivacidadGps,
            decoration: const InputDecoration(
              labelText: 'Privacidad GPS',
              border: OutlineInputBorder(),
            ),
            items: const [
              DropdownMenuItem(
                value: 'publica',
                child: Text('Pública (coordenada visible)'),
              ),
              DropdownMenuItem(
                value: 'generalizada',
                child: Text('Generalizada (zona aproximada)'),
              ),
              DropdownMenuItem(
                value: 'restringida',
                child: Text('Restringida (solo expertos)'),
              ),
            ],
            onChanged: (val) {
              if (val != null) setState(() => _nivelPrivacidadGps = val);
            },
          ),
          const SizedBox(height: 18),
          SizedBox(
            width: double.infinity,
            height: 46,
            child: FilledButton.icon(
              onPressed: _guardando ? null : _guardarNuevaEspecie,
              icon: const Icon(Icons.save_outlined),
              label: Text(
                _guardando ? 'Guardando...' : 'Guardar y seleccionar',
              ),
            ),
          ),
        ],
      ),
    );
  }
}
