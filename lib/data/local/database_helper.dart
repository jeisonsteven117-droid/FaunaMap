import 'package:sqflite/sqflite.dart';
import 'package:path/path.dart';

class DatabaseHelper {
  static final DatabaseHelper instance = DatabaseHelper._init();
  static Database? _database;

  DatabaseHelper._init();

  Future<Database> get database async {
    if (_database != null) return _database!;
    _database = await _initDB('faunamap.db');
    return _database!;
  }

  Future<Database> _initDB(String filePath) async {
    final dbPath = await getDatabasesPath();
    final path = join(dbPath, filePath);

    return await openDatabase(
      path,
      version: 6,
      onCreate: _createDB,
      onUpgrade: (db, oldVersion, newVersion) async {
        if (oldVersion < 2) {
          await db.execute(
            "ALTER TABLE especies ADD COLUMN rango_taxonomico TEXT NOT NULL DEFAULT 'especie'",
          );
        }
        if (oldVersion < 3) {
          await _insertarCatalogoSantander(db);
        }
        if (oldVersion < 4) {
          await _crearTablaComentarios(db);
        }
        if (oldVersion < 5) {
          await _insertarDatosDemo(db);
        }
        if (oldVersion < 6) {
          await _crearTablaConfiguracion(db);
        }
      },
    );
  }

  Future<void> _createDB(Database db, int version) async {
    await db.execute('''
      CREATE TABLE usuarios (
        id TEXT PRIMARY KEY,
        nombre TEXT NOT NULL,
        correo TEXT UNIQUE NOT NULL,
        rol TEXT NOT NULL DEFAULT 'ciudadano',
        puntos INTEGER DEFAULT 0,
        titulo TEXT DEFAULT 'Observador Curioso'
      )
    ''');

    await db.execute('''
      CREATE TABLE especies (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        nombre_comun TEXT NOT NULL,
        nombre_cientifico TEXT,
        nombres_coloquiales TEXT,
        grupo_biologico TEXT NOT NULL,
        rango_taxonomico TEXT NOT NULL DEFAULT 'especie',
        estado_conservacion TEXT NOT NULL DEFAULT 'comun',
        nivel_privacidad_gps TEXT NOT NULL DEFAULT 'publica',
        url_catalogo TEXT,
        info_educativa TEXT
      )
    ''');

    await db.execute('''
      CREATE TABLE avistamientos (
        id TEXT PRIMARY KEY,
        usuario_id TEXT NOT NULL,
        especie_id INTEGER,
        latitud REAL,
        longitud REAL,
        origen_gps TEXT NOT NULL,
        fecha_hora TEXT NOT NULL,
        tipo_registro TEXT NOT NULL DEFAULT 'animal_vivo',
        habitat TEXT,
        abundancia TEXT,
        comportamiento TEXT,
        estado_aparente TEXT DEFAULT 'normal',
        contexto TEXT DEFAULT 'observacion_casual',
        notas TEXT,
        ia_sugerencia TEXT,
        ia_confianza REAL,
        estado_validacion TEXT NOT NULL DEFAULT 'pendiente',
        sync_status TEXT NOT NULL DEFAULT 'pendiente',
        FOREIGN KEY (usuario_id) REFERENCES usuarios(id),
        FOREIGN KEY (especie_id) REFERENCES especies(id)
      )
    ''');

    await db.execute('''
      CREATE TABLE evidencias (
        id TEXT PRIMARY KEY,
        avistamiento_id TEXT NOT NULL,
        tipo TEXT NOT NULL,
        ruta_local TEXT NOT NULL,
        url_remota TEXT,
        formato TEXT,
        FOREIGN KEY (avistamiento_id) REFERENCES avistamientos(id) ON DELETE CASCADE
      )
    ''');

    await db.execute('''
      CREATE TABLE validaciones (
        id TEXT PRIMARY KEY,
        avistamiento_id TEXT NOT NULL,
        experto_id TEXT NOT NULL,
        especie_propuesta_id INTEGER,
        nivel_certeza TEXT NOT NULL,
        decision TEXT NOT NULL,
        motivo TEXT NOT NULL,
        fecha_revision TEXT NOT NULL,
        FOREIGN KEY (avistamiento_id) REFERENCES avistamientos(id) ON DELETE CASCADE,
        FOREIGN KEY (experto_id) REFERENCES usuarios(id)
      )
    ''');

    await db.execute('''
      CREATE TABLE alertas_ambientales (
        id TEXT PRIMARY KEY,
        avistamiento_id TEXT NOT NULL,
        tipo_alerta TEXT NOT NULL,
        riesgo_inmediato INTEGER NOT NULL DEFAULT 0,
        sector_referencia TEXT,
        contacto_reportante TEXT,
        estado TEXT NOT NULL DEFAULT 'abierta',
        FOREIGN KEY (avistamiento_id) REFERENCES avistamientos(id) ON DELETE CASCADE
      )
    ''');

    await _crearTablaComentarios(db);
    await _crearTablaConfiguracion(db);
    await _seedDatosIniciales(db);
  }

