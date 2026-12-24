import 'package:flutter_test/flutter_test.dart';
import 'package:statement/domain/trading/fifo_trade_engine.dart';
import 'package:statement/domain/trading/trade_engine_models.dart';

void main() {
  const engine = FifoTradeEngine();
  final key = PositionKey(
    symbol: 'BTCUSDT', side: TradeSide.long, marginMode: 'Cross',
  );
  final t0 = DateTime.utc(2026, 12, 1, 10);
  TradeExecutionEvent event({
    required String id,
    required String order,
    required TradeEventType type,
    required int minute,
    required double quantity,
    double? price,
    double? fee,
    double? pnl,
    PositionKey? position,
  }) => TradeExecutionEvent(
    id: id, orderId: order, key: position ?? key, type: type,
    occurredAtUtc: t0.add(Duration(minutes: minute)),
    quantity: quantity, price: price, fee: fee, realizedPnl: pnl,
  );

  test('matches closes against opening lots in FIFO order', () {
    final result = engine.process([
      event(id:'o1',order:'O1',type:TradeEventType.open,minute:0,quantity:100,price:10,fee:-1),
      event(id:'o2',order:'O2',type:TradeEventType.open,minute:1,quantity:50,price:11,fee:-1),
      event(id:'c1',order:'C1',type:TradeEventType.close,minute:2,quantity:120,price:12,fee:-2,pnl:24),
    ]);
    expect(result.closedAllocations, hasLength(2));
    expect(result.closedAllocations[0].openOrderId, 'O1');
    expect(result.closedAllocations[0].quantity, 100);
    expect(result.closedAllocations[1].openOrderId, 'O2');
    expect(result.closedAllocations[1].quantity, 20);
    expect(result.openPositions.single.remainingQuantity, 30);
  });

  test('keeps long and short queues independent', () {
    final shortKey = PositionKey(
      symbol:'BTCUSDT',side:TradeSide.short,marginMode:'Cross',
    );
    final result = engine.process([
      event(id:'long-open',order:'L1',type:TradeEventType.open,minute:0,quantity:1,price:100),
      event(id:'short-close',order:'S-C',type:TradeEventType.close,minute:1,quantity:1,price:90,position:shortKey),
    ]);
    expect(result.closedAllocations, isEmpty);
    expect(result.unmatchedEvents, hasLength(1));
    expect(result.openPositions.single.remainingQuantity, 1);
  });

  test('preserves partial open lot after multiple partial closes', () {
    final result = engine.process([
      event(id:'o1',order:'O1',type:TradeEventType.open,minute:0,quantity:10,price:100,fee:-1),
      event(id:'c1',order:'C1',type:TradeEventType.close,minute:1,quantity:3,price:110,fee:-.3,pnl:30),
      event(id:'c2',order:'C2',type:TradeEventType.close,minute:2,quantity:2,price:120,fee:-.2,pnl:40),
    ]);
    expect(result.closedAllocations, hasLength(2));
    expect(result.openPositions.single.remainingQuantity, 5);
    expect(result.openPositions.single.remainingOpenFee, closeTo(-.5, 1e-9));
  });

  test('reports unmatched excess close quantity', () {
    final result = engine.process([
      event(id:'o1',order:'O1',type:TradeEventType.open,minute:0,quantity:2,price:100),
      event(id:'c1',order:'C1',type:TradeEventType.close,minute:1,quantity:3,price:110,pnl:30),
    ]);
    expect(result.closedAllocations.single.quantity, 2);
    expect(result.unmatchedEvents.single.unmatchedQuantity, 1);
  });

  test('matches same side only for a matching margin mode and symbol', () {
    final isolated = PositionKey(
      symbol:'BTCUSDT',side:TradeSide.long,marginMode:'Isolated',
    );
    final result = engine.process([
      event(id:'o1',order:'O1',type:TradeEventType.open,minute:0,quantity:1,price:100),
      event(id:'c1',order:'C1',type:TradeEventType.close,minute:1,quantity:1,price:110,position:isolated),
    ]);
    expect(result.closedAllocations, isEmpty);
    expect(result.unmatchedEvents, hasLength(1));
  });
}
