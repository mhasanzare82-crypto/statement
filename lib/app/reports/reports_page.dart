import 'package:material_ui/material_ui.dart';

import '../../core/storage/database_schema.dart';
import '../../domain/storage/local_database.dart';

class StatementReportSnapshot {
  const StatementReportSnapshot({
    required this.runs,
    required this.metrics,
    required this.trades,
    required this.results,
  });

  final List<Map<String, Object?>> runs;
  final List<Map<String, Object?>> metrics;
  final List<Map<String, Object?>> trades;
  final List<Map<String, Object?>> results;

  static Future<StatementReportSnapshot> load(LocalDatabase database) async {
    final values = await Future.wait([
      database.getAll(store: StatementDatabaseSchema.calculationRuns),
      database.getAll(store: StatementDatabaseSchema.metrics),
      database.getAll(store: StatementDatabaseSchema.completedTrades),
      database.getAll(store: StatementDatabaseSchema.calculationResults),
    ]);
    final runs = values[0]..sort((a, b) =>
        (b['createdAt'] ?? '').toString().compareTo((a['createdAt'] ?? '').toString()));
    return StatementReportSnapshot(
      runs: List.unmodifiable(runs),
      metrics: List.unmodifiable(values[1]),
      trades: List.unmodifiable(values[2]),
      results: List.unmodifiable(values[3]),
    );
  }
}

class ReportsPage extends StatefulWidget {
  const ReportsPage({super.key, required this.database});
  final LocalDatabase database;

  @override
  State<ReportsPage> createState() => _ReportsPageState();
}

class _ReportsPageState extends State<ReportsPage> with SingleTickerProviderStateMixin {
  late final TabController _tabs = TabController(length: 2, vsync: this);
  late Future<StatementReportSnapshot> _future = StatementReportSnapshot.load(widget.database);
  String? _runId;
  String _symbolFilter = '';

  @override
  void dispose() {
    _tabs.dispose();
    super.dispose();
  }