  Future<void> _seedDatosIniciales(Database db) async {
    await db.insert('usuarios', {
      'id': 'usr_01',
      'nombre': 'Jeison Patarroyo',
      'correo': 'jeison@uts.edu.co',
      'rol': 'ciudadano',
      'puntos': 380,
      'titulo': 'Rastreador de Fauna',
    });

    await db.insert('especies', {
      'nombre_comun': 'Zarigüeya Común',
      'nombre_cientifico': 'Didelphis marsupialis',
      'nombres_coloquiales': 'chucha, fara, runcho, zorro chucho',
      'grupo_biologico': 'Mamíferos',
      'rango_taxonomico': 'especie',
      'estado_conservacion': 'comun',
      'nivel_privacidad_gps': 'publica',
      'url_catalogo': 'https://es.wikipedia.org/wiki/Didelphis_marsupialis',
      'info_educativa':
          'Marsupial nativo clave para el control de plagas y dispersión de semillas.',
    });

    await db.insert('especies', {
      'nombre_comun': 'Rana Venenosa de Rayas Amarillas',
      'nombre_cientifico': 'Dendrobates truncatus',
      'nombres_coloquiales': 'rana dardo, ranita amarilla',
      'grupo_biologico': 'Anfibios',
      'rango_taxonomico': 'especie',
      'estado_conservacion': 'amenazada',
      'nivel_privacidad_gps': 'restringida',
      'url_catalogo': 'https://catalogo.biodiversidad.co',
      'info_educativa':
          'Especie endémica de Colombia y bioindicador de ecosistemas saludables.',
    });

    await db.insert('especies', {
      'nombre_comun': 'Caracol Gigante Africano',
      'nombre_cientifico': 'Lissachatina fulica',
      'nombres_coloquiales': 'caracol africano, caracol gigante',
      'grupo_biologico': 'Moluscos',
      'rango_taxonomico': 'especie',
      'estado_conservacion': 'invasora',
      'nivel_privacidad_gps': 'publica',
      'url_catalogo': 'https://catalogo.biodiversidad.co',
      'info_educativa':
          'Especie exótica invasora de riesgo agrícola y sanitario. No manipular.',
    });

    await _insertarCatalogoSantander(db);
    await _insertarDatosDemo(db);
  }

