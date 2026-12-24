import 'package:flutter_test/flutter_test.dart';
import 'package:statement/core/backup/backup_document.dart';

void main() {
  test('encodes and decodes a backup document', () {
    final backup = StatementBackupDocument(
      exportedAt: DateTime.utc(2026, 12, 24),
      stores: {'datasets': [{'id': 'd1', 'name': 'LBank'}]},
    );
    final decoded = StatementBackupDocument.decode(backup.encode());
    expect(decoded.formatVersion, 1);
    expect(decoded.stores['datasets']?.single['name'], 'LBank');
  });

  test('rejects an unsupported application backup', () {
    expect(
      () => StatementBackupDocument.decode(
        '{"application":"other","formatVersion":1,"stores":{}}',
      ),
      throwsFormatException,
    );
  });

  test('rejects unknown stores', () {
    expect(
      () => StatementBackupDocument.decode(
        '{"application":"statement","formatVersion":1,"exportedAt":"2026-12-24T00:00:00Z","stores":{"unknown":[]}}',
      ),
      throwsFormatException,
    );
  });
}
