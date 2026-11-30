import 'dart:convert';
import 'package:faunamap/core/utils/privacy_helper.dart';
import 'package:faunamap/data/local/daos/avistamiento_dao.dart';
import 'package:faunamap/data/local/daos/especie_dao.dart';
import 'package:faunamap/data/local/database_helper.dart';
import 'package:faunamap/models/avistamiento_model.dart';
import 'package:faunamap/models/especie_model.dart';

class ResumenSync {
  final int pendientes;
  final int sincronizados;
  final int total;

  const ResumenSync({
    required this.pendientes,
    required this.sincronizados,
    required this.total,
  });
}

class _RegistroExportacion {
  final Map<String, String> campos;

  const _RegistroExportacion(this.campos);
}

class _LoteExportacion {
  final List<_RegistroExportacion> filas;

  const _LoteExportacion(this.filas);
}

class ExportService {
  final AvistamientoDao _avistamientoDao = AvistamientoDao();
  final EspecieDao _especieDao = EspecieDao();

  /// Genera un CSV compatible con columnas estándar de Darwin Core (SiB Colombia),
  /// respetando las reglas de privacidad GPS según el rol del usuario.
  Future<String> exportarCsvDarwinCore({
    required String rolUsuario,
    bool soloValidados = false,
  }) async {
    final lote = await _obtenerRegistrosPreparados(
      rolUsuario: rolUsuario,
      soloValidados: soloValidados,
    );

    final buffer = StringBuffer();
    buffer.writeln(
      'occurrenceID,eventDate,vernacularName,scientificName,taxonRank,'
      'kingdomGroup,conservationStatus,identificationVerificationStatus,'
      'basisOfRecord,locationPrivacyApplied,habitat,occurrenceRemarks,'
      'aiPreliminarySuggestion',
    );

    for (final item in lote.filas) {
      final fila = item.campos;
      buffer.writeln([
        _escaparCsv(fila['occurrenceID']),
        _escaparCsv(fila['eventDate']),
        _escaparCsv(fila['vernacularName']),
        _escaparCsv(fila['scientificName']),
        _escaparCsv(fila['taxonRank']),
        _escaparCsv(fila['kingdomGroup']),
        _escaparCsv(fila['conservationStatus']),
        _escaparCsv(fila['identificationVerificationStatus']),
        _escaparCsv(fila['basisOfRecord']),
        _escaparCsv(fila['locationPrivacyApplied']),
        _escaparCsv(fila['habitat']),
        _escaparCsv(fila['occurrenceRemarks']),
        _escaparCsv(fila['aiPreliminarySuggestion']),
      ].join(','));
    }

    return buffer.toString();
  }

  /// Genera un JSON estructurado listo para interoperabilidad o respaldo científico.
  Future<String> exportarJson({
    required String rolUsuario,
    bool soloValidados = false,
  }) async {
    final lote = await _obtenerRegistrosPreparados(
      rolUsuario: rolUsuario,
      soloValidados: soloValidados,
    );

    final payload = {
      'proyecto': 'FaunaMap - Ciencia Ciudadana Santander',
      'estandar': 'Darwin Core Simplificado',
      'exportado_en': DateTime.now().toIso8601String(),
      'rol_exportador': rolUsuario,
      'solo_validados': soloValidados,
      'total_registros': lote.filas.length,
      'registros': lote.filas.map((f) => f.campos).toList(),
    };

    return const JsonEncoder.withIndent('  ').convert(payload);
  }

  /// Consulta el estado actual de la cola Offline-First en SQLite.
  Future<ResumenSync> obtenerResumenSync() async {
    final db = await DatabaseHelper.instance.database;

    final resPendientes = await db.rawQuery(
      "SELECT COUNT(*) as total FROM avistamientos WHERE sync_status = 'pendiente'",
    );
    final resSincronizados = await db.rawQuery(
      "SELECT COUNT(*) as total FROM avistamientos WHERE sync_status = 'sincronizado'",
    );

    final pendientes = (resPendientes.first['total'] as int?) ?? 0;
    final sincronizados = (resSincronizados.first['total'] as int?) ?? 0;

    return ResumenSync(
      pendientes: pendientes,
      sincronizados: sincronizados,
      total: pendientes + sincronizados,
    );
  }

  /// Marca los avistamientos pendientes como sincronizados (simulación de envío al servidor).
  Future<int> sincronizarPendientes() async {
    final db = await DatabaseHelper.instance.database;
    return await db.update(
      'avistamientos',
      {'sync_status': 'sincronizado'},
      where: "sync_status = 'pendiente'",
    );
  }

  Future<_LoteExportacion> _obtenerRegistrosPreparados({
    required String rolUsuario,
    required bool soloValidados,
  }) async {
    final especies = await _especieDao.obtenerTodas();
    final Map<int, EspecieModel> especiesPorId = {
      for (final e in especies)
        if (e.id != null) e.id!: e,
    };

    List<AvistamientoModel> avistamientos =
        await _avistamientoDao.obtenerTodos();
    if (soloValidados) {
      avistamientos =
          avistamientos.where((a) => a.estadoValidacion == 'validado').toList();
    }

    final filas = avistamientos.map((av) {
      final especie =
          av.especieId != null ? especiesPorId[av.especieId!] : null;
      final ubicacionSegura = PrivacyHelper.formatearUbicacion(
        rolUsuario: rolUsuario,
        avistamiento: av,
        especie: especie,
      );

      return _RegistroExportacion({
        'occurrenceID': av.id,
        'eventDate': av.fechaHora,
        'vernacularName': especie?.nombreComun ?? 'Por identificar',
        'scientificName': especie?.nombreCientifico ?? '',
        'taxonRank': especie?.rangoTaxonomico ?? 'sin_determinar',
        'kingdomGroup': especie?.grupoBiologico ?? 'Sin clasificar',
        'conservationStatus': especie?.estadoConservacion ?? 'desconocido',
        'identificationVerificationStatus': av.estadoValidacion,
        'basisOfRecord': av.tipoRegistro,
        'locationPrivacyApplied': ubicacionSegura,
        'habitat': av.habitat ?? '',
        'occurrenceRemarks': av.notas ?? '',
        'aiPreliminarySuggestion': av.iaSugerencia != null
            ? '${av.iaSugerencia} (${((av.iaConfianza ?? 0) * 100).round()}%)'
            : '',
      });
    }).toList();

    return _LoteExportacion(filas);
  }

  String _escaparCsv(String? valor) {
    final limpio = (valor ?? '').replaceAll('\r', ' ').replaceAll('\n', ' ');
    if (limpio.contains(',') || limpio.contains('"')) {
      return '"${limpio.replaceAll('"', '""')}"';
    }
    return limpio;
  }
}
