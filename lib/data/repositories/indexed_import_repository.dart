import '../../core/storage/database_schema.dart';
import '../../domain/models/import_record.dart';
import '../../domain/repositories/import_repository.dart';
import '../../domain/storage/local_database.dart';

class IndexedImportRepository implements ImportRepository {
  const IndexedImportRepository(this._database);
  final LocalDatabase _database;

  @override
  Future<List<ImportRecord>> getAll() async =>
      (await _database.getAll(store: StatementDatabaseSchema.imports))
          .map(_fromMap).toList(growable: false);

  @override
  Future<void> save(ImportRecord record) => _database.put(
    store: StatementDatabaseSchema.imports,
    key: record.id,
    value: {
      'id': record.id,
      'fileName': record.fileName,
      'importedAt': record.importedAt.toUtc().toIso8601String(),
      'status': record.status.name,
      'datasetId': record.datasetId,
      'rowCount': record.rowCount,
      'errorMessage': record.errorMessage,
    },
  );

  @override
  Future<void> delete(String id) =>
      _database.delete(store: StatementDatabaseSchema.imports, key: id);

  ImportRecord _fromMap(Map<String, Object?> row) => ImportRecord(
    id: row['id']! as String,
    fileName: row['fileName']! as String,
    importedAt: DateTime.parse(row['importedAt']! as String).toUtc(),
    status: ImportStatus.values.byName(row['status']! as String),
    datasetId: row['datasetId'] as String?,
    rowCount: row['rowCount'] as int? ?? 0,
    errorMessage: row['errorMessage'] as String?,
  );
}
