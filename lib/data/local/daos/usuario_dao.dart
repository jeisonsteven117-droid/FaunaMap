import 'package:faunamap/data/local/database_helper.dart';
import 'package:faunamap/models/usuario_model.dart';

class UsuarioDao {
  Future<UsuarioModel?> obtenerPorId(String id) async {
    final db = await DatabaseHelper.instance.database;
    final maps = await db.query(
      'usuarios',
      where: 'id = ?',
      whereArgs: [id],
      limit: 1,
    );
    if (maps.isEmpty) return null;
    return UsuarioModel.fromMap(maps.first);
  }

  Future<void> actualizarProgreso({
    required String id,
    required int puntos,
    required String titulo,
  }) async {
    final db = await DatabaseHelper.instance.database;
    await db.update(
      'usuarios',
      {
        'puntos': puntos,
        'titulo': titulo,
      },
      where: 'id = ?',
      whereArgs: [id],
    );
  }
}