  Future<void> _insertarCatalogoSantander(Database db) async {
    final catalogo = [
      {
        'nombre_comun': 'Araña (Orden Araneae)',
        'nombre_cientifico': 'Araneae',
        'nombres_coloquiales': 'araña, arácnido, tejedora, arañita',
        'grupo_biologico': 'Insectos y Artrópodos',
        'rango_taxonomico': 'orden',
        'estado_conservacion': 'comun',
        'nivel_privacidad_gps': 'publica',
        'info_educativa':
            'Depredadores esenciales en el control natural de mosquitos y otros insectos urbanos.',
      },
      {
        'nombre_comun': 'Mantis (Orden Mantodea)',
        'nombre_cientifico': 'Mantodea',
        'nombres_coloquiales': 'mantis, rezadora, mamboretá, tatadiós, ninfa',
        'grupo_biologico': 'Insectos y Artrópodos',
        'rango_taxonomico': 'orden',
        'estado_conservacion': 'nativa',
        'nivel_privacidad_gps': 'publica',
        'info_educativa':
            'Insectos depredadores de emboscada; en estadio de ninfa suelen clasificarse a nivel de orden.',
      },
      {
        'nombre_comun': 'Torito / Diablito (Familia Membracidae)',
        'nombre_cientifico': 'Membracidae',
        'nombres_coloquiales': 'diablito, torito, periquito, saltador de árbol',
        'grupo_biologico': 'Insectos y Artrópodos',
        'rango_taxonomico': 'familia',
        'estado_conservacion': 'nativa',
        'nivel_privacidad_gps': 'publica',
        'info_educativa':
            'Pequeños hemípteros con pronotos ornamentados que imitan espinas o semillas.',
      },
      {
        'nombre_comun': 'Mariposa / Polilla (Orden Lepidoptera)',
        'nombre_cientifico': 'Lepidoptera',
        'nombres_coloquiales': 'mariposa, polilla, oruga, gusano',
        'grupo_biologico': 'Insectos y Artrópodos',
        'rango_taxonomico': 'orden',
        'estado_conservacion': 'comun',
        'nivel_privacidad_gps': 'publica',
        'info_educativa':
            'Polinizadores clave y bioindicadores sensibles a cambios en la vegetación local.',
      },
      {
        'nombre_comun': 'Escorpión / Alacrán (Orden Scorpiones)',
        'nombre_cientifico': 'Scorpiones',
        'nombres_coloquiales': 'alacrán, escorpión',
        'grupo_biologico': 'Insectos y Artrópodos',
        'rango_taxonomico': 'orden',
        'estado_conservacion': 'nativa',
        'nivel_privacidad_gps': 'publica',
        'info_educativa':
            'Arácnidos nocturnos controladores de plagas; observar a distancia sin manipular.',
      },
      {
        'nombre_comun': 'Escarabajo (Orden Coleoptera)',
        'nombre_cientifico': 'Coleoptera',
        'nombres_coloquiales': 'escarabajo, cucarrón, mariquita',
        'grupo_biologico': 'Insectos y Artrópodos',
        'rango_taxonomico': 'orden',
        'estado_conservacion': 'comun',
        'nivel_privacidad_gps': 'publica',
        'info_educativa':
            'El orden más diverso de insectos; cumplen funciones de reciclaje orgánico y polinización.',
      },
      {
        'nombre_comun': 'Iguana Verde',
        'nombre_cientifico': 'Iguana iguana',
        'nombres_coloquiales': 'iguana, lagarto verde',
        'grupo_biologico': 'Reptiles',
        'rango_taxonomico': 'especie',
        'estado_conservacion': 'nativa',
        'nivel_privacidad_gps': 'publica',
        'info_educativa':
            'Reptil arborícola herbívoro frecuente en parques y bordes de quebradas en Bucaramanga.',
      },
      {
        'nombre_comun': 'Lagartija / Lobito (Género Anolis)',
        'nombre_cientifico': 'Anolis sp.',
        'nombres_coloquiales': 'lagartija, camaleón, anolis, lagarto',
        'grupo_biologico': 'Reptiles',
        'rango_taxonomico': 'genero',
        'estado_conservacion': 'comun',
        'nivel_privacidad_gps': 'publica',
        'info_educativa':
            'Pequeños lagartos insectívoros comunes en muros, jardines y troncos.',
      },
      {
        'nombre_comun': 'Bichofué / Cristofué',
        'nombre_cientifico': 'Pitangus sulphuratus',
        'nombres_coloquiales':
            'bichofué, cristofué, pecho amarillo, pájaro amarillo',
        'grupo_biologico': 'Aves',
        'rango_taxonomico': 'especie',
        'estado_conservacion': 'comun',
        'nivel_privacidad_gps': 'publica',
        'info_educativa':
            'Ave urbana muy vocal con vientre amarillo brillante y antifaz negro.',
      },
      {
        'nombre_comun': 'Azulejo Común',
        'nombre_cientifico': 'Thraupis episcopus',
        'nombres_coloquiales': 'azulejo, pájaro azul, tangara azul',
        'grupo_biologico': 'Aves',
        'rango_taxonomico': 'especie',
        'estado_conservacion': 'comun',
        'nivel_privacidad_gps': 'publica',
        'info_educativa':
            'Ave frugívora e insectívora de plumaje azul celeste, muy común en zonas arboladas.',
      },
      {
        'nombre_comun': 'Mirla Embarradora',
        'nombre_cientifico': 'Turdus ignobilis',
        'nombres_coloquiales': 'mirla, mirla parda, tordo',
        'grupo_biologico': 'Aves',
        'rango_taxonomico': 'especie',
        'estado_conservacion': 'comun',
        'nivel_privacidad_gps': 'publica',
        'info_educativa':
            'Ave cantora de tonos pardos frecuente en parques y bordes de escarpa.',
      },
      {
        'nombre_comun': 'Colibrí (Familia Trochilidae)',
        'nombre_cientifico': 'Trochilidae',
        'nombres_coloquiales': 'colibrí, picaflor, chupaflor, tominejo',
        'grupo_biologico': 'Aves',
        'rango_taxonomico': 'familia',
        'estado_conservacion': 'nativa',
        'nivel_privacidad_gps': 'publica',
        'info_educativa':
            'Aves nectarívoras indispensables para la polinización de flora nativa y de páramo.',
      },
      {
        'nombre_comun': 'Ardilla Cola Roja',
        'nombre_cientifico': 'Notosciurus granatensis',
        'nombres_coloquiales': 'ardilla, ardilla roja, ardita',
        'grupo_biologico': 'Mamíferos',
        'rango_taxonomico': 'especie',
        'estado_conservacion': 'nativa',
        'nivel_privacidad_gps': 'publica',
        'info_educativa':
            'Roedor arborícola diurno que ayuda a dispersar frutos y semillas en parques y bosques.',
      },
      {
        'nombre_comun': 'Murciélago (Orden Chiroptera)',
        'nombre_cientifico': 'Chiroptera',
        'nombres_coloquiales': 'murciélago, vampiro, quiróptero',
        'grupo_biologico': 'Mamíferos',
        'rango_taxonomico': 'orden',
        'estado_conservacion': 'nativa',
        'nivel_privacidad_gps': 'generalizada',
        'info_educativa':
            'Controladores nocturnos de insectos y dispersores de semillas; nunca manipular sin protección.',
      },
      {
        'nombre_comun': 'Sapo Común / Sapo de Caña',
        'nombre_cientifico': 'Rhinella horribilis',
        'nombres_coloquiales': 'sapo, sapo grande, sapo común',
        'grupo_biologico': 'Anfibios',
        'rango_taxonomico': 'especie',
        'estado_conservacion': 'comun',
        'nivel_privacidad_gps': 'publica',
        'info_educativa':
            'Anfibio nocturno de piel rugosa que consume grandes cantidades de insectos.',
      },
    ];

    for (final item in catalogo) {
      final cientifico = (item['nombre_cientifico'] as String).toLowerCase();
      final comun = (item['nombre_comun'] as String).toLowerCase();

      final existentes = await db.query(
        'especies',
        columns: ['id'],
        where: 'LOWER(nombre_cientifico) = ? OR LOWER(nombre_comun) = ?',
        whereArgs: [cientifico, comun],
        limit: 1,
      );

      if (existentes.isEmpty) {
        await db.insert('especies', item);
      }
    }
  }

