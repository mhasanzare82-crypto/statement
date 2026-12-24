import 'package:flutter_test/flutter_test.dart';
import 'package:statement/domain/trading/lbank_trade_event_adapter.dart';
import 'package:statement/domain/trading/trade_engine_models.dart';

void main() {
  const adapter = LBankTradeEventAdapter();

  test('maps observed LBank trade type labels to typed events', () {
    final records = [
      for (final entry in [
        ('Open Long', TradeSide.long, TradeEventType.open),
        ('Close Long', TradeSide.long, TradeEventType.close),
        ('Open Short', TradeSide.short, TradeEventType.open),
        ('Close Short', TradeSide.short, TradeEventType.close),
        ('Forced Long', TradeSide.long, TradeEventType.forcedClose),
        ('Forced Short', TradeSide.short, TradeEventType.forcedClose),
      ])
        {
          'id': entry.$1,
          'orderId': entry.$1,
          'sheet': 'TransactionHistory-1',
          'rowNumber': 2,
          'normalized': {
            'timeUtc': '2026-12-01T10:00:00.000Z',
            'symbol': 'BTCUSDT',
            'type': entry.$1,
            'marginMode': 'Cross',
            'price': 100.0,
            'filledVolumeCoins': 1.0,
            'fee': -0.01,
            'realizedPnl': 0.0,
            'orderId': entry.$1,
          },
        },
    ];

    final result = adapter.adapt(records);
    expect(result.events, hasLength(6));
    expect(result.unsupportedRows, isEmpty);
    expect(result.events[0].key.side, TradeSide.long);
    expect(result.events[5].type, TradeEventType.forcedClose);
  });
}
