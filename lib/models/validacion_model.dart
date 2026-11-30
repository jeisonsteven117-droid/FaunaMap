class ValidacionModel {
  final String id;
  final String avistamientoId;
  final String expertoId;
  final int? especiePropuestaId;
  final String
      nivelCerteza; // confirmado | probable | posible | no_identificable
  final String decision; // validado | corregido | rechazado
  final String motivo;
  final String fechaRevision;

  ValidacionModel({
    required this.id,
    required this.avistamientoId,
    required this.expertoId,
    this.especiePropuestaId,
    required this.nivelCerteza,
    required this.decision,
    required this.motivo,
    required this.fechaRevision,
  });

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'avistamiento_id': avistamientoId,
      'experto_id': expertoId,
      'especie_propuesta_id': especiePropuestaId,
      'nivel_certeza': nivelCerteza,
      'decision': decision,
      'motivo': motivo,
      'fecha_revision': fechaRevision,
    };
  }

  factory ValidacionModel.fromMap(Map<String, dynamic> map) {
    return ValidacionModel(
      id: map['id'] as String,
      avistamientoId: map['avistamiento_id'] as String,
      expertoId: map['experto_id'] as String,
      especiePropuestaId: map['especie_propuesta_id'] as int?,
      nivelCerteza: map['nivel_certeza'] as String,
      decision: map['decision'] as String,
      motivo: map['motivo'] as String,
      fechaRevision: map['fecha_revision'] as String,
    );
  }
}
