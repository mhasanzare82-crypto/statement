import 'package:file_picker/file_picker.dart';
import 'package:material_ui/material_ui.dart';

import '../../domain/importing/lbank_import_models.dart';
import '../../domain/importing/lbank_import_service.dart';
import '../statement_database_scope.dart';

class LBankImportPage extends StatefulWidget {
  const LBankImportPage({super.key});
  @override
  State<LBankImportPage> createState() => _LBankImportPageState();
}

class _LBankImportPageState extends State<LBankImportPage> {
  LBankImportPreview? _preview;
  String? _fileName;
  bool _busy = false;
  String? _message;

  Future<void> _selectFile() async {
    final database = StatementDatabaseScope.of(context);
    setState(() { _busy = true; _message = null; });
    try {
      final file = await FilePicker.pickFile(
        type: FileType.custom,
        allowedExtensions: const ['xlsx'],
      );
      if (file == null) return;
      final bytes = await file.readAsBytes();
      final service = LBankImportService(database);
      final preview = await service.preview(fileName: file.name, bytes: bytes);
      if (!mounted) return;
      setState(() { _fileName = file.name; _preview = preview; });
    } catch (error) {
      if (mounted) setState(() => _message = 'خواندن فایل ناموفق بود: $error');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _import() async {
    final preview = _preview;
    if (preview == null || !preview.canImport) return;
    setState(() { _busy = true; _message = null; });
    try {
      final service = LBankImportService(StatementDatabaseScope.of(context));
      final count = await service.commit(preview);
      if (!mounted) return;
      setState(() {
        _message = '$count ردیف با موفقیت در مجموعه داده جدید ثبت شد.';
        _preview = null;
        _fileName = null;
      });
    } catch (error) {
      if (mounted) setState(() => _message = 'ثبت اطلاعات ناموفق بود: $error');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final preview = _preview;
    return ListView(
      padding: const EdgeInsets.all(24),
      children: [
        Text('ورود استیتمنت LBank', style: Theme.of(context).textTheme.headlineSmall),
        const SizedBox(height: 8),
        const Text('فقط فایل Excel با فرمت XLSX پذیرفته می‌شود. فایل اصلی تغییر نمی‌کند.'),
        const SizedBox(height: 20),
        OutlinedButton.icon(
          onPressed: _busy ? null : _selectFile,
          icon: const Icon(Icons.upload_file),
          label: Text(_fileName ?? 'انتخاب فایل Excel'),
        ),
        if (_busy) const LinearProgressIndicator(),
        if (_message != null) ...[
          const SizedBox(height: 12),
          Text(_message!, style: TextStyle(color: Theme.of(context).colorScheme.primary)),
        ],
        if (preview != null) ...[
          const SizedBox(height: 24),
          Text('پیش‌نمایش: ${preview.fileName}', style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 12),
          Wrap(spacing: 12, runSpacing: 12, children: [
            _Stat(label: 'ردیف جدید', value: preview.newCount),
            _Stat(label: 'تکراری', value: preview.duplicateCount),
            _Stat(label: 'هشدار', value: preview.warningCount),
            _Stat(label: 'خطا', value: preview.errorCount),
          ]),
          const SizedBox(height: 16),
          Text('شیت‌های معاملات: ${preview.transactionSheets.join('، ')}'),
          Text('شیت‌های مالی: ${preview.financialSheets.join('، ')}'),
          const SizedBox(height: 12),
          for (final issue in preview.issues)
            ListTile(
              dense: true,
              leading: Icon(
                issue.severity == ImportIssueSeverity.error ? Icons.error_outline : Icons.warning_amber,
                color: issue.severity == ImportIssueSeverity.error ? Colors.red : Colors.orange,
              ),
              title: Text(issue.message),
              subtitle: Text('${issue.sheet} — ردیف ${issue.rowNumber}'),
            ),
          const SizedBox(height: 12),
          FilledButton.icon(
            onPressed: _busy || !preview.canImport ? null : _import,
            icon: const Icon(Icons.save_alt),
            label: const Text('تأیید و ذخیره اطلاعات'),
          ),
        ],
      ],
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat({required this.label, required this.value});
  final String label;
  final int value;
  @override
  Widget build(BuildContext context) => Chip(label: Text('$label: $value'));
}
