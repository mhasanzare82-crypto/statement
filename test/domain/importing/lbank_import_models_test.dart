import 'package:flutter_test/flutter_test.dart';
import 'package:statement/domain/importing/lbank_import_models.dart';

void main() {
  test('preview only permits import when there are rows and no errors', () {
    const valid = LBankImportPreview(
      fileName: 'lbank.xlsx', rows: [
        LBankImportRow(
          sheet: 'Transactions', rowNumber: 2,
          kind: LBankSheetKind.transactions, raw: {}, normalized: {},
          fingerprint: 'trade:1',
        ),
      ],
      issues: [], transactionSheets: ['Transactions'],
      financialSheets: [], duplicateCount: 0, newCount: 1,
    );
    expect(valid.canImport, isTrue);
  });
}
