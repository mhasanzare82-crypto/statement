import 'dart:typed_data';

import '../../core/storage/database_schema.dart';
import '../../data/importing/lbank_statement_parser.dart';
import '../../data/importing/lbank_xlsx_decoder.dart';
import '../storage/import_batch_database.dart';
import '../storage/local_database.dart';
import '../storage/import_batch_database.dart';
import 'lbank_import_models.dart';

class LBankImportService {
  LBankImportService(this._database, {
    LBankXlsxDecoder decoder = const LBankXlsxDecoder(),
    LBankStatementParser parser = const LBankStatementParser(),
  }) : _decoder = decoder, _parser = parser;

  final LocalDatabase _database;
  final LBankXlsxDecoder _decoder;
  final LBankStatementParser _parser;

  Future<LBankImportPreview> preview({
    required String fileName,
    required Uint8List bytes,
  }) async {
    final sheets = _decoder.decode(bytes);
    final existing = <String>{};
    final trades = await _database.getAll(store: StatementDatabaseSchema.rawTransactions);
    final financial = await _database.getAll(store: StatementDatabaseSchema.rawFinancialRecords);
    for (final record in trades) {
      final normalized = record['normalized'];
      final orderId = normalized is Map ? normalized['orderId']?.toString() : null;
      if (orderId != null && orderId.isNotEmpty) existing.add('trade:$orderId');
    }
    for (final record in financial) {
      final fingerprint = record['fingerprint'];
      if (fingerprint is String) existing.add(fingerprint);
    }
    return _parser.parse(
      fileName: fileName, sheets: sheets, existingFingerprints: existing,
    );
  }

  Future<int> commit(LBankImportPreview preview) async {
    if (!preview.canImport) {
      throw StateError('فایل دارای خطاهای ساختاری است و قابل ثبت نیست.');
    }
    final importId = DateTime.now().microsecondsSinceEpoch.toString();
    final timestamp = DateTime.now().toUtc().toIso8601String();
    final datasetId = 'lbank-$importId';
    final tradeRecords = <String, Map<String, Object?>>{};
    final financialRecords = <String, Map<String, Object?>>{};

    for (final row in preview.rows) {
      final id = row.kind == LBankSheetKind.transactions
          ? 'lbank:${row.normalized['orderId']}'
          : 'lbank:${row.fingerprint}';
      final record = <String, Object?>{
        'id': id, 'importId': importId, 'datasetId': datasetId,
        'source': 'LBank', 'sheet': row.sheet, 'rowNumber': row.rowNumber,
        'raw': row.raw, 'normalized': row.normalized,
        'fingerprint': row.fingerprint, 'importedAt': timestamp,
      };
      if (row.kind == LBankSheetKind.transactions) {
        tradeRecords[id] = record;
      } else {
        financialRecords[id] = record;
      }
    }

    final stores = <String, Map<String, Map<String, Object?>>>{
      StatementDatabaseSchema.datasets: {
        datasetId: {
          'id': datasetId,
          'name': preview.fileName,
          'createdAt': timestamp,
          'description': 'LBank statement import',
          'source': 'LBank',
          'importId': importId,
        },
      },
      if (tradeRecords.isNotEmpty) StatementDatabaseSchema.rawTransactions: tradeRecords,
      if (financialRecords.isNotEmpty) StatementDatabaseSchema.rawFinancialRecords: financialRecords,
      StatementDatabaseSchema.imports: {
        importId: {
          'id': importId, 'fileName': preview.fileName, 'importedAt': timestamp,
          'status': 'completed', 'datasetId': datasetId,
          'rowCount': preview.rows.length, 'errorMessage': null, 'source': 'LBank',
          'duplicateCount': preview.duplicateCount,
        },
      },
    };
    final database = _database;
    if (database is! ImportBatchDatabase) {
      throw UnsupportedError('ذخیره گروهی اتمیک در این پایگاه داده پشتیبانی نمی‌شود.');
    }
    await database.putBatch(stores);
    return preview.rows.length;
  }
}
