class EvidenciaModel {
  final String id;
  final String avistamientoId;
  final String tipo; // foto | video | audio
  final String rutaLocal;
  final String? urlRemota;
  final String? formato;

  EvidenciaModel({
    required this.id,
    required this.avistamientoId,
    required this.tipo,
    required this.rutaLocal,
    this.urlRemota,
    this.formato,
  });

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'avistamiento_id': avistamientoId,
      'tipo': tipo,
      'ruta_local': rutaLocal,
      'url_remota': urlRemota,
      'formato': formato,
    };
  }

  factory EvidenciaModel.fromMap(Map<String, dynamic> map) {
    return EvidenciaModel(
      id: map['id'] as String,
      avistamientoId: map['avistamiento_id'] as String,
      tipo: map['tipo'] as String,
      rutaLocal: map['ruta_local'] as String,
      urlRemota: map['url_remota'] as String?,
      formato: map['formato'] as String?,
    );
  }
}
