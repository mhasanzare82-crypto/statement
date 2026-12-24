import 'package:material_ui/material_ui.dart';

import '../imports/lbank_import_page.dart';
import '../reports/reports_page.dart';
import '../statement_database_scope.dart';
import 'statement_destination.dart';

class StatementShell extends StatefulWidget {
  const StatementShell({super.key});
  @override
  State<StatementShell> createState() => _StatementShellState();
}

class _StatementShellState extends State<StatementShell> {
  StatementDestination _selected = StatementDestination.dashboard;

  @override
  Widget build(BuildContext context) {
    final items = StatementDestination.values;
    final compact = MediaQuery.sizeOf(context).width < 760;
    return Scaffold(
      appBar: AppBar(
        title: const Row(children: [
          Icon(Icons.candlestick_chart, color: Color(0xFF20C997)),
          SizedBox(width: 10),
          Text('STATEMENT', style: TextStyle(fontWeight: FontWeight.w800)),
        ]),
        actions: [Padding(
          padding: const EdgeInsetsDirectional.only(end: 16),
          child: Chip(
            avatar: const Icon(Icons.circle, size: 9, color: Color(0xFF20C997)),
            label: const Text('LBank'),
            side: BorderSide.none,
          ),
        )],
      ),
      drawer: compact ? Drawer(
        child: SafeArea(
          child: NavigationDrawer(
            selectedIndex: _selected.index,
            onDestinationSelected: (index) {
              setState(() => _selected = items[index]);
              Navigator.of(context).pop();
            },
            children: [
              const Padding(
                padding: EdgeInsets.fromLTRB(28, 20, 16, 12),
                child: Text('بخش‌های برنامه', style: TextStyle(fontWeight: FontWeight.bold)),
              ),
              for (final item in items)
                NavigationDrawerDestination(icon: Icon(item.icon), label: Text(item.label)),
            ],
          ),
        ),
      ) : null,
      body: Row(children: [
        if (!compact) NavigationRail(
          extended: MediaQuery.sizeOf(context).width >= 1120,
          selectedIndex: _selected.index,
          onDestinationSelected: _select,
          destinations: [for (final item in items)
            NavigationRailDestination(icon: Icon(item.icon), label: Text(item.label))],
        ),
        if (!compact) const VerticalDivider(width: 1),
        Expanded(child: _DestinationView(destination: _selected)),
      ]),
    );
  }

  void _select(int index) => setState(() {
    _selected = StatementDestination.values[index];
  });
}

class _DestinationView extends StatelessWidget {
  const _DestinationView({required this.destination});
  final StatementDestination destination;

  @override
  Widget build(BuildContext context) {
    if (destination == StatementDestination.imports) return const LBankImportPage();
    if (destination == StatementDestination.reports) {
      return ReportsPage(database: StatementDatabaseScope.of(context));
    }
    return Padding(
      padding: const EdgeInsets.all(24),
      child: Align(
        alignment: AlignmentDirectional.topStart,
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(destination.label,
            style: Theme.of(context).textTheme.headlineMedium?.copyWith(fontWeight: FontWeight.bold)),
          const SizedBox(height: 8),
          Text('زیرساخت این بخش در مراحل بعدی توسعه پیاده‌سازی می‌شود.',
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
              color: Theme.of(context).colorScheme.onSurfaceVariant)),
          const SizedBox(height: 24),
          Card(child: SizedBox(width: double.infinity, child: Padding(
            padding: const EdgeInsets.all(24),
            child: Row(children: [
              Icon(destination.icon, size: 28, color: Theme.of(context).colorScheme.primary),
              const SizedBox(width: 16),
              Expanded(child: Text('Statement آماده توسعه ماژول ${destination.label} است.')),
            ]),
          ))),
        ]),
      ),
    );
  }
}
