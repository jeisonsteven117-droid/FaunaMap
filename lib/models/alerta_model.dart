class AlertaModel {
  final String id;
  final String avistamientoId;
  final String tipoAlerta; // herido | atrapado | cautiverio | trafico | riesgo
  final bool riesgoInmediato;
  final String? sectorReferencia;
  final String? contactoReportante;
  final String estado; // abierta | remitida | atendida

  AlertaModel({
    required this.id,
    required this.avistamientoId,
    required this.tipoAlerta,
    this.riesgoInmediato = false,
    this.sectorReferencia,
    this.contactoReportante,
    this.estado = 'abierta',
  });

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'avistamiento_id': avistamientoId,
      'tipo_alerta': tipoAlerta,
      'riesgo_inmediato': riesgoInmediato ? 1 : 0,
      'sector_referencia': sectorReferencia,
      'contacto_reportante': contactoReportante,
      'estado': estado,
    };
  }

  factory AlertaModel.fromMap(Map<String, dynamic> map) {
    return AlertaModel(
      id: map['id'] as String,
      avistamientoId: map['avistamiento_id'] as String,
      tipoAlerta: map['tipo_alerta'] as String,
      riesgoInmediato: (map['riesgo_inmediato'] as int? ?? 0) == 1,
      sectorReferencia: map['sector_referencia'] as String?,
      contactoReportante: map['contacto_reportante'] as String?,
      estado: map['estado'] as String? ?? 'abierta',
    );
  }
}
