import 'dart:typed_data';

import 'package:excel_ce/excel_ce.dart';

class LBankXlsxDecoder {
  const LBankXlsxDecoder();

  Map<String, List<List<String>>> decode(Uint8List bytes) {
    final workbook = Excel.decodeBytes(bytes);
    final result = <String, List<List<String>>>{};
    for (final name in workbook.tables.keys) {
      final sheet = workbook.tables[name];
      if (sheet == null) continue;
      result[name] = sheet.rows.map((row) =>
        row.map((cell) => cell?.value?.toString().trim() ?? '').toList(growable: false)
      ).toList(growable: false);
    }
    if (result.isEmpty) throw const FormatException('فایل Excel هیچ شیت قابل‌خواندنی ندارد.');
    return result;
  }
}
