import 'local_database.dart';

abstract interface class ImportBatchDatabase implements LocalDatabase {
  Future<void> putBatch(Map<String, Map<String, Map<String, Object?>>> stores);
}
