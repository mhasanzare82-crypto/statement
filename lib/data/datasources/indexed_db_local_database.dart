import 'package:idb_shim/idb.dart';

import '../../../core/storage/database_schema.dart';
import '../../../domain/storage/import_batch_database.dart';
import '../../../domain/storage/local_database.dart';

class IndexedDbLocalDatabase implements ImportBatchDatabase, BulkReplaceLocalDatabase {
  IndexedDbLocalDatabase({required IdbFactory factory}) : _factory = factory;

  final IdbFactory _factory;
  Database? _database;

  @override
  Future<void> initialize() async {
    if (_database != null) return;
    _database = await _factory.open(
      StatementDatabaseSchema.databaseName,
      version: StatementDatabaseSchema.version,
      onUpgradeNeeded: (event) {
        final database = event.database;
        for (final name in StatementDatabaseSchema.stores) {
          if (!database.objectStoreNames.contains(name)) {
            database.createObjectStore(name);
          }
        }
      },
    );
  }

  Database get _db {
    final database = _database;
    if (database == null) throw StateError('Database has not been initialized.');
    return database;
  }

  void _validateStore(String store) {
    if (!StatementDatabaseSchema.stores.contains(store)) {
      throw ArgumentError.value(store, 'store', 'Unknown Statement data store.');
    }
  }

  @override
  Future<void> put({
    required String store,
    required String key,
    required Map<String, Object?> value,
  }) async {
    _validateStore(store);
    final record = Map<String, Object?>.from(value);
    final existingId = record['id'];
    if (existingId != null && existingId != key) {
      throw ArgumentError.value(existingId, 'value.id', 'Record id must match its storage key.');
    }
    record['id'] = key;
    final txn = _db.transaction(store, idbModeReadWrite);
    await txn.objectStore(store).put(record, key);
    await txn.completed;
  }

  @override
  Future<void> putBatch(Map<String, Map<String, Map<String, Object?>>> stores) async {
    if (stores.isEmpty) return;
    for (final entry in stores.entries) {
      _validateStore(entry.key);
      for (final record in entry.value.entries) {
        final id = record.value['id'];
        if (id != null && id != record.key) {
          throw ArgumentError('Record id does not match key in ${entry.key}.');
        }
      }
    }
    final names = stores.keys.toList(growable: false);
    final txn = _db.transactionList(names, idbModeReadWrite);
    for (final entry in stores.entries) {
      final objectStore = txn.objectStore(entry.key);
      for (final record in entry.value.entries) {
        final value = Map<String, Object?>.from(record.value)..['id'] = record.key;
        await objectStore.put(value, record.key);
      }
    }
    await txn.completed;
  }

  @override
  Future<Map<String, Object?>?> get({
    required String store,
    required String key,
  }) async {
    _validateStore(store);
    final txn = _db.transaction(store, idbModeReadOnly);
    final value = await txn.objectStore(store).getObject(key);
    await txn.completed;
    return value == null ? null : Map<String, Object?>.from(value as Map);
  }

  @override
  Future<List<Map<String, Object?>>> getAll({required String store}) async {
    _validateStore(store);
    final txn = _db.transaction(store, idbModeReadOnly);
    final values = await txn.objectStore(store).getAll();
    await txn.completed;
    return values.map((value) => Map<String, Object?>.from(value as Map)).toList(growable: false);
  }

  @override
  Future<void> delete({required String store, required String key}) async {
    _validateStore(store);
    final txn = _db.transaction(store, idbModeReadWrite);
    await txn.objectStore(store).delete(key);
    await txn.completed;
  }

  @override
  Future<void> clear({required String store}) async {
    _validateStore(store);
    final txn = _db.transaction(store, idbModeReadWrite);
    await txn.objectStore(store).clear();
    await txn.completed;
  }

  @override
  Future<void> replaceAll(Map<String, List<Map<String, Object?>>> data) async {
    for (final store in data.keys) {
      _validateStore(store);
    }
    final stores = data.keys.toList(growable: false);
    if (stores.isEmpty) return;
    final txn = _db.transactionList(stores, idbModeReadWrite);
    for (final name in stores) {
      final objectStore = txn.objectStore(name);
      await objectStore.clear();
      for (final record in data[name]!) {
        final key = record['id'];
        if (key is! String || key.isEmpty) {
          txn.abort();
          throw FormatException('Backup record in $name has no valid string id.');
        }
        await objectStore.put(Map<String, Object?>.from(record), key);
      }
    }
    await txn.completed;
  }

  @override
  Future<void> close() async {
    _database?.close();
    _database = null;
  }
}
