import 'package:material_ui/material_ui.dart';

import '../domain/storage/local_database.dart';
import 'shell/statement_shell.dart';
import 'statement_database_scope.dart';
import 'theme/statement_theme.dart';

class StatementApp extends StatelessWidget {
  const StatementApp({required this.database, super.key});
  final LocalDatabase database;

  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'استیتمنت',
    debugShowCheckedModeBanner: false,
    theme: StatementTheme.dark(),
    builder: (context, child) => Directionality(
      textDirection: TextDirection.rtl,
      child: child ?? const SizedBox.shrink(),
    ),
    home: StatementDatabaseScope(
      database: database,
      child: const StatementShell(),
    ),
  );
}
