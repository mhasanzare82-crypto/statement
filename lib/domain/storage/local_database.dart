/// Contract for the browser-local database.
/// Domain and feature modules depend on this abstraction, never on browser APIs.
abstract interface class LocalDatabase {
  Future<void> initialize();
  Future<void> put({
    required String store,
    required String key,
    required Map<String, Object?> value,
  });
  Future<Map<String, Object?>?> get({
    required String store,
    required String key,
  });
  Future<List<Map<String, Object?>>> getAll({required String store});
  Future<void> delete({required String store, required String key});
  Future<void> clear({required String store});
  Future<void> close();
}

/// Adapters implementing this contract can restore backups in one transaction.
abstract interface class BulkReplaceLocalDatabase implements LocalDatabase {
  Future<void> replaceAll(Map<String, List<Map<String, Object?>>> data);
}