  Future<int?> _buscarIdEspecie(Database db, String nombreCientifico) async {
    final res = await db.query(
      'especies',
      columns: ['id'],
      where: 'LOWER(nombre_cientifico) = ?',
      whereArgs: [nombreCientifico.toLowerCase()],
      limit: 1,
    );
    if (res.isEmpty) return null;
    return res.first['id'] as int?;
  }

  Future<void> _insertarDatosDemo(Database db) async {
    final conteo =
        await db.rawQuery('SELECT COUNT(*) as total FROM avistamientos');
    final total = (conteo.first['total'] as int?) ?? 0;
    if (total > 0) return;

    await db.insert(
      'usuarios',
      {
        'id': 'usr_02',
        'nombre': 'Dra. Camila Rincón',
        'correo': 'camila.rincon@cdmb.gov.co',
        'rol': 'experto',
        'puntos': 1240,
        'titulo': 'Naturalista Experto',
      },
      conflictAlgorithm: ConflictAlgorithm.ignore,
    );

    await db.insert(
      'usuarios',
      {
        'id': 'usr_03',
        'nombre': 'Andrés Mantilla',
        'correo': 'andres.mantilla@correo.com',
        'rol': 'ciudadano',
        'puntos': 210,
        'titulo': 'Observador Curioso',
      },
      conflictAlgorithm: ConflictAlgorithm.ignore,
    );

    final idZarigueya = await _buscarIdEspecie(db, 'Didelphis marsupialis');
    final idRana = await _buscarIdEspecie(db, 'Dendrobates truncatus');
    final idCaracol = await _buscarIdEspecie(db, 'Lissachatina fulica');
    final idIguana = await _buscarIdEspecie(db, 'Iguana iguana');
    final idBichofue = await _buscarIdEspecie(db, 'Pitangus sulphuratus');

    final ahora = DateTime.now();

    final avistamientosDemo = [
      {
        'id': 'av_demo_01',
        'usuario_id': 'usr_01',
        'especie_id': idZarigueya,
        'latitud': 7.12542,
        'longitud': -73.11981,
        'origen_gps': 'vivo',
        'fecha_hora':
            ahora.subtract(const Duration(days: 3, hours: 2)).toIso8601String(),
        'tipo_registro': 'animal_vivo',
        'habitat': 'Borde de escarpa / arbolado urbano',
        'abundancia': '1 individuo',
        'comportamiento': 'Desplazamiento nocturno sobre ramas',
        'estado_aparente': 'normal',
        'contexto': 'observacion_casual',
        'notas':
            'Avistada cerca del Parque de los Niños cruzando hacia la zona verde al anochecer.',
        'ia_sugerencia': 'Zarigüeya Común (Didelphis marsupialis)',
        'ia_confianza': 0.94,
        'estado_validacion': 'validado',
        'sync_status': 'sincronizado',
      },
      {
        'id': 'av_demo_02',
        'usuario_id': 'usr_01',
        'especie_id': idRana,
        'latitud': 7.06425,
        'longitud': -73.08954,
        'origen_gps': 'vivo',
        'fecha_hora':
            ahora.subtract(const Duration(days: 2, hours: 5)).toIso8601String(),
        'tipo_registro': 'animal_vivo',
        'habitat': 'Hojarasca húmeda junto a quebrada',
        'abundancia': '2 individuos',
        'comportamiento': 'Vocalización diurna en sustrato húmedo',
        'estado_aparente': 'normal',
        'contexto': 'monitoreo_dirigido',
        'notas':
            'Individuos pequeños con líneas dorsales amarillas bien definidas cerca de Floridablanca.',
        'ia_sugerencia':
            'Rana Venenosa de Rayas Amarillas (Dendrobates truncatus)',
        'ia_confianza': 0.89,
        'estado_validacion': 'validado',
        'sync_status': 'sincronizado',
      },
      {
        'id': 'av_demo_03',
        'usuario_id': 'usr_01',
        'especie_id': idCaracol,
        'latitud': 7.13184,
        'longitud': -73.10522,
        'origen_gps': 'vivo',
        'fecha_hora':
            ahora.subtract(const Duration(days: 1, hours: 4)).toIso8601String(),
        'tipo_registro': 'animal_vivo',
        'habitat': 'Muro húmedo de jardín residencial',
        'abundancia': 'Más de 5 individuos',
        'comportamiento': 'Alimentándose sobre vegetación tras lluvia',
        'estado_aparente': 'normal',
        'contexto': 'reporte_alerta',
        'notas':
            'Concha cónica marrón con bandas claras de aprox. 9 cm. No se manipuló.',
        'ia_sugerencia': 'Caracol Gigante Africano (Lissachatina fulica)',
        'ia_confianza': 0.92,
        'estado_validacion': 'pendiente',
        'sync_status': 'pendiente',
      },
      {
        'id': 'av_demo_04',
        'usuario_id': 'usr_01',
        'especie_id': null,
        'latitud': 7.10451,
        'longitud': -73.12413,
        'origen_gps': 'vivo',
        'fecha_hora':
            ahora.subtract(const Duration(hours: 14)).toIso8601String(),
        'tipo_registro': 'animal_vivo',
        'habitat': 'Arbusto ornamental en campus universitario',
        'abundancia': '1 individuo',
        'comportamiento': 'Inmóvil en postura de emboscada',
        'estado_aparente': 'normal',
        'contexto': 'observacion_casual',
        'notas':
            'Ninfa verde pequeña (~1.5 cm) sin alas desarrolladas observada en cercanías de la UTS.',
        'ia_sugerencia': 'Mantis (Orden Mantodea)',
        'ia_confianza': 0.84,
        'estado_validacion': 'pendiente',
        'sync_status': 'pendiente',
      },
      {
        'id': 'av_demo_05',
        'usuario_id': 'usr_03',
        'especie_id': idIguana,
        'latitud': 7.11321,
        'longitud': -73.10945,
        'origen_gps': 'vivo',
        'fecha_hora':
            ahora.subtract(const Duration(hours: 9)).toIso8601String(),
        'tipo_registro': 'animal_vivo',
        'habitat': 'Copa de árbol en parque ecológico',
        'abundancia': '1 individuo',
        'comportamiento': 'Termorregulación al sol',
        'estado_aparente': 'normal',
        'contexto': 'observacion_casual',
        'notas':
            'Ejemplar adulto descansando sobre rama alta en el Parque La Flora.',
        'ia_sugerencia': 'Iguana Verde (Iguana iguana)',
        'ia_confianza': 0.96,
        'estado_validacion': 'validado',
        'sync_status': 'pendiente',
      },
      {
        'id': 'av_demo_06',
        'usuario_id': 'usr_03',
        'especie_id': idBichofue,
        'latitud': 7.11892,
        'longitud': -73.11124,
        'origen_gps': 'vivo',
        'fecha_hora':
            ahora.subtract(const Duration(hours: 3)).toIso8601String(),
        'tipo_registro': 'animal_vivo',
        'habitat': 'Cableado y árboles de parque urbano',
        'abundancia': '2 individuos',
        'comportamiento': 'Canto territorial y caza de insectos en vuelo',
        'estado_aparente': 'normal',
        'contexto': 'observacion_casual',
        'notas':
            'Pareja vocalizando cerca del Parque San Pío en horas de la mañana.',
        'ia_sugerencia': null,
        'ia_confianza': null,
        'estado_validacion': 'pendiente',
        'sync_status': 'sincronizado',
      },
    ];

    for (final av in avistamientosDemo) {
      await db.insert('avistamientos', av);
    }

    await db.insert('validaciones', {
      'id': 'val_demo_01',
      'avistamiento_id': 'av_demo_01',
      'experto_id': 'usr_02',
      'especie_propuesta_id': idZarigueya,
      'nivel_certeza': 'confirmado',
      'decision': 'validado',
      'motivo':
          'Rasgos diagnósticos claros: orejas negras redondeadas y cola prensil típica de Didelphis marsupialis en zona periurbana de Bucaramanga.',
      'fecha_revision':
          ahora.subtract(const Duration(days: 2, hours: 18)).toIso8601String(),
    });

    await db.insert('validaciones', {
      'id': 'val_demo_02',
      'avistamiento_id': 'av_demo_02',
      'experto_id': 'usr_02',
      'especie_propuesta_id': idRana,
      'nivel_certeza': 'confirmado',
      'decision': 'validado',
      'motivo':
          'Patrón de líneas dorsolaterales amarillas consistente con Dendrobates truncatus. Se mantiene privacidad GPS restringida.',
      'fecha_revision':
          ahora.subtract(const Duration(days: 1, hours: 20)).toIso8601String(),
    });

    await db.insert('validaciones', {
      'id': 'val_demo_03',
      'avistamiento_id': 'av_demo_05',
      'experto_id': 'usr_02',
      'especie_propuesta_id': idIguana,
      'nivel_certeza': 'confirmado',
      'decision': 'validado',
      'motivo':
          'Escama subtimpánica prominente y cresta dorsal características de Iguana iguana.',
      'fecha_revision':
          ahora.subtract(const Duration(hours: 6)).toIso8601String(),
    });

    await db.insert('alertas_ambientales', {
      'id': 'alt_demo_01',
      'avistamiento_id': 'av_demo_03',
      'tipo_alerta': 'especie_invasora',
      'riesgo_inmediato': 1,
      'sector_referencia': 'Sector Parque del Agua / vía Morrorico',
      'contacto_reportante': 'jeison@uts.edu.co',
      'estado': 'abierta',
    });

    await db.insert('comentarios', {
      'id': 'com_demo_01',
      'avistamiento_id': 'av_demo_01',
      'usuario_id': 'usr_03',
      'autor_nombre': 'Andrés Mantilla',
      'autor_rol': 'ciudadano',
      'contenido':
          '¡Qué buen registro! Por ese sector suelen salir después de las 7 p.m.',
      'fecha_hora':
          ahora.subtract(const Duration(days: 2, hours: 22)).toIso8601String(),
    });

    await db.insert('comentarios', {
      'id': 'com_demo_02',
      'avistamiento_id': 'av_demo_01',
      'usuario_id': 'usr_02',
      'autor_nombre': 'Dra. Camila Rincón (Validador)',
      'autor_rol': 'experto',
      'contenido':
          'Confirmada como Didelphis marsupialis. Excelente que no la molestaran.',
      'fecha_hora':
          ahora.subtract(const Duration(days: 2, hours: 18)).toIso8601String(),
    });

    await db.insert('comentarios', {
      'id': 'com_demo_03',
      'avistamiento_id': 'av_demo_04',
      'usuario_id': 'usr_01',
      'autor_nombre': 'Jeison Patarroyo',
      'autor_rol': 'ciudadano',
      'contenido':
          'Por el tamaño parece ninfa temprana, la dejé pendiente para definir si se queda a nivel de orden.',
      'fecha_hora': ahora.subtract(const Duration(hours: 12)).toIso8601String(),
    });

    await db.insert('comentarios', {
      'id': 'com_demo_04',
      'avistamiento_id': 'av_demo_03',
      'usuario_id': 'usr_02',
      'autor_nombre': 'Dra. Camila Rincón (Validador)',
      'autor_rol': 'experto',
      'contenido':
          'Recordar no tocarlos sin guantes y reportar el foco a la línea de fauna de la CDMB.',
      'fecha_hora': ahora.subtract(const Duration(hours: 10)).toIso8601String(),
    });
  }

  Future<void> _crearTablaComentarios(Database db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS comentarios (
        id TEXT PRIMARY KEY,
        avistamiento_id TEXT NOT NULL,
        usuario_id TEXT NOT NULL,
        autor_nombre TEXT NOT NULL,
        autor_rol TEXT NOT NULL DEFAULT 'ciudadano',
        contenido TEXT NOT NULL,
        fecha_hora TEXT NOT NULL,
        FOREIGN KEY (avistamiento_id) REFERENCES avistamientos(id) ON DELETE CASCADE
      )
    ''');
  }

  Future<void> _crearTablaConfiguracion(Database db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS configuracion (
        clave TEXT PRIMARY KEY,
        valor TEXT NOT NULL
      )
    ''');
  }

  Future<void> close() async {
    final db = await instance.database;
    db.close();
  }
}
