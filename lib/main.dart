import 'package:material_ui/material_ui.dart';
import 'package:idb_shim/idb_browser.dart';

import 'app/statement_app.dart';
import 'core/errors/app_failure.dart';
import 'data/datasources/indexed_db_local_database.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  final database = IndexedDbLocalDatabase(factory: idbFactoryWeb);
  try {
    await database.initialize();
    runApp(StatementApp(database: database));
  } on Object catch (error) {
    runApp(_StartupFailureApp(error: StorageFailure(
      'پایگاه داده محلی راه‌اندازی نشد.',
      cause: error,
    )));
  }
}

class _StartupFailureApp extends StatelessWidget {
  const _StartupFailureApp({required this.error});
  final AppFailure error;

  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'استیتمنت',
    debugShowCheckedModeBanner: false,
    home: Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.storage_rounded, size: 48, color: Colors.redAccent),
                const SizedBox(height: 16),
                const Text('راه‌اندازی ذخیره‌سازی ناموفق بود.'),
                const SizedBox(height: 8),
                Text(error.message),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}
