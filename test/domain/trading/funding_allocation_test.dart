import 'package:flutter_test/flutter_test.dart';
import 'package:statement/domain/trading/funding_allocation.dart';
import 'package:statement/domain/trading/trade_engine_models.dart';

void main() {
  const allocator = FundingAllocator();

  test('allocates funding only to exposure open at the funding timestamp', () {
    final key = PositionKey(
      symbol: 'BTCUSDT', side: TradeSide.long, marginMode: 'Cross',
    );
    final opened = DateTime.utc(2026, 12, 1, 8);
    final fundingAt = DateTime.utc(2026, 12, 1, 10);
    final closed = DateTime.utc(2026, 12, 1, 12);
    final trades = TradeEngineResult(
      closedAllocations: [
        ClosedTradeAllocation(
          positionKey: key, openEventId: 'o1', openOrderId: 'O1',
          closeEventId: 'c1', closeOrderId: 'C1',
          openedAtUtc: opened, closedAtUtc: closed, quantity: 2,
          entryPrice: 100, exitPrice: 110, realizedPnl: 20,
          openFee: null, closeFee: null, forced: false,
        ),
      ],
      openPositions: [
        OpenPositionLot(
          positionKey: key, openEventId: 'o2', openOrderId: 'O2',
          openedAtUtc: opened, remainingQuantity: 1,
          entryPrice: 100, remainingOpenFee: null,
        ),
      ],
      unmatchedEvents: const [],
    );
    final result = allocator.allocate(
      trades: trades,
      fundingEvents: [
        FundingEvent(
          id: 'f1', symbol: 'BTCUSDT', asset: 'USDT',
          occurredAtUtc: fundingAt, amount: -3,
        ),
      ],
    );
    expect(result.allocations, hasLength(2));
    expect(result.allocations[0].amount, closeTo(-2, 1e-9));
    expect(result.allocations[1].amount, closeTo(-1, 1e-9));
  });

  test('does not allocate a funding record when no position was open', () {
    final result = allocator.allocate(
      trades: const TradeEngineResult(
        closedAllocations: [], openPositions: [], unmatchedEvents: [],
      ),
      fundingEvents: [
        FundingEvent(
          id: 'f1', symbol: 'BTCUSDT', asset: 'USDT',
          occurredAtUtc: DateTime.utc(2026, 12, 1), amount: 1,
        ),
      ],
    );
    expect(result.allocations, isEmpty);
    expect(result.unallocated, hasLength(1));
  });
}
