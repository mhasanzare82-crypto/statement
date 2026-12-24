import 'dart:convert';

import '../../domain/importing/lbank_import_models.dart';

class LBankStatementParser {
  const LBankStatementParser();

  static const transactionHeaders = <String>[
    'Time', 'Symbol', 'Direction', 'Type', 'Margin Mode', 'Price',
    'Filled Volume(Coins)', 'Fee', 'Realized P&L', 'Taker/Maker', 'OrderID',
  ];
  static const financialHeaders = <String>[
    'Symbol', 'asset', 'Time', 'Funding Type', 'Amount', 'Total',
  ];

  LBankImportPreview parse({
    required String fileName,
    required Map<String, List<List<String>>> sheets,
    required Set<String> existingFingerprints,
  }) {
    final rows = <LBankImportRow>[];
    final issues = <LBankImportIssue>[];
    final transactionSheets = <String>[];
    final financialSheets = <String>[];
    final seen = <String>{};
    var duplicateCount = 0;

    for (final entry in sheets.entries) {
      final sheetName = entry.key;
      final sheetRows = entry.value;
      if (sheetRows.isEmpty) {
        issues.add(LBankImportIssue(sheet: sheetName, rowNumber: 0, message: 'شیت خالی است.'));
        continue;
      }
      final headerIndex = _findHeader(sheetRows);
      if (headerIndex < 0) {
        issues.add(LBankImportIssue(
          sheet: sheetName, rowNumber: 1,
          message: 'سرستون‌های شناخته‌شده LBank پیدا نشد؛ شیت نادیده گرفته شد.',
        ));
        continue;
      }
      final originalHeaders = sheetRows[headerIndex];
      final headers = originalHeaders.map(_normalHeader).toList(growable: false);
      final kind = _classify(headers);
      if (kind == LBankSheetKind.unknown) {
        issues.add(LBankImportIssue(
          sheet: sheetName, rowNumber: headerIndex + 1,
          message: 'ساختار شیت با قالب معاملات یا سوابق مالی LBank تطبیق ندارد.',
          severity: ImportIssueSeverity.error,
        ));
        continue;
      }
      final required = kind == LBankSheetKind.transactions ? transactionHeaders : financialHeaders;
      final missing = required.where((h) => !headers.contains(_normalHeader(h))).toList();
      if (missing.isNotEmpty) {
        issues.add(LBankImportIssue(
          sheet: sheetName, rowNumber: headerIndex + 1,
          message: 'ستون‌های ضروری وجود ندارند: ${missing.join(', ')}',
          severity: ImportIssueSeverity.error,
        ));
        continue;
      }
      (kind == LBankSheetKind.transactions ? transactionSheets : financialSheets).add(sheetName);

      for (var index = headerIndex + 1; index < sheetRows.length; index++) {
        final cells = sheetRows[index];
        if (cells.every((v) => v.trim().isEmpty)) continue;
        final raw = <String, String>{};
        for (var column = 0; column < headers.length; column++) {
          final header = headers[column];
          if (header.isNotEmpty) {
            final originalHeader = column < originalHeaders.length
                ? originalHeaders[column].replaceAll('\uFEFF', '').trim()
                : header;
            raw[originalHeader] = column < cells.length ? cells[column].trim() : '';
          }
        }
        final rowNumber = index + 1;
        final normalized = kind == LBankSheetKind.transactions
            ? _normalizeTransaction(raw, sheetName, rowNumber, issues)
            : _normalizeFinancial(raw, sheetName, rowNumber, issues);
        if (normalized == null) continue;
        final fingerprint = _fingerprint(kind, raw);
        if (!seen.add(fingerprint) || existingFingerprints.contains(fingerprint)) {
          duplicateCount++;
          continue;
        }
        rows.add(LBankImportRow(
          sheet: sheetName, rowNumber: rowNumber, kind: kind,
          raw: raw, normalized: normalized, fingerprint: fingerprint,
        ));
      }
    }
    if (transactionSheets.isEmpty && financialSheets.isEmpty) {
      issues.add(const LBankImportIssue(
        sheet: '', rowNumber: 0,
        message: 'هیچ شیت معاملاتی یا مالی معتبر LBank در فایل پیدا نشد.',
        severity: ImportIssueSeverity.error,
      ));
    }
    return LBankImportPreview(
      fileName: fileName, rows: rows, issues: issues,
      transactionSheets: transactionSheets, financialSheets: financialSheets,
      duplicateCount: duplicateCount, newCount: rows.length,
    );
  }

  int _findHeader(List<List<String>> rows) {
    for (var i = 0; i < rows.length && i < 12; i++) {
      final values = rows[i].map(_normalHeader).toSet();
      if (values.contains('orderid') && values.contains('filled volume(coins)')) return i;
      if (values.contains('funding type') && values.contains('asset') && values.contains('total')) return i;
    }
    return -1;
  }

