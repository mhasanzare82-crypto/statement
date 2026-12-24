import '../storage/import_batch_database.dart';
import '../storage/local_database.dart';
import '../../core/storage/database_schema.dart';
import 'fifo_trade_engine.dart';
import 'funding_allocation.dart';
import 'lbank_financial_reconciler.dart';
import 'lbank_trade_event_adapter.dart';
import 'trade_engine_models.dart';
import 'trading_performance_metrics.dart';

class LBankTradeReconstructionResult {
  const LBankTradeReconstructionResult({
    required this.events,
    required this.trades,
    required this.funding,
    required this.financialReconciliation,
    required this.performanceMetrics,
    required this.unsupportedTradeRows,
    required this.ignoredFinancialRows,
  });
  final List<TradeExecutionEvent> events;
  final TradeEngineResult trades;
  final FundingAllocationResult funding;
  final FinancialReconciliationResult financialReconciliation;
  final TradePerformanceMetrics performanceMetrics;
  final List<Map<String, Object?>> unsupportedTradeRows;
  final int ignoredFinancialRows;
}

class LBankTradeReconstructionService {
  LBankTradeReconstructionService(
    this._database, {
    LBankTradeEventAdapter tradeAdapter = const LBankTradeEventAdapter(),
    FifoTradeEngine engine = const FifoTradeEngine(),
    FundingAllocator fundingAllocator = const FundingAllocator(),
    LBankFinancialReconciler financialReconciler = const LBankFinancialReconciler(),
  }) : _tradeAdapter = tradeAdapter,
       _engine = engine,
       _fundingAllocator = fundingAllocator,
       _financialReconciler = financialReconciler;

  final LocalDatabase _database;
  final LBankTradeEventAdapter _tradeAdapter;
  final FifoTradeEngine _engine;
  final FundingAllocator _fundingAllocator;
  final LBankFinancialReconciler _financialReconciler;
  final TradingPerformanceMetricsCalculator _metricsCalculator =
      const TradingPerformanceMetricsCalculator();

  Future<LBankTradeReconstructionResult> reconstruct() async {
    final rawTrades = await _database.getAll(
      store: StatementDatabaseSchema.rawTransactions,
    );
    final rawFinancial = await _database.getAll(
      store: StatementDatabaseSchema.rawFinancialRecords,
    );

    final adapted = _tradeAdapter.adapt(rawTrades);
    final trades = _engine.process(adapted.events);
    final fundingEvents = <FundingEvent>[];
    var ignoredFinancialRows = 0;

    for (final record in rawFinancial) {
      final normalized = record['normalized'];
      if (normalized is! Map) {
        ignoredFinancialRows++;
        continue;
      }
      final type = (normalized['fundingType'] ?? '').toString().trim().toLowerCase();
      if (type != 'funding fee') {
        ignoredFinancialRows++;
        continue;
      }
      final time = DateTime.tryParse((normalized['timeUtc'] ?? '').toString());
      final amount = _number(normalized['amount']);
      final symbol = (normalized['symbol'] ?? '').toString().trim();
      final asset = (normalized['asset'] ?? '').toString().trim();
      if (time == null || amount == null || symbol.isEmpty || asset.isEmpty) {
        ignoredFinancialRows++;
        continue;
      }
      fundingEvents.add(FundingEvent(
        id: (record['id'] ?? '').toString(),
        symbol: symbol,
        asset: asset,
        occurredAtUtc: time.toUtc(),
        amount: amount,
      ));
    }

    final funding = _fundingAllocator.allocate(
      fundingEvents: fundingEvents,
      trades: trades,
    );
    final reconciliation = _financialReconciler.reconcile(
      events: adapted.events,
      trades: trades,
      fundingEvents: fundingEvents,
      funding: funding,
    );
    final performanceMetrics = _metricsCalculator.calculate(
      trades: trades,
      funding: funding,
    );
    return LBankTradeReconstructionResult(
      events: List.unmodifiable(adapted.events),
      trades: trades,
      funding: funding,
      financialReconciliation: reconciliation,
      performanceMetrics: performanceMetrics,
      unsupportedTradeRows: adapted.unsupportedRows,
      ignoredFinancialRows: ignoredFinancialRows,
    );
  }

