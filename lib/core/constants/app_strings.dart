class AppStrings {
  static const String protocoloCampoTitulo =
      'Protocolo de observación responsable';

  static const String protocoloCampoMensaje =
      'Observe la fauna silvestre sin alterar su comportamiento. Mantenga una '
      'distancia segura, no persiga ni manipule al animal y evite acercarse a '
      'nidos, madrigueras o sitios de reproducción. No utilice flash, cebos ni '
      'sonidos para atraerlo. Si el animal está herido o atrapado, regístrelo '
      'desde una distancia segura y genere una alerta ambiental.';

  static const Map<String, String> consejosPorGrupo = {
    'Aves':
        'Evite acercarse a nidos o aves incubando; use zoom en lugar de avanzar.',
    'Mamíferos':
        'Mantenga distancia prudente; pueden reaccionar de forma defensiva si se sienten acorralados.',
    'Anfibios':
        'No los toque ni use flash; su piel es altamente sensible a sustancias externas y luz fuerte.',
    'Reptiles':
        'No intente manipularlos ni moverlos; fotografíe desde una distancia segura.',
    'Insectos':
        'No capture al organismo ni dañe flores o sustratos donde se alimenta.',
    'Invertebrados':
        'Evite el contacto directo, especialmente con especies invasoras como el caracol africano.',
  };

  static String consejoParaGrupo(String grupo) {
    return consejosPorGrupo[grupo] ??
        'Mantenga una distancia segura y evite perturbar el entorno del organismo.';
  }

  static String enlaceSiBColombia(String nombreCientifico) {
    final query = Uri.encodeComponent(nombreCientifico);
    return 'https://catalogo.biodiversidad.co/search?q=$query';
  }

  static String enlaceINaturalist(String nombreCientifico) {
    final query = Uri.encodeComponent(nombreCientifico);
    return 'https://colombia.inaturalist.org/search?q=$query';
  }
}