  LBankSheetKind _classify(List<String> headers) {
    final set = headers.toSet();
    if (set.contains('orderid') && set.contains('filled volume(coins)')) return LBankSheetKind.transactions;
    if (set.contains('funding type') && set.contains('asset') && set.contains('total')) return LBankSheetKind.financial;
    return LBankSheetKind.unknown;
  }

  Map<String, Object?>? _normalizeTransaction(
    Map<String, String> raw, String sheet, int row, List<LBankImportIssue> issues,
  ) {
    final time = _rawValue(raw, 'Time');
    final symbol = _rawValue(raw, 'Symbol');
    final orderId = _rawValue(raw, 'OrderID');
    final type = _rawValue(raw, 'Type');
    if (time.isEmpty || symbol.isEmpty || orderId.isEmpty || type.isEmpty) {
      issues.add(LBankImportIssue(sheet: sheet, rowNumber: row,
        message: 'زمان، نماد، نوع عملیات یا OrderID خالی است؛ ردیف وارد نشد.'));
      return null;
    }
    final parsedTime = _parseTime(time, const Duration(hours: 3));
    if (parsedTime == null) {
      issues.add(LBankImportIssue(sheet: sheet, rowNumber: row, message: 'قالب زمان قابل تشخیص نیست: $time'));
      return null;
    }
    return {
      'timeOriginal': time, 'sourceUtcOffsetMinutes': 180,
      'timeUtc': parsedTime.toIso8601String(), 'symbol': symbol,
      'direction': _rawValue(raw, 'Direction'), 'type': type,
      'marginMode': _rawValue(raw, 'Margin Mode'),
      'price': _number(_rawValue(raw, 'Price')),
      'filledVolumeCoins': _number(_rawValue(raw, 'Filled Volume(Coins)')),
      'fee': _number(_rawValue(raw, 'Fee')),
      'realizedPnl': _number(_rawValue(raw, 'Realized P&L')),
      'takerMaker': _rawValue(raw, 'Taker/Maker'), 'orderId': orderId,
    };
  }

  Map<String, Object?>? _normalizeFinancial(
    Map<String, String> raw, String sheet, int row, List<LBankImportIssue> issues,
  ) {
    final time = _rawValue(raw, 'Time');
    final type = _rawValue(raw, 'Funding Type');
    final asset = _rawValue(raw, 'asset');
    if (time.isEmpty || type.isEmpty || asset.isEmpty) {
      issues.add(LBankImportIssue(sheet: sheet, rowNumber: row,
        message: 'زمان، دارایی یا نوع سابقه مالی خالی است؛ ردیف وارد نشد.'));
      return null;
    }
    final parsedTime = _parseTime(time, Duration.zero);
    if (parsedTime == null) {
      issues.add(LBankImportIssue(sheet: sheet, rowNumber: row, message: 'قالب زمان قابل تشخیص نیست: $time'));
      return null;
    }
    return {
      'timeOriginal': time, 'sourceUtcOffsetMinutes': 0,
      'timeUtc': parsedTime.toIso8601String(),
      'symbol': _rawValue(raw, 'Symbol'), 'asset': asset,
      'fundingType': type, 'amount': _number(_rawValue(raw, 'Amount')),
      'total': _number(_rawValue(raw, 'Total')),
    };
  }

  DateTime? _parseTime(String source, Duration sourceOffset) {
    final normalized = source.replaceAll('/', '-').replaceAll('T', ' ').trim();
    final explicit = DateTime.tryParse(normalized);
    if (explicit == null) return null;
    if (RegExp(r'(Z|[+-]\d\d:?\d\d)$').hasMatch(normalized)) return explicit.toUtc();
    return DateTime.utc(
      explicit.year, explicit.month, explicit.day, explicit.hour,
      explicit.minute, explicit.second, explicit.millisecond, explicit.microsecond,
    ).subtract(sourceOffset);
  }

  double? _number(String value) {
    final normalized = value.replaceAll(',', '').trim();
    if (normalized.isEmpty || normalized == '-') return null;
    return double.tryParse(normalized);
  }

  String _rawValue(Map<String, String> raw, String header) {
    final target = _normalHeader(header);
    for (final entry in raw.entries) {
      if (_normalHeader(entry.key) == target) return entry.value;
    }
    return '';
  }

  String _normalHeader(String value) =>
      value.replaceAll('\uFEFF', '').trim().toLowerCase().replaceAll(RegExp(r'\s+'), ' ');

  String _fingerprint(LBankSheetKind kind, Map<String, String> raw) {
    if (kind == LBankSheetKind.transactions) return 'trade:${_rawValue(raw, 'OrderID')}';
    final canonical = <String, String>{
      for (final key in raw.keys.toList()..sort()) key: raw[key] ?? '',
    };
    return 'financial:${base64Url.encode(utf8.encode(jsonEncode(canonical)))}';
  }
}
