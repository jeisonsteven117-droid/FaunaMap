import 'package:faunamap/data/local/database_helper.dart';
import 'package:faunamap/models/comentario_model.dart';

class ComentarioDao {
  Future<void> insertar(ComentarioModel comentario) async {
    final db = await DatabaseHelper.instance.database;
    await db.insert('comentarios', comentario.toMap());
  }

  Future<List<ComentarioModel>> obtenerPorAvistamiento(
    String avistamientoId,
  ) async {
    final db = await DatabaseHelper.instance.database;
    final maps = await db.query(
      'comentarios',
      where: 'avistamiento_id = ?',
      whereArgs: [avistamientoId],
      orderBy: 'fecha_hora ASC',
    );
    return maps.map((m) => ComentarioModel.fromMap(m)).toList();
  }

  Future<int> contarPorAvistamiento(String avistamientoId) async {
    final db = await DatabaseHelper.instance.database;
    final res = await db.rawQuery(
      'SELECT COUNT(*) as total FROM comentarios WHERE avistamiento_id = ?',
      [avistamientoId],
    );
    return (res.first['total'] as int?) ?? 0;
  }

  Future<void> eliminar(String id) async {
    final db = await DatabaseHelper.instance.database;
    await db.delete('comentarios', where: 'id = ?', whereArgs: [id]);
  }
}
