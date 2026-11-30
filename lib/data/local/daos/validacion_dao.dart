import 'package:sqflite/sqflite.dart';
import 'package:faunamap/data/local/database_helper.dart';
import 'package:faunamap/models/validacion_model.dart';

class ValidacionDao {
  Future<void> registrarValidacion(ValidacionModel validacion) async {
    final db = await DatabaseHelper.instance.database;

    await db.transaction((txn) async {
      await txn.insert(
        'validaciones',
        validacion.toMap(),
        conflictAlgorithm: ConflictAlgorithm.replace,
      );

      final nuevoEstado =
          validacion.decision == 'rechazado' ? 'rechazado' : 'validado';

      final Map<String, dynamic> cambios = {
        'estado_validacion': nuevoEstado,
        'sync_status': 'pendiente',
      };

      if (validacion.especiePropuestaId != null) {
        cambios['especie_id'] = validacion.especiePropuestaId;
      }

      await txn.update(
        'avistamientos',
        cambios,
        where: 'id = ?',
        whereArgs: [validacion.avistamientoId],
      );
    });
  }

  Future<List<ValidacionModel>> obtenerHistorialPorAvistamiento(
    String avistamientoId,
  ) async {
    final db = await DatabaseHelper.instance.database;
    final maps = await db.query(
      'validaciones',
      where: 'avistamiento_id = ?',
      whereArgs: [avistamientoId],
      orderBy: 'fecha_revision DESC',
    );
    return maps.map((map) => ValidacionModel.fromMap(map)).toList();
  }
}
