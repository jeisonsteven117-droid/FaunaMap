import 'package:flutter/material.dart';

class AppColors {
  // Paleta principal
  static const Color primary = Color(0xFF1B3B2B); // Verde bosque profundo
  static const Color primaryLight = Color(0xFF2E5E46);
  static const Color accent = Color(0xFF7FA99B); // Verde salvia suave
  static const Color background = Color(0xFFF6F7F5);
  static const Color surface = Colors.white;
  static const Color textPrimary = Color(0xFF1C2420);
  static const Color textSecondary = Color(0xFF5C6B63);

  // Estados de conservación
  static const Color comun = Color(0xFF5B8C75);
  static const Color nativa = Color(0xFF2E7D32);
  static const Color amenazada = Color(0xFFD97706);
  static const Color invasora = Color(0xFFC62828);

  // Estados de validación y alertas
  static const Color validado = Color(0xFF2E7D32);
  static const Color pendiente = Color(0xFF78909C);
  static const Color discrepancia = Color(0xFFE65100);
  static const Color alertaUrgente = Color(0xFFB71C1C);

  static Color colorPorConservacion(String estado) {
    switch (estado.toLowerCase()) {
      case 'nativa':
        return nativa;
      case 'amenazada':
      case 'protegida':
        return amenazada;
      case 'invasora':
        return invasora;
      default:
        return comun;
    }
  }
}
