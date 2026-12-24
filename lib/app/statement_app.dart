import 'package:flutter/material.dart';
import 'shell/statement_shell.dart';
import 'theme/statement_theme.dart';

class StatementApp extends StatelessWidget {
  const StatementApp({super.key});

  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'استیتمنت',
    debugShowCheckedModeBanner: false,
    theme: StatementTheme.dark(),
    builder: (context, child) => Directionality(
      textDirection: TextDirection.rtl,
      child: child ?? const SizedBox.shrink(),
    ),
    home: const StatementShell(),
  );
}
