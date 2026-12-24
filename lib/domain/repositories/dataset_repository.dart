import '../models/dataset.dart';

abstract interface class DatasetRepository {
  Future<List<Dataset>> getAll();
  Future<Dataset?> getById(String id);
  Future<void> save(Dataset dataset);
  Future<void> delete(String id);
}
