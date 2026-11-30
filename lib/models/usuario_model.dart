class UsuarioModel {
  final String id;
  final String nombre;
  final String correo;
  final String rol; // ciudadano | experto | autoridad
  final int puntos;
  final String titulo;

  UsuarioModel({
    required this.id,
    required this.nombre,
    required this.correo,
    this.rol = 'ciudadano',
    this.puntos = 0,
    this.titulo = 'Observador Curioso',
  });

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'nombre': nombre,
      'correo': correo,
      'rol': rol,
      'puntos': puntos,
      'titulo': titulo,
    };
  }

  factory UsuarioModel.fromMap(Map<String, dynamic> map) {
    return UsuarioModel(
      id: map['id'] as String,
      nombre: map['nombre'] as String,
      correo: map['correo'] as String,
      rol: map['rol'] as String? ?? 'ciudadano',
      puntos: map['puntos'] as int? ?? 0,
      titulo: map['titulo'] as String? ?? 'Observador Curioso',
    );
  }
}
