import '../models/import_record.dart';

abstract interface class ImportRepository {
  Future<List<ImportRecord>> getAll();
  Future<void> save(ImportRecord record);
  Future<void> delete(String id);
}
