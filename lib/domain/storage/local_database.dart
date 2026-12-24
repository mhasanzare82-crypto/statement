/// Browser-local database contract. The production adapter will use IndexedDB.
/// Domain and feature modules must not depend directly on browser APIs.
abstract interface class LocalDatabase {
  Future<void> initialize();
  Future<void> put({required String store, required String key,
    required Map<String, Object?> value});
  Future<Map<String, Object?>?> get({required String store, required String key});
  Future<List<Map<String, Object?>>> getAll({required String store});
  Future<void> delete({required String store, required String key});
  Future<void> clear({required String store});
  Future<void> close();
}
