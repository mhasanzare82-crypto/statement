enum ImportStatus { pending, validated, completed, failed }

class ImportRecord {
  const ImportRecord({required this.id, required this.fileName, required this.importedAt,
    required this.status, this.datasetId, this.rowCount = 0, this.errorMessage});
  final String id;
  final String fileName;
  final DateTime importedAt;
  final ImportStatus status;
  final String? datasetId;
  final int rowCount;
  final String? errorMessage;
}
