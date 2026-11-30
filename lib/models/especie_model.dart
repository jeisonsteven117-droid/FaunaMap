class EspecieModel {
  final int? id;
  final String nombreComun;
  final String? nombreCientifico;
  final String? nombresColoquiales;
  final String grupoBiologico; // Aves, Mamíferos, Anfibios, Reptiles, etc.
  final String rangoTaxonomico; // especie | genero | familia | orden
  final String estadoConservacion; // comun | nativa | amenazada | invasora
  final String nivelPrivacidadGps; // publica | generalizada | restringida
  final String? urlCatalogo;
  final String? infoEducativa;

  EspecieModel({
    this.id,
    required this.nombreComun,
    this.nombreCientifico,
    this.nombresColoquiales,
    required this.grupoBiologico,
    this.rangoTaxonomico = 'especie',
    this.estadoConservacion = 'comun',
    this.nivelPrivacidadGps = 'publica',
    this.urlCatalogo,
    this.infoEducativa,
  });

  Map<String, dynamic> toMap() {
    return {
      if (id != null) 'id': id,
      'nombre_comun': nombreComun,
      'nombre_cientifico': nombreCientifico,
      'nombres_coloquiales': nombresColoquiales,
      'grupo_biologico': grupoBiologico,
      'rango_taxonomico': rangoTaxonomico,
      'estado_conservacion': estadoConservacion,
      'nivel_privacidad_gps': nivelPrivacidadGps,
      'url_catalogo': urlCatalogo,
      'info_educativa': infoEducativa,
    };
  }

  factory EspecieModel.fromMap(Map<String, dynamic> map) {
    return EspecieModel(
      id: map['id'] as int?,
      nombreComun: map['nombre_comun'] as String,
      nombreCientifico: map['nombre_cientifico'] as String?,
      nombresColoquiales: map['nombres_coloquiales'] as String?,
      grupoBiologico: map['grupo_biologico'] as String,
      rangoTaxonomico: map['rango_taxonomico'] as String? ?? 'especie',
      estadoConservacion: map['estado_conservacion'] as String? ?? 'comun',
      nivelPrivacidadGps: map['nivel_privacidad_gps'] as String? ?? 'publica',
      urlCatalogo: map['url_catalogo'] as String?,
      infoEducativa: map['info_educativa'] as String?,
    );
  }
}
