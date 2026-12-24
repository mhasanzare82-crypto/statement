import 'package:flutter_test/flutter_test.dart';
import 'package:statement/data/importing/lbank_statement_parser.dart';

void main() {
  const parser = LBankStatementParser();

  test('recognizes transaction and financial sheets and converts source times', () {
    final preview = parser.parse(
      fileName: 'lbank.xlsx', existingFingerprints: {},
      sheets: {
        'TransactionHistory-1': [
          ['Time','Symbol','Direction','Type','Margin Mode','Price','Filled Volume(Coins)','Fee','Realized P&L','Taker/Maker','OrderID'],
          ['2026-12-01 10:00:00','BTCUSDT','Long','Open Long','Cross','90000','0.01','-0.1','0','Taker','order-1'],
        ],
        'Sheet1': [
          ['Symbol','asset','Time','Funding Type','Amount','Total'],
          ['BTCUSDT','USDT','2026-12-01 07:00:00','Funding fee','-0.5','100'],
        ],
      },
    );
    expect(preview.transactionSheets, ['TransactionHistory-1']);
    expect(preview.financialSheets, ['Sheet1']);
    expect(preview.newCount, 2);
    expect(preview.canImport, isTrue);
    expect(preview.rows.first.normalized['timeUtc'], '2026-12-01T07:00:00.000Z');
  });

  test('deduplicates transactions by OrderID', () {
    final preview = parser.parse(
      fileName: 'lbank.xlsx', existingFingerprints: {'trade:order-1'},
      sheets: {'Transactions': [
        ['Time','Symbol','Direction','Type','Margin Mode','Price','Filled Volume(Coins)','Fee','Realized P&L','Taker/Maker','OrderID'],
        ['2026-12-01 10:00:00','BTCUSDT','Long','Open Long','Cross','90000','0.01','-0.1','0','Taker','order-1'],
      ]},
    );
    expect(preview.newCount, 0);
    expect(preview.duplicateCount, 1);
  });

  test('rejects unknown workbook structure', () {
    final preview = parser.parse(
      fileName: 'other.xlsx', existingFingerprints: {},
      sheets: {'Sheet1': [['Name','Value'], ['x','1']]},
    );
    expect(preview.canImport, isFalse);
    expect(preview.errorCount, greaterThan(0));
  });
}
