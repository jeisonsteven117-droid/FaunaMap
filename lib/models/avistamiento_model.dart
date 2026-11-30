class AvistamientoModel {
  final String id;
  final String usuarioId;
  final int? especieId;
  final double? latitud;
  final double? longitud;
  final String origenGps; // vivo | exif | manual
  final String fechaHora;
  final String tipoRegistro; // animal_vivo | muerto | huella | nido | canto
  final String? habitat;
  final String? abundancia;
  final String? comportamiento;
  final String estadoAparente; // normal | herido | enfermo | atrapado | muerto
  final String
      contexto; // observacion_casual | monitoreo | atropellamiento | rescate
  final String? notas;
  final String? iaSugerencia;
  final double? iaConfianza;
  final String
      estadoValidacion; // pendiente | validado | rechazado | discrepancia
  final String syncStatus; // pendiente | sincronizado

  AvistamientoModel({
    required this.id,
    required this.usuarioId,
    this.especieId,
    this.latitud,
    this.longitud,
    required this.origenGps,
    required this.fechaHora,
    this.tipoRegistro = 'animal_vivo',
    this.habitat,
    this.abundancia,
    this.comportamiento,
    this.estadoAparente = 'normal',
    this.contexto = 'observacion_casual',
    this.notas,
    this.iaSugerencia,
    this.iaConfianza,
    this.estadoValidacion = 'pendiente',
    this.syncStatus = 'pendiente',
  });

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'usuario_id': usuarioId,
      'especie_id': especieId,
      'latitud': latitud,
      'longitud': longitud,
      'origen_gps': origenGps,
      'fecha_hora': fechaHora,
      'tipo_registro': tipoRegistro,
      'habitat': habitat,
      'abundancia': abundancia,
      'comportamiento': comportamiento,
      'estado_aparente': estadoAparente,
      'contexto': contexto,
      'notas': notas,
      'ia_sugerencia': iaSugerencia,
      'ia_confianza': iaConfianza,
      'estado_validacion': estadoValidacion,
      'sync_status': syncStatus,
    };
  }

  factory AvistamientoModel.fromMap(Map<String, dynamic> map) {
    return AvistamientoModel(
      id: map['id'] as String,
      usuarioId: map['usuario_id'] as String,
      especieId: map['especie_id'] as int?,
      latitud: (map['latitud'] as num?)?.toDouble(),
      longitud: (map['longitud'] as num?)?.toDouble(),
      origenGps: map['origen_gps'] as String,
      fechaHora: map['fecha_hora'] as String,
      tipoRegistro: map['tipo_registro'] as String? ?? 'animal_vivo',
      habitat: map['habitat'] as String?,
      abundancia: map['abundancia'] as String?,
      comportamiento: map['comportamiento'] as String?,
      estadoAparente: map['estado_aparente'] as String? ?? 'normal',
      contexto: map['contexto'] as String? ?? 'observacion_casual',
      notas: map['notas'] as String?,
      iaSugerencia: map['ia_sugerencia'] as String?,
      iaConfianza: (map['ia_confianza'] as num?)?.toDouble(),
      estadoValidacion: map['estado_validacion'] as String? ?? 'pendiente',
      syncStatus: map['sync_status'] as String? ?? 'pendiente',
    );
  }
}
