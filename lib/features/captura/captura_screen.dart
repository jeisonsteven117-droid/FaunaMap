import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:image_picker/image_picker.dart';
import 'package:faunamap/core/constants/app_colors.dart';
import 'package:faunamap/core/constants/app_strings.dart';
import 'package:faunamap/data/local/daos/avistamiento_dao.dart';
import 'package:faunamap/models/avistamiento_model.dart';
import 'package:faunamap/models/especie_model.dart';
import 'package:faunamap/models/evidencia_model.dart';
import 'package:faunamap/shared/widgets/especie_selector_sheet.dart';
import 'package:faunamap/shared/widgets/identificador_parcial_sheet.dart';

class CapturaScreen extends StatefulWidget {
  final VoidCallback onGuardado;

  const CapturaScreen({super.key, required this.onGuardado});

  @override
  State<CapturaScreen> createState() => _CapturaScreenState();
}

class _CapturaScreenState extends State<CapturaScreen> {
  final ImagePicker _picker = ImagePicker();
  final AvistamientoDao _avistamientoDao = AvistamientoDao();

  final TextEditingController _notasController = TextEditingController();
  final TextEditingController _latController = TextEditingController(
    text: '7.11935',
  );
  final TextEditingController _lngController = TextEditingController(
    text: '-73.12274',
  );

  final List<XFile> _fotosSeleccionadas = [];

  EspecieModel? _especieSeleccionada;
  String? _iaSugerencia;
  double? _iaConfianza;
  String _tipoRegistro = 'animal_vivo';
  String _origenGps = 'manual';
  String? _estadoGps;
  bool _obteniendoGps = false;
  bool _modoAvanzado = false;
  bool _protocoloAceptado = false;
  bool _guardando = false;

  // Campos de formulario avanzado
  String _habitat = 'Zona urbana';
  String _abundancia = 'Uno';
  String _comportamiento = 'Desplazamiento';
  String _estadoAparente = 'normal';
  String _contexto = 'observacion_casual';

  @override
  void initState() {
    super.initState();
    if (!kIsWeb) {
      _obtenerUbicacionActual(silencioso: true);
    }
  }

  @override
  void dispose() {
    _notasController.dispose();
    _latController.dispose();
    _lngController.dispose();
    super.dispose();
  }

  Future<void> _obtenerUbicacionActual({bool silencioso = false}) async {
    if (_obteniendoGps) return;

    setState(() {
      _obteniendoGps = true;
      if (!silencioso) _estadoGps = 'Buscando señal GPS...';
    });

    try {
      final servicioActivo = await Geolocator.isLocationServiceEnabled();
      if (!servicioActivo) {
        if (!mounted) return;
        setState(() {
          _obteniendoGps = false;
          _estadoGps = 'GPS desactivado en el dispositivo.';
        });
        if (!silencioso) {
          _mostrarMensaje(
            'Activa la ubicación (GPS) del celular e intenta de nuevo.',
          );
        }
        return;
      }

      LocationPermission permiso = await Geolocator.checkPermission();
      if (permiso == LocationPermission.denied) {
        permiso = await Geolocator.requestPermission();
      }

      if (permiso == LocationPermission.denied ||
          permiso == LocationPermission.deniedForever) {
        if (!mounted) return;
        setState(() {
          _obteniendoGps = false;
          _estadoGps =
              'Sin permiso de ubicación (usando coordenadas manuales).';
        });
        if (!silencioso) {
          _mostrarMensaje(
            permiso == LocationPermission.deniedForever
                ? 'Permiso de GPS bloqueado. Habilítalo en los ajustes de Android.'
                : 'Permiso de ubicación denegado.',
          );
        }
        return;
      }

      final posicion = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
          timeLimit: Duration(seconds: 15),
        ),
      );

