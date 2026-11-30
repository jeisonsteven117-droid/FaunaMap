import 'package:sqflite/sqflite.dart';
import 'package:faunamap/data/local/database_helper.dart';

class ConfigDao {
  String _claveApiUsuario(String usuarioId) => 'gemini_api_key_$usuarioId';

  Future<String?> obtenerGeminiApiKey({String usuarioId = 'usr_01'}) async {
    final db = await DatabaseHelper.instance.database;
    final res = await db.query(
      'configuracion',
      columns: ['valor'],
      where: 'clave = ?',
      whereArgs: [_claveApiUsuario(usuarioId)],
      limit: 1,
    );
    if (res.isEmpty) return null;
    final valor = (res.first['valor'] as String?)?.trim();
    return (valor == null || valor.isEmpty) ? null : valor;
  }

  Future<void> guardarGeminiApiKey(
    String apiKey, {
    String usuarioId = 'usr_01',
  }) async {
    final db = await DatabaseHelper.instance.database;
    await db.insert(
      'configuracion',
      {
        'clave': _claveApiUsuario(usuarioId),
        'valor': apiKey.trim(),
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<void> eliminarGeminiApiKey({String usuarioId = 'usr_01'}) async {
    final db = await DatabaseHelper.instance.database;
    await db.delete(
      'configuracion',
      where: 'clave = ?',
      whereArgs: [_claveApiUsuario(usuarioId)],
    );
  }
}
