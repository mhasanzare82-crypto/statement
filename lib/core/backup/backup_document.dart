import 'dart:convert';

import '../storage/database_schema.dart';

class StatementBackupDocument {
  const StatementBackupDocument({
    required this.exportedAt,
    required this.stores,
    this.formatVersion = 1,
  });

  final int formatVersion;
  final DateTime exportedAt;
  final Map<String, List<Map<String, Object?>>> stores;

  Map<String, Object?> toJson() => {
    'application': 'statement',
    'formatVersion': formatVersion,
    'exportedAt': exportedAt.toUtc().toIso8601String(),
    'stores': stores,
  };

  String encode() => const JsonEncoder.withIndent('  ').convert(toJson());

  factory StatementBackupDocument.decode(String source) {
    final decoded = jsonDecode(source);
    if (decoded is! Map<String, dynamic> ||
        decoded['application'] != 'statement' ||
        decoded['formatVersion'] != 1 ||
        decoded['stores'] is! Map) {
      throw const FormatException('Unsupported or invalid Statement backup.');
    }

    final parsed = <String, List<Map<String, Object?>>>{};
    for (final entry in (decoded['stores'] as Map).entries) {
      final name = entry.key;
      if (name is! String || !StatementDatabaseSchema.stores.contains(name)) {
        throw FormatException('Backup contains an unknown data store: $name');
      }
      if (entry.value is! List) {
        throw FormatException('Backup store $name is not a list.');
      }
      parsed[name] = (entry.value as List).map((record) {
        if (record is! Map) {
          throw FormatException('Backup store $name contains an invalid record.');
        }
        return Map<String, Object?>.from(record);
      }).toList(growable: false);
    }

    return StatementBackupDocument(
      exportedAt: DateTime.parse(decoded['exportedAt'] as String).toUtc(),
      stores: parsed,
    );
  }
}
