import 'package:flutter_test/flutter_test.dart';
import 'package:idb_shim/idb.dart';
import 'package:idb_shim/idb_io.dart';
import 'package:statement/core/storage/database_schema.dart';
import 'package:statement/data/datasources/indexed_db_local_database.dart';

void main() {
  late IndexedDbLocalDatabase database;

  setUp(() async {
    database = IndexedDbLocalDatabase(factory: newIdbFactoryMemory());
    await database.initialize();
  });

  tearDown(() async => database.close());

  test('stores and reads a record by key', () async {
    await database.put(
      store: StatementDatabaseSchema.datasets,
      key: 'dataset-1',
      value: {'id': 'dataset-1', 'name': 'LBank sample'},
    );
    final record = await database.get(
      store: StatementDatabaseSchema.datasets,
      key: 'dataset-1',
    );
    expect(record?['name'], 'LBank sample');
  });

  test('deletes a record', () async {
    await database.put(
      store: StatementDatabaseSchema.settings,
      key: 'theme',
      value: {'value': 'dark'},
    );
    await database.delete(store: StatementDatabaseSchema.settings, key: 'theme');
    expect(await database.get(store: StatementDatabaseSchema.settings, key: 'theme'), isNull);
  });

  test('rejects unknown stores', () {
    expect(() => database.getAll(store: 'unknown'), throwsArgumentError);
  });

  test('restores multiple stores atomically', () async {
    await database.put(
      store: StatementDatabaseSchema.datasets,
      key: 'old',
      value: {'id': 'old', 'name': 'Old'},
    );
    await database.replaceAll({
      StatementDatabaseSchema.datasets: [{'id': 'new', 'name': 'Restored'}],
      StatementDatabaseSchema.settings: [{'id': 'language', 'value': 'fa'}],
    });
    expect(await database.get(store: StatementDatabaseSchema.datasets, key: 'old'), isNull);
    expect((await database.get(store: StatementDatabaseSchema.datasets, key: 'new'))?['name'], 'Restored');
    expect((await database.get(store: StatementDatabaseSchema.settings, key: 'language'))?['value'], 'fa');
  });
}
