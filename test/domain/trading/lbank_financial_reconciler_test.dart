import 'package:flutter_test/flutter_test.dart';
import 'package:statement/domain/trading/funding_allocation.dart';
import 'package:statement/domain/trading/lbank_financial_reconciler.dart';
import 'package:statement/domain/trading/trade_engine_models.dart';

void main() {
  const reconciler = LBankFinancialReconciler();

  test('matches exchange realized PnL against independent gross price calculation', () {
    final open = TradeExecutionEvent(
      id: 'open', orderId: 'o1',
      key: const PositionKey(symbol: 'BTCUSDT', side: TradeSide.long, marginMode: 'Cross'),
      type: TradeEventType.open, occurredAtUtc: DateTime.utc(2026, 12, 1),
      quantity: 2, price: 100, fee: -0.2,
    );
    final close = TradeExecutionEvent(
      id: 'close', orderId: 'c1', key: open.key,
      type: TradeEventType.close, occurredAtUtc: DateTime.utc(2026, 12, 2),
      quantity: 1, price: 110, fee: -0.1, realizedPnl: 10,
    );
    const trades = TradeEngineResult(
      closedAllocations: [
        ClosedTradeAllocation(
          positionKey: PositionKey(symbol: 'BTCUSDT', side: TradeSide.long, marginMode: 'Cross'),
          openEventId: 'open', openOrderId: 'o1', closeEventId: 'close',
          closeOrderId: 'c1', openedAtUtc: DateTime.utc(2026, 12, 1),
          closedAtUtc: DateTime.utc(2026, 12, 2), quantity: 1,
          entryPrice: 100, exitPrice: 110, realizedPnl: 10,
          openFee: -0.1, closeFee: -0.1, forced: false,
        ),
      ],
      openPositions: [
        OpenPositionLot(
          positionKey: PositionKey(symbol: 'BTCUSDT', side: TradeSide.long, marginMode: 'Cross'),
          openEventId: 'open', openOrderId: 'o1',
          openedAtUtc: DateTime.utc(2026, 12, 1), remainingQuantity: 1,
          entryPrice: 100, remainingOpenFee: -0.1,
        ),
      ],
      unmatchedEvents: [],
    );
    final result = reconciler.reconcile(
      events: [open, close], trades: trades,
      fundingEvents: [], funding: const FundingAllocationResult(allocations: [], unallocated: []),
    );
    expect(result.pnlMatchedCount, 1);
    expect(result.pnlMismatchCount, 0);
    expect(result.sourceFeeTotal, close.fee! + open.fee!);
    expect(result.allocatedFeeTotal, close.fee! + open.fee!);
    expect(result.unallocatedFeeDifference.abs(), lessThan(1e-8));
  });

  test('flags PnL mismatch and conserves allocated plus unallocated funding', () {
    final key = const PositionKey(symbol: 'ETHUSDT', side: TradeSide.short, marginMode: 'Cross');
    final open = TradeExecutionEvent(
      id: 'open-s', orderId: 'os', key: key, type: TradeEventType.open,
      occurredAtUtc: DateTime.utc(2026, 12, 1), quantity: 1, price: 100,
    );
    final close = TradeExecutionEvent(
      id: 'close-s', orderId: 'cs', key: key, type: TradeEventType.close,
      occurredAtUtc: DateTime.utc(2026, 12, 2), quantity: 1, price: 90,
      realizedPnl: 8,
    );
    final fundingEvent = FundingEvent(
      id: 'fund-1', symbol: 'ETHUSDT', asset: 'USDT',
      occurredAtUtc: DateTime.utc(2026, 12, 1, 12), amount: -2,
    );
    const trades = TradeEngineResult(
      closedAllocations: [
        ClosedTradeAllocation(
          positionKey: PositionKey(symbol: 'ETHUSDT', side: TradeSide.short, marginMode: 'Cross'),
          openEventId: 'open-s', openOrderId: 'os', closeEventId: 'close-s',
          closeOrderId: 'cs', openedAtUtc: DateTime.utc(2026, 12, 1),
          closedAtUtc: DateTime.utc(2026, 12, 2), quantity: 1,
          entryPrice: 100, exitPrice: 90, realizedPnl: 8,
          openFee: null, closeFee: null, forced: false,
        ),
      ],
      openPositions: [],
      unmatchedEvents: [],
    );
    const funding = FundingAllocationResult(
      allocations: [
        FundingAllocation(
          fundingEventId: 'fund-1', asset: 'USDT',
          positionOpenEventId: 'open-s', positionOpenOrderId: 'os',
          side: TradeSide.short, quantityWeight: 1, amount: -1.5,
        ),
      ],
      unallocated: [
        UnallocatedFundingEvent(
          event: FundingEvent(
            id: 'fund-1', symbol: 'ETHUSDT', asset: 'USDT',
            occurredAtUtc: DateTime.utc(2026, 12, 1, 12), amount: -2,
          ),
          reason: 'partially unresolved',
        ),
      ],
    );
    final result = reconciler.reconcile(
      events: [open, close], trades: trades,
      fundingEvents: [fundingEvent], funding: funding,
    );
    expect(result.pnlMismatchCount, 1);
    expect(result.fundingConservationDifference, close.realizedPnl! * 0 + 0.5);
  });
}
