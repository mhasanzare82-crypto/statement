enum LBankSheetKind { transactions, financial, unknown }
enum ImportIssueSeverity { warning, error }

class LBankImportIssue {
  const LBankImportIssue({
    required this.sheet,
    required this.rowNumber,
    required this.message,
    this.severity = ImportIssueSeverity.warning,
  });
  final String sheet;
  final int rowNumber;
  final String message;
  final ImportIssueSeverity severity;
}

class LBankImportRow {
  const LBankImportRow({
    required this.sheet,
    required this.rowNumber,
    required this.kind,
    required this.raw,
    required this.normalized,
    required this.fingerprint,
  });
  final String sheet;
  final int rowNumber;
  final LBankSheetKind kind;
  final Map<String, String> raw;
  final Map<String, Object?> normalized;
  final String fingerprint;
}

class LBankImportPreview {
  const LBankImportPreview({
    required this.fileName,
    required this.rows,
    required this.issues,
    required this.transactionSheets,
    required this.financialSheets,
    required this.duplicateCount,
    required this.newCount,
  });
  final String fileName;
  final List<LBankImportRow> rows;
  final List<LBankImportIssue> issues;
  final List<String> transactionSheets;
  final List<String> financialSheets;
  final int duplicateCount;
  final int newCount;
  int get errorCount => issues.where((e) => e.severity == ImportIssueSeverity.error).length;
  int get warningCount => issues.where((e) => e.severity == ImportIssueSeverity.warning).length;
  bool get canImport => rows.isNotEmpty && errorCount == 0;
}
