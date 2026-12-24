import 'trade_engine_models.dart';

class LBankTradeEventAdapterResult {
  const LBankTradeEventAdapterResult({
    required this.events,
    required this.unsupportedRows,
  });
  final List<TradeExecutionEvent> events;
  final List<Map<String, Object?>> unsupportedRows;
}

class LBankTradeEventAdapter {
  const LBankTradeEventAdapter();

  static const _types = <String, (TradeSide, TradeEventType)>{
    'open long': (TradeSide.long, TradeEventType.open),
    'close long': (TradeSide.long, TradeEventType.close),
    'open short': (TradeSide.short, TradeEventType.open),
    'close short': (TradeSide.short, TradeEventType.close),
    'forced long': (TradeSide.long, TradeEventType.forcedClose),
    'forced short': (TradeSide.short, TradeEventType.forcedClose),
  };

  LBankTradeEventAdapterResult adapt(
    Iterable<Map<String, Object?>> records,
  ) {
    final events = <TradeExecutionEvent>[];
    final unsupported = <Map<String, Object?>>[];

    for (final record in records) {
      final normalized = _map(record['normalized']);
      if (normalized == null) {
        unsupported.add(record);
        continue;
      }
      final label = (normalized['type'] ?? '').toString().trim().toLowerCase();
      final mapping = _types[label];
      final time = DateTime.tryParse((normalized['timeUtc'] ?? '').toString());
      final symbol = (normalized['symbol'] ?? '').toString().trim();
      final orderId = (normalized['orderId'] ?? '').toString().trim();
      final marginMode = (normalized['marginMode'] ?? '').toString().trim();
      final quantity = _number(normalized['filledVolumeCoins']);
      final price = _number(normalized['price']);
      if (mapping == null || time == null || symbol.isEmpty ||
          orderId.isEmpty || quantity == null || quantity <= 0) {
        unsupported.add(record);
        continue;
      }
      final (side, eventType) = mapping;
      events.add(TradeExecutionEvent(
        id: (record['id'] ?? orderId).toString(),
        orderId: orderId,
        key: PositionKey(
          symbol: symbol,
          side: side,
          marginMode: marginMode,
        ),
        type: eventType,
        occurredAtUtc: time.toUtc(),
        quantity: quantity,
        price: price,
        fee: _number(normalized['fee']),
        realizedPnl: _number(normalized['realizedPnl']),
        sourceSheet: (record['sheet'] ?? '').toString(),
        sourceRowNumber: _number(record['rowNumber'])?.toInt() ?? 0,
      ));
    }

    return LBankTradeEventAdapterResult(
      events: List.unmodifiable(events),
      unsupportedRows: List.unmodifiable(unsupported),
    );
  }

  Map<String, Object?>? _map(Object? value) {
    if (value is! Map) return null;
    return value.map((key, value) => MapEntry(key.toString(), value));
  }

  double? _number(Object? value) {
    if (value is num) return value.toDouble();
    if (value == null) return null;
    return double.tryParse(value.toString().replaceAll(',', '').trim());
  }
}
