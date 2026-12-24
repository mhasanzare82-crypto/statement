import '../../domain/storage/local_database.dart';
import '../storage/database_schema.dart';
import 'backup_document.dart';

class StatementBackupService {
  const StatementBackupService(this._database);
  final LocalDatabase _database;

  Future<StatementBackupDocument> createBackup() async {
    final data = <String, List<Map<String, Object?>>>{};
    for (final store in StatementDatabaseSchema.stores) {
      data[store] = await _database.getAll(store: store);
    }
    return StatementBackupDocument(exportedAt: DateTime.now().toUtc(), stores: data);
  }

  Future<void> restoreBackup(StatementBackupDocument backup) async {
    if (backup.formatVersion != 1) {
      throw const FormatException('Unsupported Statement backup version.');
    }
    final database = _database;
    if (database is! BulkReplaceLocalDatabase) {
      throw UnsupportedError('This database adapter does not support atomic restore.');
    }
    final completeData = <String, List<Map<String, Object?>>>{};
    for (final store in StatementDatabaseSchema.stores) {
      completeData[store] = backup.stores[store] ?? const [];
    }
    await database.replaceAll(completeData);
  }
}
