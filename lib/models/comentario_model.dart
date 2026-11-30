class ComentarioModel {
  final String id;
  final String avistamientoId;
  final String usuarioId;
  final String autorNombre;
  final String autorRol; // 'ciudadano' | 'experto'
  final String contenido;
  final String fechaHora;

  const ComentarioModel({
    required this.id,
    required this.avistamientoId,
    required this.usuarioId,
    required this.autorNombre,
    required this.autorRol,
    required this.contenido,
    required this.fechaHora,
  });

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'avistamiento_id': avistamientoId,
      'usuario_id': usuarioId,
      'autor_nombre': autorNombre,
      'autor_rol': autorRol,
      'contenido': contenido,
      'fecha_hora': fechaHora,
    };
  }

  factory ComentarioModel.fromMap(Map<String, dynamic> map) {
    return ComentarioModel(
      id: map['id'] as String,
      avistamientoId: map['avistamiento_id'] as String,
      usuarioId: map['usuario_id'] as String,
      autorNombre: map['autor_nombre'] as String,
      autorRol: map['autor_rol'] as String? ?? 'ciudadano',
      contenido: map['contenido'] as String,
      fechaHora: map['fecha_hora'] as String,
    );
  }
}
