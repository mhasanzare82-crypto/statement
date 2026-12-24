import '../../core/storage/database_schema.dart';
import '../../domain/models/dataset.dart';
import '../../domain/repositories/dataset_repository.dart';
import '../../domain/storage/local_database.dart';

class IndexedDatasetRepository implements DatasetRepository {
  const IndexedDatasetRepository(this._database);
  final LocalDatabase _database;

  @override
  Future<List<Dataset>> getAll() async =>
      (await _database.getAll(store: StatementDatabaseSchema.datasets))
          .map(_fromMap).toList(growable: false);

  @override
  Future<Dataset?> getById(String id) async {
    final row = await _database.get(store: StatementDatabaseSchema.datasets, key: id);
    return row == null ? null : _fromMap(row);
  }

  @override
  Future<void> save(Dataset dataset) => _database.put(
    store: StatementDatabaseSchema.datasets,
    key: dataset.id,
    value: {
      'id': dataset.id,
      'name': dataset.name,
      'createdAt': dataset.createdAt.toUtc().toIso8601String(),
      'description': dataset.description,
    },
  );

  @override
  Future<void> delete(String id) =>
      _database.delete(store: StatementDatabaseSchema.datasets, key: id);

  Dataset _fromMap(Map<String, Object?> row) => Dataset(
    id: row['id']! as String,
    name: row['name']! as String,
    createdAt: DateTime.parse(row['createdAt']! as String).toUtc(),
    description: row['description'] as String?,
  );
}