  /// Rebuilds the current imported LBank data and atomically persists a
  /// versioned snapshot. Previous calculation runs remain available for audit.
  Future<String> reconstructAndPersist() async {
    final result = await reconstruct();
    final database = _database;
    if (database is! ImportBatchDatabase) {
      throw UnsupportedError(
        'ذخیره اتمیک نتایج بازسازی در این پایگاه داده پشتیبانی نمی‌شود.',
      );
    }

    final runId = DateTime.now().toUtc().microsecondsSinceEpoch.toString();
    final createdAt = DateTime.now().toUtc().toIso8601String();
    final executions = <String, Map<String, Object?>>{};
    final positions = <String, Map<String, Object?>>{};
    final completed = <String, Map<String, Object?>>{};
    final results = <String, Map<String, Object?>>{};

    for (var i = 0; i < result.events.length; i++) {
      final event = result.events[i];
      final id = '$runId:execution:$i';
      executions[id] = {
        'id': id, 'runId': runId, 'sourceEventId': event.id,
        'orderId': event.orderId, 'symbol': event.key.symbol,
        'side': event.key.side.name, 'marginMode': event.key.marginMode,
        'positionId': event.key.positionId, 'type': event.type.name,
        'occurredAtUtc': event.occurredAtUtc.toIso8601String(),
        'quantity': event.quantity, 'price': event.price, 'fee': event.fee,
        'realizedPnl': event.realizedPnl, 'sourceSheet': event.sourceSheet,
        'sourceRowNumber': event.sourceRowNumber,
      };
    }

    for (var i = 0; i < result.trades.openPositions.length; i++) {
      final position = result.trades.openPositions[i];
      final id = '$runId:position:$i';
      positions[id] = {
        'id': id, 'runId': runId, 'openEventId': position.openEventId,
        'openOrderId': position.openOrderId,
        'symbol': position.positionKey.symbol,
        'side': position.positionKey.side.name,
        'marginMode': position.positionKey.marginMode,
        'positionId': position.positionKey.positionId,
        'openedAtUtc': position.openedAtUtc.toIso8601String(),
        'remainingQuantity': position.remainingQuantity,
        'entryPrice': position.entryPrice,
        'remainingOpenFee': position.remainingOpenFee,
      };
    }

    for (var i = 0; i < result.trades.closedAllocations.length; i++) {
      final trade = result.trades.closedAllocations[i];
      final id = '$runId:trade:$i';
      completed[id] = {
        'id': id, 'runId': runId,
        'symbol': trade.positionKey.symbol,
        'side': trade.positionKey.side.name,
        'marginMode': trade.positionKey.marginMode,
        'openEventId': trade.openEventId, 'openOrderId': trade.openOrderId,
        'closeEventId': trade.closeEventId, 'closeOrderId': trade.closeOrderId,
        'openedAtUtc': trade.openedAtUtc.toIso8601String(),
        'closedAtUtc': trade.closedAtUtc.toIso8601String(),
        'quantity': trade.quantity, 'entryPrice': trade.entryPrice,
        'exitPrice': trade.exitPrice, 'realizedPnl': trade.realizedPnl,
        'openFee': trade.openFee, 'closeFee': trade.closeFee,
        'forced': trade.forced,
      };
    }

    results['$runId:summary'] = {
      'id': '$runId:summary', 'runId': runId, 'kind': 'summary',
      'executionCount': result.events.length,
      'completedTradeCount': result.trades.closedAllocations.length,
      'openPositionCount': result.trades.openPositions.length,
      'unmatchedEventCount': result.trades.unmatchedEvents.length,
      'fundingAllocationCount': result.funding.allocations.length,
      'unallocatedFundingCount': result.funding.unallocated.length,
      'unsupportedTradeRowCount': result.unsupportedTradeRows.length,
      'ignoredFinancialRowCount': result.ignoredFinancialRows,
      'pnlMatchedCount': result.financialReconciliation.pnlMatchedCount,
      'pnlMismatchCount': result.financialReconciliation.pnlMismatchCount,
      'pnlUnverifiableCount': result.financialReconciliation.pnlUnverifiableCount,
      'sourceFeeTotal': result.financialReconciliation.sourceFeeTotal,
      'allocatedFeeTotal': result.financialReconciliation.allocatedFeeTotal,
      'unallocatedFeeDifference': result.financialReconciliation.unallocatedFeeDifference,
      'fundingSourceTotal': result.financialReconciliation.fundingSourceTotal,
      'fundingAllocatedTotal': result.financialReconciliation.fundingAllocatedTotal,
      'fundingUnallocatedTotal': result.financialReconciliation.fundingUnallocatedTotal,
      'fundingConservationDifference': result.financialReconciliation.fundingConservationDifference,
      'expectancy': result.performanceMetrics.expectancy,
      'totalGrossPnl': result.performanceMetrics.totalGrossPnl,
      'totalFees': result.performanceMetrics.totalFees,
      'totalFunding': result.performanceMetrics.totalFunding,
      'totalNetPnl': result.performanceMetrics.totalNetPnl,
      'winRate': result.performanceMetrics.winRate,
      'profitFactor': result.performanceMetrics.profitFactor,
      'maxDrawdown': result.performanceMetrics.maxDrawdown,
      'maxDrawdownPercent': result.performanceMetrics.maxDrawdownPercent,
      'maxConsecutiveWins': result.performanceMetrics.maxConsecutiveWins,
      'maxConsecutiveLosses': result.performanceMetrics.maxConsecutiveLosses,
    };


    for (var i = 0; i < result.financialReconciliation.pnlItems.length; i++) {
      final item = result.financialReconciliation.pnlItems[i];
      final id = '$runId:pnl-reconciliation:$i';
      results[id] = {
        'id': id, 'runId': runId, 'kind': 'pnl_reconciliation',
        'openEventId': item.openEventId, 'closeEventId': item.closeEventId,
        'symbol': item.symbol, 'side': item.side.name,
        'quantity': item.quantity,
        'exchangeRealizedPnl': item.exchangeRealizedPnl,
        'independentGrossPnl': item.independentGrossPnl,
        'difference': item.difference, 'status': item.status.name,
      };
    }

    for (var i = 0; i < result.trades.unmatchedEvents.length; i++) {
      final unmatched = result.trades.unmatchedEvents[i];
      final id = '$runId:unmatched:$i';
      results[id] = {
        'id': id, 'runId': runId, 'kind': 'unmatched_trade_event',
        'sourceEventId': unmatched.event.id,
        'orderId': unmatched.event.orderId,
        'symbol': unmatched.event.key.symbol,
        'side': unmatched.event.key.side.name,
        'reason': unmatched.reason,
        'unmatchedQuantity': unmatched.unmatchedQuantity,
      };
    }

    for (var i = 0; i < result.funding.allocations.length; i++) {
      final allocation = result.funding.allocations[i];
      final id = '$runId:funding:$i';
      results[id] = {
        'id': id, 'runId': runId, 'kind': 'funding_allocation',
        'fundingEventId': allocation.fundingEventId,
        'asset': allocation.asset,
        'positionOpenEventId': allocation.positionOpenEventId,
        'positionOpenOrderId': allocation.positionOpenOrderId,
        'side': allocation.side.name,
        'quantityWeight': allocation.quantityWeight,
        'amount': allocation.amount,
      };
    }

    for (var i = 0; i < result.funding.unallocated.length; i++) {
      final item = result.funding.unallocated[i];
      final id = '$runId:funding-unallocated:$i';
      results[id] = {
        'id': id, 'runId': runId, 'kind': 'unallocated_funding',
        'fundingEventId': item.event.id, 'symbol': item.event.symbol,
        'asset': item.event.asset,
        'occurredAtUtc': item.event.occurredAtUtc.toIso8601String(),
        'amount': item.event.amount, 'reason': item.reason,
      };
    }

    for (var i = 0; i < result.unsupportedTradeRows.length; i++) {
      final id = '$runId:unsupported:$i';
      results[id] = {
        'id': id, 'runId': runId, 'kind': 'unsupported_trade_row',
        'sourceRecord': result.unsupportedTradeRows[i],
      };
    }

    await database.putBatch({
      StatementDatabaseSchema.calculationRuns: {
        runId: {
          'id': runId, 'source': 'LBank', 'status': 'completed',
          'createdAt': createdAt, 'schemaVersion': 1,
          'executionCount': executions.length,
          'completedTradeCount': completed.length,
          'openPositionCount': positions.length,
          'resultCount': results.length,
          'expectancy': result.performanceMetrics.expectancy,
          'totalGrossPnl': result.performanceMetrics.totalGrossPnl,
          'totalFees': result.performanceMetrics.totalFees,
          'totalFunding': result.performanceMetrics.totalFunding,
          'totalNetPnl': result.performanceMetrics.totalNetPnl,
          'winRate': result.performanceMetrics.winRate,
          'profitFactor': result.performanceMetrics.profitFactor,
          'maxDrawdown': result.performanceMetrics.maxDrawdown,
          'maxDrawdownPercent': result.performanceMetrics.maxDrawdownPercent,
          'maxConsecutiveWins': result.performanceMetrics.maxConsecutiveWins,
          'maxConsecutiveLosses': result.performanceMetrics.maxConsecutiveLosses,
          'returnOnCapitalPercent':
              result.performanceMetrics.returnOnCapitalPercent,
          'capitalBasisStatus': 'not_provided',
        },
      },
      if (executions.isNotEmpty) StatementDatabaseSchema.executions: executions,
      if (positions.isNotEmpty) StatementDatabaseSchema.positions: positions,
      if (completed.isNotEmpty) StatementDatabaseSchema.completedTrades: completed,
      StatementDatabaseSchema.calculationResults: results,
      StatementDatabaseSchema.metrics: {
        '$runId:performance': {
          'id': '$runId:performance', 'runId': runId,
          'kind': 'trading_performance',
          'closedTradeCount': result.performanceMetrics.closedTradeCount,
          'winCount': result.performanceMetrics.winCount,
          'lossCount': result.performanceMetrics.lossCount,
          'breakEvenCount': result.performanceMetrics.breakEvenCount,
          'winRate': result.performanceMetrics.winRate,
          'profitFactor': result.performanceMetrics.profitFactor,
          'expectancy': result.performanceMetrics.expectancy,
          'totalGrossPnl': result.performanceMetrics.totalGrossPnl,
          'totalFees': result.performanceMetrics.totalFees,
          'totalFunding': result.performanceMetrics.totalFunding,
          'totalNetPnl': result.performanceMetrics.totalNetPnl,
          'maxDrawdown': result.performanceMetrics.maxDrawdown,
          'maxDrawdownPercent': result.performanceMetrics.maxDrawdownPercent,
          'maxConsecutiveWins': result.performanceMetrics.maxConsecutiveWins,
          'maxConsecutiveLosses': result.performanceMetrics.maxConsecutiveLosses,
          'openPositionCount': result.performanceMetrics.openPositionCount,
          'unmatchedEventCount': result.performanceMetrics.unmatchedEventCount,
          'excludedMissingPnlCount': result.performanceMetrics.excludedMissingPnlCount,
          'returnOnCapitalPercent': result.performanceMetrics.returnOnCapitalPercent,
          'capitalBasisStatus': 'not_provided',
        },
      },
    });
    return runId;
  }

  double? _number(Object? value) {
    if (value is num) return value.toDouble();
    if (value == null) return null;
    return double.tryParse(value.toString().replaceAll(',', '').trim());
  }
}
