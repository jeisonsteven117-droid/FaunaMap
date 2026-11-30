import 'package:sqflite/sqflite.dart';
import 'package:faunamap/data/local/database_helper.dart';
import 'package:faunamap/models/alerta_model.dart';

class AlertaDao {
  Future<void> guardarAlerta(AlertaModel alerta) async {
    final db = await DatabaseHelper.instance.database;
    await db.insert(
      'alertas_ambientales',
      alerta.toMap(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<List<AlertaModel>> obtenerTodas() async {
    final db = await DatabaseHelper.instance.database;
    final maps = await db.query(
      'alertas_ambientales',
      orderBy: 'riesgo_inmediato DESC, id DESC',
    );
    return maps.map((map) => AlertaModel.fromMap(map)).toList();
  }

  Future<void> actualizarEstado(String id, String nuevoEstado) async {
    final db = await DatabaseHelper.instance.database;
    await db.update(
      'alertas_ambientales',
      {'estado': nuevoEstado},
      where: 'id = ?',
      whereArgs: [id],
    );
  }
}
