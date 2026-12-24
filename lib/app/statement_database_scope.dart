import 'package:flutter/widgets.dart';

import '../domain/storage/local_database.dart';

class StatementDatabaseScope extends InheritedWidget {
  const StatementDatabaseScope({
    required this.database,
    required super.child,
    super.key,
  });

  final LocalDatabase database;

  static LocalDatabase of(BuildContext context) {
    final scope = context.dependOnInheritedWidgetOfExactType<StatementDatabaseScope>();
    assert(scope != null, 'StatementDatabaseScope is missing from the widget tree.');
    return scope!.database;
  }

  @override
  bool updateShouldNotify(StatementDatabaseScope oldWidget) =>
      !identical(database, oldWidget.database);
}
