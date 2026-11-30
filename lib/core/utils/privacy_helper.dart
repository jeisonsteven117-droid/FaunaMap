import 'package:faunamap/models/avistamiento_model.dart';
import 'package:faunamap/models/especie_model.dart';

class PrivacyHelper {
  /// Determina si el usuario actual puede ver las coordenadas exactas.
  static bool puedeVerCoordenadasExactas({
    required String rolUsuario,
    required AvistamientoModel avistamiento,
    EspecieModel? especie,
  }) {
    final rol = rolUsuario.toLowerCase();
    if (rol == 'experto' || rol == 'autoridad') {
      return true;
    }

    // Nunca exponer ubicación exacta de nidos o madrigueras a usuarios públicos
    final tipo = avistamiento.tipoRegistro.toLowerCase();
    if (tipo == 'nido' || tipo == 'madriguera') {
      return false;
    }

    final nivel = especie?.nivelPrivacidadGps.toLowerCase() ?? 'publica';
    return nivel == 'publica';
  }

  /// Devuelve el texto de ubicación listo para mostrar en pantalla.
  static String formatearUbicacion({
    required String rolUsuario,
    required AvistamientoModel avistamiento,
    EspecieModel? especie,
    String zonaReferencia = 'Área Metropolitana de Bucaramanga',
  }) {
    if (avistamiento.latitud == null || avistamiento.longitud == null) {
      return 'Ubicación no registrada';
    }

    if (puedeVerCoordenadasExactas(
      rolUsuario: rolUsuario,
      avistamiento: avistamiento,
      especie: especie,
    )) {
      final lat = avistamiento.latitud!.toStringAsFixed(5);
      final lng = avistamiento.longitud!.toStringAsFixed(5);
      return '$lat, $lng (${avistamiento.origenGps})';
    }

    final tipo = avistamiento.tipoRegistro.toLowerCase();
    if (tipo == 'nido' || tipo == 'madriguera') {
      return 'Ubicación protegida (sitio de refugio/reproducción)';
    }

    final nivel = especie?.nivelPrivacidadGps.toLowerCase() ?? 'publica';
    if (nivel == 'generalizada') {
      // Coordenadas aproximadas (2 decimales ≈ ~1.1 km de radio)
      final latAprox = avistamiento.latitud!.toStringAsFixed(2);
      final lngAprox = avistamiento.longitud!.toStringAsFixed(2);
      return '$zonaReferencia (~$latAprox, ~$lngAprox)';
    }

    return 'Ubicación restringida (solo investigadores y autoridades)';
  }
}
