import 'dart:convert';
import 'dart:io';
import 'package:http/http.dart' as http;
import 'package:faunamap/data/local/daos/especie_dao.dart';
import 'package:faunamap/models/especie_model.dart';

class ResultadoIdentificacion {
  final String sugerencia;
  final double confianza; // 0.0 a 1.0
  final String rangoTaxonomico; // especie | genero | familia | orden
  final String justificacion;
  final String origen; // 'gemini' | 'offline'
  final EspecieModel? especieLocal;

  const ResultadoIdentificacion({
    required this.sugerencia,
    required this.confianza,
    required this.rangoTaxonomico,
    required this.justificacion,
    required this.origen,
    this.especieLocal,
  });

  String get porcentajeTexto => '${(confianza * 100).round()}%';
}

class IaService {
  final EspecieDao _especieDao = EspecieDao();

  static const List<String> _modelosGemini = [
    'gemini-3.8-flash',
    'gemini-3.5-flash-lite',
  ];

  /// Asistente 100% offline que sugiere taxones del catálogo local de SQLite
  /// a partir del grupo biológico y palabras clave/rasgos observables.
  Future<List<ResultadoIdentificacion>> sugerirOfflinePorRasgos({
    String? grupoBiologico,
    String consultaRasgos = '',
  }) async {
    final todas = await _especieDao.obtenerTodas();
    final texto = consultaRasgos.trim().toLowerCase();
    final palabras =
        texto.split(RegExp(r'\s+')).where((p) => p.length >= 2).toList();

    final List<ResultadoIdentificacion> candidatos = [];

    for (final especie in todas) {
      double puntaje = 0.0;
      final List<String> coincidencias = [];

      final grupoCoincide = grupoBiologico == null ||
          grupoBiologico == 'Todos' ||
          especie.grupoBiologico.toLowerCase() == grupoBiologico.toLowerCase();

      if (grupoBiologico != null && grupoBiologico != 'Todos') {
        if (!grupoCoincide) continue;
        puntaje += 0.35;
        coincidencias.add('Grupo: ${especie.grupoBiologico}');
      }

      if (palabras.isNotEmpty) {
        final bolsaTexto = [
          especie.nombreComun,
          especie.nombreCientifico ?? '',
          especie.nombresColoquiales ?? '',
          especie.infoEducativa ?? '',
          especie.grupoBiologico,
        ].join(' ').toLowerCase();

        int aciertos = 0;
        for (final palabra in palabras) {
          if (bolsaTexto.contains(palabra)) {
            aciertos++;
          }
        }

        if (aciertos == 0 &&
            (grupoBiologico == null || grupoBiologico == 'Todos')) {
          continue;
        }

        if (aciertos > 0) {
          final proporcion = aciertos / palabras.length;
          puntaje += 0.45 * proporcion;
          coincidencias.add(
            'Coincide con rasgos/nombre ($aciertos/${palabras.length})',
          );
        }
      } else {
        puntaje += 0.20;
      }

      final confianza = puntaje.clamp(0.25, 0.85);
      final etiqueta = especie.nombreCientifico != null &&
              especie.nombreCientifico!.isNotEmpty
          ? '${especie.nombreComun} (${especie.nombreCientifico})'
          : especie.nombreComun;

      candidatos.add(
        ResultadoIdentificacion(
          sugerencia: etiqueta,
          confianza: confianza,
          rangoTaxonomico: especie.rangoTaxonomico,
          justificacion: coincidencias.isEmpty
              ? 'Coincidencia general en catálogo local de Santander.'
              : coincidencias.join(' • '),
          origen: 'offline',
          especieLocal: especie,
        ),
      );
    }

    candidatos.sort((a, b) => b.confianza.compareTo(a.confianza));
    return candidatos.take(6).toList();
  }

