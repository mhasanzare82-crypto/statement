import 'package:material_ui/material_ui.dart';

enum StatementDestination {
  dashboard('داشبورد', Icons.dashboard_outlined),
  imports('ورود اطلاعات', Icons.file_upload_outlined),
  rawData('داده‌های خام', Icons.storage_outlined),
  trades('معاملات', Icons.swap_horiz),
  positions('موقعیت‌ها', Icons.account_balance_wallet_outlined),
  financialRecords('سوابق مالی', Icons.receipt_long_outlined),
  formulaLibrary('کتابخانه شاخص‌ها', Icons.functions),
  customFormulas('فرمول‌های سفارشی', Icons.calculate_outlined),
  tradeAnalytics('تحلیل معاملات', Icons.query_stats),
  accountAnalytics('تحلیل حساب', Icons.pie_chart_outline),
  reports('گزارش‌ها', Icons.assessment_outlined),
  settings('تنظیمات و پشتیبان', Icons.settings_outlined);

  const StatementDestination(this.label, this.icon);
  final String label;
  final IconData icon;
}