      if (!mounted) return;
      setState(() {
        _latController.text = posicion.latitude.toStringAsFixed(5);
        _lngController.text = posicion.longitude.toStringAsFixed(5);
        _origenGps = 'vivo';
        _estadoGps =
            'GPS real obtenido (±${posicion.accuracy.toStringAsFixed(0)} m)';
        _obteniendoGps = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _obteniendoGps = false;
        _estadoGps = 'No se pudo fijar GPS (puedes editarlas manualmente).';
      });
      if (!silencioso) {
        _mostrarMensaje('No se pudo obtener la ubicación: $e');
      }
    }
  }

  Future<bool> _verificarProtocoloCampo() async {
    if (_protocoloAceptado) return true;

    final aceptado = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (context) => AlertDialog(
        title: const Row(
          children: [
            Icon(Icons.shield_outlined, color: AppColors.primary),
            SizedBox(width: 8),
            Expanded(
              child: Text(
                AppStrings.protocoloCampoTitulo,
                style: TextStyle(fontSize: 17),
              ),
            ),
          ],
        ),
        content: const Text(
          AppStrings.protocoloCampoMensaje,
          style: TextStyle(fontSize: 14, height: 1.4),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Entendido, continuar'),
          ),
        ],
      ),
    );

    if (aceptado == true) {
      setState(() => _protocoloAceptado = true);
      return true;
    }
    return false;
  }

  Future<void> _tomarFoto() async {
    if (_fotosSeleccionadas.length >= 5) {
      _mostrarMensaje('Máximo 5 fotografías por registro.');
      return;
    }
    final ok = await _verificarProtocoloCampo();
    if (!ok) return;

    final XFile? foto = await _picker.pickImage(source: ImageSource.camera);
    if (foto != null && mounted) {
      setState(() {
        _fotosSeleccionadas.add(foto);
      });
      if (_origenGps != 'vivo' && !kIsWeb) {
        _obtenerUbicacionActual(silencioso: true);
      }
    }
  }

  Future<void> _seleccionarGaleria() async {
    if (_fotosSeleccionadas.length >= 5) {
      _mostrarMensaje('Máximo 5 fotografías por registro.');
      return;
    }

    final List<XFile> fotos = await _picker.pickMultiImage();
    if (fotos.isNotEmpty && mounted) {
      final disponibles = 5 - _fotosSeleccionadas.length;
      setState(() {
        _fotosSeleccionadas.addAll(fotos.take(disponibles));
        if (_origenGps != 'vivo') {
          _origenGps = 'exif';
        }
      });
    }
  }

  Future<void> _seleccionarEspecie() async {
    if (kIsWeb) {
      _mostrarMensaje(
        'El catálogo de especies se consulta desde SQLite (disponible en Android/APK).',
      );
      return;
    }

    final elegida = await mostrarSelectorEspecie(
      context,
      permitirCrear: false,
    );
    if (elegida != null && mounted) {
      setState(() => _especieSeleccionada = elegida);
    }
  }

  Future<void> _abrirIdentificadorParcial() async {
    if (kIsWeb) {
      _mostrarMensaje('Disponible en Android/APK.');
      return;
    }

    final foto = _fotosSeleccionadas.isNotEmpty
        ? File(_fotosSeleccionadas.first.path)
        : null;

    final resultado = await mostrarIdentificadorParcial(
      context,
      fotoPrincipal: foto,
    );

    if (resultado != null && mounted) {
      setState(() {
        _iaSugerencia =
            '${resultado.sugerencia} [${resultado.rangoTaxonomico} • ${resultado.origen}]';
        _iaConfianza = resultado.confianza;
        if (resultado.especieLocal != null) {
          _especieSeleccionada = resultado.especieLocal;
        }
      });
    }
  }

  Future<void> _guardarAvistamiento() async {
    if (kIsWeb) {
      _mostrarMensaje(
        'El guardado en SQLite funciona en Android/APK. Compila el APK para probarlo.',
      );
      return;
    }

    setState(() => _guardando = true);

    try {
      final ahora = DateTime.now();
      final avistamientoId = 'av_${ahora.millisecondsSinceEpoch}';

      final avistamiento = AvistamientoModel(
        id: avistamientoId,
        usuarioId: 'usr_01',
        especieId: _especieSeleccionada?.id,
        latitud: double.tryParse(_latController.text.trim()),
        longitud: double.tryParse(_lngController.text.trim()),
        origenGps: _origenGps,
        fechaHora: ahora.toIso8601String(),
        tipoRegistro: _tipoRegistro,
        habitat: _modoAvanzado ? _habitat : null,
        abundancia: _modoAvanzado ? _abundancia : null,
        comportamiento: _modoAvanzado ? _comportamiento : null,
        estadoAparente: _modoAvanzado ? _estadoAparente : 'normal',
        contexto: _modoAvanzado ? _contexto : 'observacion_casual',
        notas: _notasController.text.trim().isEmpty
            ? null
            : _notasController.text.trim(),
        iaSugerencia: _iaSugerencia,
        iaConfianza: _iaConfianza,
        estadoValidacion: 'pendiente',
        syncStatus: 'pendiente',
      );

      final List<EvidenciaModel> evidencias = [];
      for (int i = 0; i < _fotosSeleccionadas.length; i++) {
        final archivo = _fotosSeleccionadas[i];
        final extension = archivo.name.contains('.')
            ? archivo.name.split('.').last.toLowerCase()
            : 'jpg';
        evidencias.add(
          EvidenciaModel(
            id: 'ev_${ahora.millisecondsSinceEpoch}_$i',
            avistamientoId: avistamientoId,
            tipo: 'foto',
            rutaLocal: archivo.path,
            formato: extension,
          ),
        );
      }

      await _avistamientoDao.guardarAvistamientoConEvidencias(
        avistamiento,
        evidencias,
      );

      if (!mounted) return;
      _mostrarMensaje('Avistamiento guardado localmente en SQLite.');
      widget.onGuardado();
    } catch (e) {
      if (!mounted) return;
      _mostrarMensaje('Error al guardar: $e');
    } finally {
      if (mounted) {
        setState(() => _guardando = false);
      }
    }
  }

  void _mostrarMensaje(String texto) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(texto)));
  }

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        const Text(
          'Evidencia multimedia (1 a 5 fotos)',
          style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(
              child: FilledButton.icon(
                onPressed: _tomarFoto,
                icon: const Icon(Icons.camera_alt_outlined),
                label: const Text('Cámara'),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: OutlinedButton.icon(
                onPressed: _seleccionarGaleria,
                icon: const Icon(Icons.photo_library_outlined),
                label: const Text('Galería'),
              ),
            ),
          ],
        ),
        if (_fotosSeleccionadas.isNotEmpty) ...[
          const SizedBox(height: 12),
          SizedBox(
            height: 96,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: _fotosSeleccionadas.length,
              separatorBuilder: (_, __) => const SizedBox(width: 8),
              itemBuilder: (context, index) {
                final foto = _fotosSeleccionadas[index];
                return Stack(
                  children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(10),
                      child: kIsWeb
                          ? Container(
                              width: 96,
                              height: 96,
                              color: Colors.grey.shade300,
                              child: const Icon(Icons.image),
                            )
                          : Image.file(
                              File(foto.path),
                              width: 96,
                              height: 96,
                              fit: BoxFit.cover,
                            ),
                    ),
                    Positioned(
                      top: 2,
                      right: 2,
                      child: InkWell(
                        onTap: () {
                          setState(() => _fotosSeleccionadas.removeAt(index));
                        },
                        child: const CircleAvatar(
                          radius: 12,
                          backgroundColor: Colors.black54,
                          child: Icon(
                            Icons.close,
                            size: 14,
                            color: Colors.white,
                          ),
                        ),
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
        ],
        const SizedBox(height: 18),
        const Text(
          'Datos básicos del avistamiento',
          style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 10),
        InkWell(
          onTap: _seleccionarEspecie,
          child: InputDecorator(
            decoration: InputDecoration(
              labelText: 'Especie o taxón (opcional)',
              border: const OutlineInputBorder(),
              suffixIcon: _especieSeleccionada != null
                  ? IconButton(
                      icon: const Icon(Icons.clear),
                      tooltip: 'Dejar por identificar',
                      onPressed: () =>
                          setState(() => _especieSeleccionada = null),
                    )
                  : const Icon(Icons.search),
            ),
            child: Text(
              _especieSeleccionada != null
                  ? '${_especieSeleccionada!.nombreComun} (${_especieSeleccionada!.grupoBiologico})'
                  : 'Por identificar (enviar a validación)',
              style: TextStyle(
                color: _especieSeleccionada != null
                    ? AppColors.textPrimary
                    : AppColors.textSecondary,
              ),
            ),
          ),
        ),
        const SizedBox(height: 10),
        OutlinedButton.icon(
          onPressed: _abrirIdentificadorParcial,
          icon: const Icon(Icons.auto_awesome_outlined),
          label: const Text('Identificador parcial (Offline / IA)'),
        ),
        if (_iaSugerencia != null) ...[
          const SizedBox(height: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              color: AppColors.primary.withValues(alpha: 0.08),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(
                color: AppColors.primary.withValues(alpha: 0.25),
              ),
            ),
            child: Row(
              children: [
                const Icon(
                  Icons.psychology_outlined,
                  size: 20,
                  color: AppColors.primary,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Preliminar (${((_iaConfianza ?? 0) * 100).round()}%): $_iaSugerencia',
                    style: const TextStyle(fontSize: 12),
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.close, size: 18),
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints(),
                  onPressed: () => setState(() {
                    _iaSugerencia = null;
                    _iaConfianza = null;
                  }),
                ),
              ],
            ),
          ),
        ],
        const SizedBox(height: 12),
        DropdownButtonFormField<String>(
          initialValue: _tipoRegistro,
          decoration: const InputDecoration(
            labelText: 'Tipo de registro',
            border: OutlineInputBorder(),
          ),
          items: const [
            DropdownMenuItem(value: 'animal_vivo', child: Text('Animal vivo')),
            DropdownMenuItem(value: 'muerto', child: Text('Animal muerto')),
            DropdownMenuItem(value: 'huella', child: Text('Huella / rastro')),
            DropdownMenuItem(
              value: 'nido',
              child: Text('Nido (GPS protegido)'),
            ),
            DropdownMenuItem(
              value: 'madriguera',
              child: Text('Madriguera (GPS protegido)'),
            ),
            DropdownMenuItem(
              value: 'canto',
              child: Text('Canto / vocalización'),
            ),
          ],
          onChanged: (val) {
            if (val != null) setState(() => _tipoRegistro = val);
          },
        ),
        const SizedBox(height: 12),
        OutlinedButton.icon(
          onPressed: _obteniendoGps ? null : () => _obtenerUbicacionActual(),
          icon: _obteniendoGps
              ? const SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Icon(Icons.my_location),
          label: Text(
            _obteniendoGps
                ? 'Obteniendo GPS...'
                : 'Obtener ubicación GPS actual',
          ),
        ),
        if (_estadoGps != null) ...[
          const SizedBox(height: 6),
          Text(
            _estadoGps!,
            style: TextStyle(
              fontSize: 12,
              color: _origenGps == 'vivo'
                  ? AppColors.validado
                  : AppColors.textSecondary,
            ),
          ),
        ],
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(
              child: TextField(
                controller: _latController,
                onChanged: (_) => setState(() => _origenGps = 'manual'),
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                  signed: true,
                ),
                decoration: const InputDecoration(
                  labelText: 'Latitud',
                  border: OutlineInputBorder(),
                ),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: TextField(
                controller: _lngController,
                onChanged: (_) => setState(() => _origenGps = 'manual'),
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                  signed: true,
                ),
                decoration: const InputDecoration(
                  labelText: 'Longitud',
                  border: OutlineInputBorder(),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _notasController,
          maxLines: 3,
          decoration: const InputDecoration(
            labelText: 'Observaciones de campo',
            hintText: 'Ej. Cruzando sendero cerca de la quebrada...',
            border: OutlineInputBorder(),
          ),
        ),
        const SizedBox(height: 12),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text(
            'Formulario avanzado (datos científicos)',
            style: TextStyle(fontWeight: FontWeight.w600),
          ),
          subtitle: const Text(
            'Hábitat, abundancia, comportamiento, estado aparente y contexto',
          ),
          value: _modoAvanzado,
          onChanged: (val) => setState(() => _modoAvanzado = val),
        ),
        if (_modoAvanzado) ...[
          const SizedBox(height: 8),
          DropdownButtonFormField<String>(
            initialValue: _habitat,
            decoration: const InputDecoration(
              labelText: 'Hábitat',
              border: OutlineInputBorder(),
            ),
            items: const [
              DropdownMenuItem(
                value: 'Zona urbana',
                child: Text('Zona urbana'),
              ),
              DropdownMenuItem(value: 'Bosque', child: Text('Bosque')),
              DropdownMenuItem(
                value: 'Río / quebrada',
                child: Text('Río / quebrada'),
              ),
              DropdownMenuItem(value: 'Humedal', child: Text('Humedal')),
              DropdownMenuItem(value: 'Páramo', child: Text('Páramo')),
              DropdownMenuItem(
                value: 'Cultivo / pastizal',
                child: Text('Cultivo / pastizal'),
              ),
            ],
            onChanged: (val) {
              if (val != null) setState(() => _habitat = val);
            },
          ),
          const SizedBox(height: 12),
          DropdownButtonFormField<String>(
            initialValue: _abundancia,
            decoration: const InputDecoration(
              labelText: 'Abundancia',
              border: OutlineInputBorder(),
            ),
            items: const [
              DropdownMenuItem(value: 'Uno', child: Text('Uno (1 individuo)')),
              DropdownMenuItem(value: 'Pocos', child: Text('Pocos (2 a 5)')),
              DropdownMenuItem(
                value: 'Numerosos',
                child: Text('Numerosos (más de 5)'),
              ),
            ],
            onChanged: (val) {
              if (val != null) setState(() => _abundancia = val);
            },
          ),
          const SizedBox(height: 12),
          DropdownButtonFormField<String>(
            initialValue: _comportamiento,
            decoration: const InputDecoration(
              labelText: 'Comportamiento',
              border: OutlineInputBorder(),
            ),
            items: const [
              DropdownMenuItem(
                value: 'Desplazamiento',
                child: Text('Desplazamiento'),
              ),
              DropdownMenuItem(
                value: 'Alimentación',
                child: Text('Alimentación'),
              ),
              DropdownMenuItem(value: 'Descanso', child: Text('Descanso')),
              DropdownMenuItem(
                value: 'Reproducción',
                child: Text('Reproducción'),
              ),
              DropdownMenuItem(value: 'Inusual', child: Text('Inusual')),
            ],
            onChanged: (val) {
              if (val != null) setState(() => _comportamiento = val);
            },
          ),
          const SizedBox(height: 12),
          DropdownButtonFormField<String>(
            initialValue: _estadoAparente,
            decoration: const InputDecoration(
              labelText: 'Estado aparente (solo observacional)',
              border: OutlineInputBorder(),
            ),
            items: const [
              DropdownMenuItem(value: 'normal', child: Text('Normal')),
              DropdownMenuItem(value: 'herido', child: Text('Herido')),
              DropdownMenuItem(value: 'atrapado', child: Text('Atrapado')),
              DropdownMenuItem(value: 'enfermo', child: Text('Enfermo')),
              DropdownMenuItem(value: 'muerto', child: Text('Muerto')),
              DropdownMenuItem(
                value: 'desconocido',
                child: Text('Desconocido'),
              ),
            ],
            onChanged: (val) {
              if (val != null) setState(() => _estadoAparente = val);
            },
          ),
          const SizedBox(height: 12),
          DropdownButtonFormField<String>(
            initialValue: _contexto,
            decoration: const InputDecoration(
              labelText: 'Contexto del avistamiento',
              border: OutlineInputBorder(),
            ),
            items: const [
              DropdownMenuItem(
                value: 'observacion_casual',
                child: Text('Observación casual'),
              ),
              DropdownMenuItem(
                value: 'monitoreo',
                child: Text('Recorrido de monitoreo'),
              ),
              DropdownMenuItem(
                value: 'atropellamiento',
                child: Text('Atropellamiento'),
              ),
              DropdownMenuItem(value: 'rescate', child: Text('Rescate')),
              DropdownMenuItem(
                value: 'cautiverio',
                child: Text('Fauna en cautiverio'),
              ),
            ],
            onChanged: (val) {
              if (val != null) setState(() => _contexto = val);
            },
          ),
        ],
        const SizedBox(height: 20),
        SizedBox(
          height: 48,
          child: FilledButton.icon(
            onPressed: _guardando ? null : _guardarAvistamiento,
            icon: _guardando
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: Colors.white,
                    ),
                  )
                : const Icon(Icons.save_outlined),
            label: Text(
              _guardando ? 'Guardando...' : 'Guardar avistamiento',
            ),
          ),
        ),
        const SizedBox(height: 16),
      ],
    );
  }
}
