import 'package:sqflite/sqflite.dart';
import 'package:faunamap/data/local/database_helper.dart';
import 'package:faunamap/models/avistamiento_model.dart';
import 'package:faunamap/models/evidencia_model.dart';

class AvistamientoDao {
  Future<void> guardarAvistamientoConEvidencias(
    AvistamientoModel avistamiento,
    List<EvidenciaModel> evidencias,
  ) async {
    final db = await DatabaseHelper.instance.database;
    await db.transaction((txn) async {
      await txn.insert(
        'avistamientos',
        avistamiento.toMap(),
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
      for (final evidencia in evidencias) {
        await txn.insert(
          'evidencias',
          evidencia.toMap(),
          conflictAlgorithm: ConflictAlgorithm.replace,
        );
      }
    });
  }

  Future<List<AvistamientoModel>> obtenerTodos() async {
    final db = await DatabaseHelper.instance.database;
    final maps = await db.query(
      'avistamientos',
      orderBy: 'fecha_hora DESC',
    );
    return maps.map((map) => AvistamientoModel.fromMap(map)).toList();
  }

  Future<List<AvistamientoModel>> obtenerPorUsuario(String usuarioId) async {
    final db = await DatabaseHelper.instance.database;
    final maps = await db.query(
      'avistamientos',
      where: 'usuario_id = ?',
      whereArgs: [usuarioId],
      orderBy: 'fecha_hora DESC',
    );
    return maps.map((map) => AvistamientoModel.fromMap(map)).toList();
  }

  Future<List<EvidenciaModel>> obtenerEvidencias(String avistamientoId) async {
    final db = await DatabaseHelper.instance.database;
    final maps = await db.query(
      'evidencias',
      where: 'avistamiento_id = ?',
      whereArgs: [avistamientoId],
    );
    return maps.map((map) => EvidenciaModel.fromMap(map)).toList();
  }

  Future<List<AvistamientoModel>> obtenerPendientesSync() async {
    final db = await DatabaseHelper.instance.database;
    final maps = await db.query(
      'avistamientos',
      where: 'sync_status = ?',
      whereArgs: ['pendiente'],
    );
    return maps.map((map) => AvistamientoModel.fromMap(map)).toList();
  }

  Future<int> eliminarAvistamiento(String id) async {
    final db = await DatabaseHelper.instance.database;
    return await db.delete(
      'avistamientos',
      where: 'id = ?',
      whereArgs: [id],
    );
  }
}
