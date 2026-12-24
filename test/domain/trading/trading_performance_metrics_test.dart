import 'package:flutter_test/flutter_test.dart';
import 'package:statement/domain/trading/funding_allocation.dart';
import 'package:statement/domain/trading/trade_engine_models.dart';
import 'package:statement/domain/trading/trading_performance_metrics.dart';

void main() {
  PositionKey key = const PositionKey(
    symbol: 'BTCUSDT', side: TradeSide.long, marginMode: 'Cross',
  );

  ClosedTradeAllocation trade({
    required String id,
    required DateTime closed,
    required double pnl,
    double fee = 0,
    String openId = 'open',
  }) => ClosedTradeAllocation(
    positionKey: key,
    openEventId: openId,
    openOrderId: 'open-order',
    closeEventId: id,
    closeOrderId: 'close-$id',
    openedAtUtc: closed.subtract(const Duration(hours: 1)),
    closedAtUtc: closed,
    quantity: 1,
    entryPrice: 100,
    exitPrice: 100,
    realizedPnl: pnl,
    openFee: fee,
    closeFee: 0,
    forced: false,
  );

  test('calculates win rate, profit factor, net PnL and drawdown', () {
    final trades = TradeEngineResult(
      closedAllocations: [
        trade(id: '1', closed: DateTime.utc(2026, 1, 1), pnl: 100, fee: -2),
        trade(id: '2', closed: DateTime.utc(2026, 1, 2), pnl: -50, fee: -2),
        trade(id: '3', closed: DateTime.utc(2026, 1, 3), pnl: 0),
      ],
      openPositions: [],
      unmatchedEvents: [],
    );
    final result = const TradingPerformanceMetricsCalculator().calculate(
      trades: trades,
      funding: const FundingAllocationResult(allocations: [], unallocated: []),
    );

    expect(result.closedTradeCount, 3);
    expect(result.winCount, 1);
    expect(result.lossCount, 1);
    expect(result.breakEvenCount, 1);
    expect(result.winRate, closeTo(100 / 3, 1e-8));
    expect(result.profitFactor, closeTo(98 / 52, 1e-8));
    expect(result.totalNetPnl, 46);
    expect(result.maxDrawdown, 52);
    expect(result.maxDrawdownPercent, closeTo(52 / 98 * 100, 1e-8));
  });

  test('keeps missing exchange PnL out of metrics and allocates funding by opening lot', () {
    final trades = TradeEngineResult(
      closedAllocations: [
        trade(id: '1', closed: DateTime.utc(2026, 1, 1), pnl: 10, openId: 'open-a'),
        trade(id: '2', closed: DateTime.utc(2026, 1, 2), pnl: 99).copyWithDummy(),
      ],
      openPositions: [],
      unmatchedEvents: [],
    );
    final funding = FundingAllocationResult(
      allocations: [
        FundingAllocation(
          fundingEventId: 'f1', asset: 'USDT',
          positionOpenEventId: 'open-a', positionOpenOrderId: 'open-order',
          side: TradeSide.long, quantityWeight: 1, amount: -1,
        ),
      ],
      unallocated: [],
    );
    final result = const TradingPerformanceMetricsCalculator().calculate(
      trades: trades, funding: funding,
    );
    expect(result.totalNetPnl, 9);
    expect(result.totalFunding, -1);
  });

  test('keeps profit factor finite when there are no losing trades', () {
    final trades = TradeEngineResult(
      closedAllocations: [
        trade(id: '1', closed: DateTime.utc(2026, 1, 1), pnl: 10),
      ],
      openPositions: [],
      unmatchedEvents: [],
    );
    final result = const TradingPerformanceMetricsCalculator().calculate(
      trades: trades,
      funding: const FundingAllocationResult(allocations: [], unallocated: []),
    );

    expect(result.profitFactor, isNull);
    expect(result.totalNetPnl, 10);
  });

  test('returns null ratios when no completed trades exist', () {
    final result = const TradingPerformanceMetricsCalculator().calculate(
      trades: const TradeEngineResult(
        closedAllocations: [], openPositions: [], unmatchedEvents: [],
      ),
      funding: const FundingAllocationResult(allocations: [], unallocated: []),
    );
    expect(result.winRate, isNull);
    expect(result.profitFactor, isNull);
    expect(result.averageNetPnl, isNull);
  });
}

extension on ClosedTradeAllocation {
  ClosedTradeAllocation copyWithDummy() => ClosedTradeAllocation(
    positionKey: positionKey, openEventId: openEventId,
    openOrderId: openOrderId, closeEventId: closeEventId,
    closeOrderId: closeOrderId, openedAtUtc: openedAtUtc,
    closedAtUtc: closedAtUtc, quantity: quantity, entryPrice: entryPrice,
    exitPrice: exitPrice, realizedPnl: null, openFee: openFee,
    closeFee: closeFee, forced: forced,
  );
}