  /// Preanálisis real de una fotografía usando Gemini API (nivel gratuito de Google AI Studio).
  Future<ResultadoIdentificacion> preanalizarFotoConGemini({
    required File archivoImagen,
    required String apiKey,
  }) async {
    final clave = apiKey.trim();
    if (clave.isEmpty) {
      throw Exception('Ingresa tu API Key de Google AI Studio.');
    }

    final bytes = await archivoImagen.readAsBytes();
    final imagenBase64 = base64Encode(bytes);
    final rutaLower = archivoImagen.path.toLowerCase();
    final mimeType = rutaLower.endsWith('.png')
        ? 'image/png'
        : rutaLower.endsWith('.webp')
            ? 'image/webp'
            : 'image/jpeg';

    const prompt = '''
Eres un biólogo especialista en fauna de Colombia (Santander).
Analiza la fotografía y devuelve ÚNICAMENTE un objeto JSON válido con esta estructura exacta:
{
  "nombre_comun": "Nombre común en español",
  "nombre_cientifico": "Nombre científico o taxón superior",
  "rango_taxonomico": "especie | genero | familia | orden",
  "confianza": 0.75,
  "justificacion": "Explicación breve en español de los rasgos observables (máximo 2 frases)"
}
Reglas estrictas:
- Si el individuo es una ninfa, larva, juvenil o la foto no permite asegurar la especie exacta, detente en "orden", "familia" o "genero" y explícalo en "justificacion".
- "confianza" debe ser un número decimal entre 0.0 y 1.0.
- Si no se observa fauna en la imagen, responde nombre_comun "Sin fauna identificable", rango_taxonomico "orden" y confianza 0.1.
''';

    final cuerpo = jsonEncode({
      'contents': [
        {
          'parts': [
            {'text': prompt},
            {
              'inline_data': {
                'mime_type': mimeType,
                'data': imagenBase64,
              },
            },
          ],
        },
      ],
      'generationConfig': {
        'responseMimeType': 'application/json',
      },
    });

    http.Response? respuesta;
    String? ultimoError;

    for (final modelo in _modelosGemini) {
      final uri = Uri.parse(
        'https://generativelanguage.googleapis.com/v1beta/models/$modelo:generateContent?key=$clave',
      );

      final res = await http
          .post(
            uri,
            headers: {'Content-Type': 'application/json'},
            body: cuerpo,
          )
          .timeout(const Duration(seconds: 35));

      if (res.statusCode == 200) {
        respuesta = res;
        break;
      }

      ultimoError = _extraerMensajeError(res);

      // Si es 404 o 503 probamos el siguiente modelo de respaldo
      if (res.statusCode != 404 && res.statusCode != 503) {
        break;
      }
    }

    if (respuesta == null) {
      throw Exception(ultimoError ?? 'No se pudo conectar con Gemini API.');
    }

    final decoded = jsonDecode(respuesta.body) as Map<String, dynamic>;
    final candidates = decoded['candidates'] as List<dynamic>?;
    if (candidates == null || candidates.isEmpty) {
      throw Exception('La IA no devolvió resultados para esta imagen.');
    }

    final parts = candidates.first['content']['parts'] as List<dynamic>;
    String textoCrudo = '';
    for (final part in parts) {
      if (part is Map<String, dynamic> &&
          part['thought'] != true &&
          part['text'] != null) {
        textoCrudo = part['text'] as String;
        break;
      }
    }
    if (textoCrudo.isEmpty && parts.isNotEmpty) {
      textoCrudo = (parts.last['text'] as String?) ?? '';
    }

    final textoLimpio =
        textoCrudo.replaceAll('```json', '').replaceAll('```', '').trim();

    final datos = jsonDecode(textoLimpio) as Map<String, dynamic>;
    final nombreComun =
        (datos['nombre_comun'] as String?)?.trim() ?? 'Taxón sin determinar';
    final nombreCientifico = (datos['nombre_cientifico'] as String?)?.trim();
    final rango = (datos['rango_taxonomico'] as String?)?.trim() ?? 'orden';
    final confianzaNum = (datos['confianza'] as num?)?.toDouble() ?? 0.5;
    final justificacion = (datos['justificacion'] as String?)?.trim() ??
        'Identificación preliminar generada por IA.';

    final etiqueta = (nombreCientifico != null && nombreCientifico.isNotEmpty)
        ? '$nombreComun ($nombreCientifico)'
        : nombreComun;

    // Intenta enlazar automáticamente si ya existe en el catálogo local de SQLite
    EspecieModel? coincidenciaLocal;
    if (nombreCientifico != null && nombreCientifico.isNotEmpty) {
      final buscadas = await _especieDao.buscarPorTexto(nombreCientifico);
      if (buscadas.isNotEmpty) coincidenciaLocal = buscadas.first;
    }
    if (coincidenciaLocal == null) {
      final buscadas = await _especieDao.buscarPorTexto(nombreComun);
      if (buscadas.isNotEmpty) coincidenciaLocal = buscadas.first;
    }

    return ResultadoIdentificacion(
      sugerencia: etiqueta,
      confianza: confianzaNum.clamp(0.0, 1.0),
      rangoTaxonomico: rango,
      justificacion: justificacion,
      origen: 'gemini',
      especieLocal: coincidenciaLocal,
    );
  }

  String _extraerMensajeError(http.Response res) {
    try {
      final data = jsonDecode(res.body) as Map<String, dynamic>;
      final msg = data['error']?['message'] as String?;
      if (msg != null && msg.isNotEmpty) {
        return 'Error HTTP ${res.statusCode}: $msg';
      }
    } catch (_) {}
    return 'Error HTTP ${res.statusCode}: revisa tu API Key o conexión a internet.';
  }
}