  void _reload() {
    setState(() {
      _runId = null;
      _future = StatementReportSnapshot.load(widget.database);
    });
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<StatementReportSnapshot>(
    future: _future,
    builder: (context, state) {
      if (state.connectionState != ConnectionState.done) {
        return const Center(child: CircularProgressIndicator());
      }
      if (state.hasError) {
        return Center(child: Text('بارگذاری گزارش‌ها ناموفق بود: ${state.error}'));
      }
      final data = state.data!;
      if (data.runs.isEmpty) {
        return _emptyState(context);
      }
      final selectedId = data.runs.any((r) => r['id'] == _runId)
          ? _runId! : data.runs.first['id'].toString();
      final run = data.runs.firstWhere((r) => r['id'] == selectedId);
      final metrics = data.metrics.where((m) => m['runId'] == selectedId).toList();
      final metric = metrics.isEmpty ? run : metrics.first;
      final trades = data.trades.where((t) => t['runId'] == selectedId).where((t) {
        final symbol = (t['symbol'] ?? '').toString().toUpperCase();
        return _symbolFilter.isEmpty || symbol.contains(_symbolFilter.toUpperCase());
      }).toList();
      final results = data.results.where((r) => r['runId'] == selectedId).toList();
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 8),
            child: Row(children: [
              Expanded(child: Text('گزارش‌های معاملاتی', style: Theme.of(context).textTheme.headlineSmall)),
              IconButton(onPressed: _reload, tooltip: 'بارگذاری مجدد', icon: const Icon(Icons.refresh)),
            ]),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: DropdownButtonFormField<String>(
              value: selectedId,
              decoration: const InputDecoration(labelText: 'اجرای محاسباتی', border: OutlineInputBorder()),
              items: [for (final item in data.runs)
                DropdownMenuItem(value: item['id'].toString(),
                  child: Text('${item['source'] ?? 'LBank'} — ${item['createdAt'] ?? item['id']}',
                    overflow: TextOverflow.ellipsis))],
              onChanged: (value) => setState(() => _runId = value),
            ),
          ),
          const SizedBox(height: 8),
          TabBar(controller: _tabs, tabs: const [
            Tab(text: 'گزارش جامع'),
            Tab(text: 'گزارش‌های مستقل'),
          ]),
          Expanded(child: TabBarView(controller: _tabs, children: [
            _comprehensive(context, run, metric, trades.length, results),
            _individual(context, trades, results),
          ])),
        ],
      );
    },
  );

  Widget _emptyState(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.all(28),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        const Icon(Icons.assessment_outlined, size: 48),
        const SizedBox(height: 12),
        Text('هنوز گزارشی وجود ندارد', style: Theme.of(context).textTheme.titleLarge),
        const SizedBox(height: 8),
        const Text('ابتدا فایل استیتمنت LBank را وارد کنید و اجرای بازسازی معاملات را انجام دهید.'),
      ]),
    ),
  );

  Widget _comprehensive(BuildContext context, Map<String, Object?> run,
      Map<String, Object?> metric, int tradeCount, List<Map<String, Object?>> results) {
    final summary = [
      ('سود خالص', metric['totalNetPnl'], Icons.account_balance_wallet_outlined),
      ('سود ناخالص', metric['totalGrossPnl'], Icons.trending_up),
      ('Win Rate', metric['winRate'], Icons.percent),
      ('Profit Factor', metric['profitFactor'], Icons.functions),
      ('Expectancy', metric['expectancy'], Icons.show_chart),
      ('حداکثر Drawdown', metric['maxDrawdown'], Icons.trending_down),
      ('کارمزد', metric['totalFees'], Icons.receipt_long),
      ('Funding', metric['totalFunding'], Icons.swap_vert),
    ];
    return ListView(padding: const EdgeInsets.all(20), children: [
      Wrap(spacing: 12, runSpacing: 12, children: [
        _stat(context, 'معاملات بسته‌شده', metric['closedTradeCount'] ?? run['completedTradeCount'] ?? tradeCount),
        _stat(context, 'موقعیت‌های باز', metric['openPositionCount'] ?? run['openPositionCount'] ?? 0),
        _stat(context, 'رویدادهای اجرا', run['executionCount'] ?? 0),
        _stat(context, 'مغایرت‌های PnL', _countKind(results, 'pnl_reconciliation', 'mismatch')),
      ]),
      const SizedBox(height: 20),
      Text('شاخص‌های عملکرد', style: Theme.of(context).textTheme.titleLarge),
      const SizedBox(height: 10),
      for (final item in summary)
        Card(child: ListTile(
          dense: true,
          leading: Icon(item.$3),
          title: Text(item.$1),
          trailing: Text(_format(item.$2), style: const TextStyle(fontWeight: FontWeight.bold)),
        )),
      const SizedBox(height: 12),
      Text('اطلاعات اجرا: ${run['createdAt'] ?? '—'}'),
      Text('شناسه اجرا: ${run['id'] ?? '—'}'),
      Text('وضعیت: ${run['status'] ?? '—'}'),
      if (metric['returnOnCapitalPercent'] == null)
        const Padding(
          padding: EdgeInsets.only(top: 8),
          child: Text('بازده سرمایه محاسبه نشده است؛ مبنای سرمایه اولیه هنوز تعریف نشده است.'),
        ),
    ]);
  }

  Widget _individual(BuildContext context, List<Map<String, Object?>> trades,
      List<Map<String, Object?>> results) {
    final funding = results.where((r) => r['kind'] == 'funding_allocation' || r['kind'] == 'unallocated_funding').toList();
    final reconciliations = results.where((r) => r['kind'] == 'pnl_reconciliation').toList();
    final unmatched = results.where((r) => r['kind'] == 'unmatched_trade_event').toList();
    return ListView(padding: const EdgeInsets.all(20), children: [
      TextField(
        decoration: const InputDecoration(
          labelText: 'فیلتر نماد',
          hintText: 'مثلاً BTC',
          prefixIcon: Icon(Icons.search),
          border: OutlineInputBorder(),
        ),
        onChanged: (value) => setState(() => _symbolFilter = value.trim()),
      ),
      const SizedBox(height: 16),
      _sectionTitle(context, 'گزارش معاملات (${trades.length})'),
      if (trades.isEmpty) const ListTile(title: Text('معامله‌ای مطابق فیلتر وجود ندارد.')),
      for (final trade in trades)
        Card(child: ListTile(
          title: Text('${trade['symbol'] ?? '—'} • ${trade['side'] ?? '—'}'),
          subtitle: Text('${trade['openedAtUtc'] ?? '—'} تا ${trade['closedAtUtc'] ?? '—'}'),
          trailing: Text(_format(trade['realizedPnl']),
            style: TextStyle(color: _number(trade['realizedPnl']) >= 0 ? Colors.green : Colors.red)),
        )),
      const SizedBox(height: 16),
      _sectionTitle(context, 'گزارش Funding (${funding.length})'),
      for (final item in funding)
        ListTile(dense: true, title: Text('${item['symbol'] ?? item['asset'] ?? '—'}'),
          subtitle: Text('${item['kind']}'), trailing: Text(_format(item['amount']))),
      const SizedBox(height: 16),
      _sectionTitle(context, 'مغایرت‌های مالی (${reconciliations.length})'),
      for (final item in reconciliations)
        ListTile(dense: true, title: Text('${item['symbol'] ?? '—'} • ${item['status'] ?? '—'}'),
          trailing: Text(_format(item['difference']))),
      const SizedBox(height: 16),
      _sectionTitle(context, 'رویدادهای تطبیق‌نیافته (${unmatched.length})'),
      for (final item in unmatched)
        ListTile(dense: true, title: Text('${item['symbol'] ?? '—'}'),
          subtitle: Text('${item['reason'] ?? '—'}'),
          trailing: Text(_format(item['unmatchedQuantity']))),
    ]);
  }

  Widget _sectionTitle(BuildContext context, String value) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 8),
    child: Text(value, style: Theme.of(context).textTheme.titleMedium),
  );

  Widget _stat(BuildContext context, String label, Object? value) => SizedBox(
    width: 170,
    child: Card(child: Padding(
      padding: const EdgeInsets.all(14),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(label, style: Theme.of(context).textTheme.bodySmall),
        const SizedBox(height: 6),
        Text(_format(value), style: Theme.of(context).textTheme.titleMedium),
      ]),
    )),
  );

  int _countKind(List<Map<String, Object?>> rows, String kind, String? status) =>
      rows.where((r) => r['kind'] == kind && (status == null || r['status'] == status)).length;

  double _number(Object? value) => value is num ? value.toDouble() : double.tryParse(value?.toString() ?? '') ?? 0;

  String _format(Object? value) {
    if (value == null) return '—';
    if (value is num) return value.toStringAsFixed(4);
    return value.toString();
  }
}
