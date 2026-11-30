import 'package:sqflite/sqflite.dart';
import 'package:faunamap/data/local/database_helper.dart';
import 'package:faunamap/models/especie_model.dart';

class EspecieDao {
  Future<int> insertarEspecie(EspecieModel especie) async {
    final db = await DatabaseHelper.instance.database;
    return await db.insert(
      'especies',
      especie.toMap(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<List<EspecieModel>> obtenerTodas() async {
    final db = await DatabaseHelper.instance.database;
    final maps = await db.query('especies', orderBy: 'nombre_comun ASC');
    return maps.map((map) => EspecieModel.fromMap(map)).toList();
  }

  Future<List<EspecieModel>> buscarPorTexto(String consulta) async {
    final db = await DatabaseHelper.instance.database;
    final termino = '%${consulta.trim()}%';
    final maps = await db.query(
      'especies',
      where: '''
        nombre_comun LIKE ? OR 
        nombre_cientifico LIKE ? OR 
        nombres_coloquiales LIKE ? OR 
        grupo_biologico LIKE ?
      ''',
      whereArgs: [termino, termino, termino, termino],
      orderBy: 'nombre_comun ASC',
    );
    return maps.map((map) => EspecieModel.fromMap(map)).toList();
  }

  Future<EspecieModel?> obtenerPorId(int id) async {
    final db = await DatabaseHelper.instance.database;
    final maps = await db.query(
      'especies',
      where: 'id = ?',
      whereArgs: [id],
      limit: 1,
    );
    if (maps.isEmpty) return null;
    return EspecieModel.fromMap(maps.first);
  }
}
