import 'package:flutter_test/flutter_test.dart';
import 'package:idb_shim/idb_io.dart';
import 'package:statement/core/storage/database_schema.dart';
import 'package:statement/data/datasources/indexed_db_local_database.dart';
import 'package:statement/domain/trading/lbank_trade_reconstruction_service.dart';

void main() {
  test('reconstructs LBank records and atomically persists a calculation run', () async {
    final database = IndexedDbLocalDatabase(factory: newIdbFactoryMemory());
    await database.initialize();
    addTearDown(database.close);

    await database.put(
      store: StatementDatabaseSchema.rawTransactions,
      key: 'lbank:OPEN-1',
      value: {
        'id': 'lbank:OPEN-1',
        'sheet': 'TransactionHistory-1',
        'rowNumber': 2,
        'normalized': {
          'timeUtc': '2026-12-01T08:00:00.000Z',
          'symbol': 'BTCUSDT',
          'type': 'Open Long',
          'marginMode': 'Cross',
          'price': 100.0,
          'filledVolumeCoins': 2.0,
          'fee': -0.2,
          'realizedPnl': 0.0,
          'orderId': 'OPEN-1',
        },
      },
    );
    await database.put(
      store: StatementDatabaseSchema.rawTransactions,
      key: 'lbank:CLOSE-1',
      value: {
        'id': 'lbank:CLOSE-1',
        'sheet': 'TransactionHistory-1',
        'rowNumber': 3,
        'normalized': {
          'timeUtc': '2026-12-01T09:00:00.000Z',
          'symbol': 'BTCUSDT',
          'type': 'Close Long',
          'marginMode': 'Cross',
          'price': 110.0,
          'filledVolumeCoins': 1.0,
          'fee': -0.1,
          'realizedPnl': 10.0,
          'orderId': 'CLOSE-1',
        },
      },
    );

    final service = LBankTradeReconstructionService(database);
    final runId = await service.reconstructAndPersist();

    final run = await database.get(
      store: StatementDatabaseSchema.calculationRuns,
      key: runId,
    );
    expect(run?['status'], 'completed');
    expect(run?['executionCount'], 2);
    expect(run?['completedTradeCount'], 1);
    expect(run?['openPositionCount'], 1);
    expect(run?['expectancy'], 9.8);
    expect(run?['totalNetPnl'], 9.8);

    final metricRows = await database.getAll(
      store: StatementDatabaseSchema.metrics,
    );
    expect(metricRows, hasLength(1));
    expect(metricRows.single['runId'], runId);
    expect(metricRows.single['expectancy'], 9.8);
    expect(metricRows.single['profitFactor'], isNull);
    expect(metricRows.single['capitalBasisStatus'], 'not_provided');

    final completed = await database.getAll(
      store: StatementDatabaseSchema.completedTrades,
    );
    expect(completed, hasLength(1));
    expect(completed.single['realizedPnl'], 10.0);

    final positions = await database.getAll(
      store: StatementDatabaseSchema.positions,
    );
    expect(positions, hasLength(1));
    expect(positions.single['remainingQuantity'], 1.0);

    final executions = await database.getAll(
      store: StatementDatabaseSchema.executions,
    );
    expect(executions, hasLength(2));
  });
}
