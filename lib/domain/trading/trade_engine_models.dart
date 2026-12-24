enum TradeSide { long, short }
enum TradeEventType { open, close, forcedClose }

class PositionKey {
  const PositionKey({
    required this.symbol,
    required this.side,
    required this.marginMode,
    this.positionId = '',
  });

  final String symbol;
  final TradeSide side;
  final String marginMode;
  final String positionId;

  @override
  bool operator ==(Object other) =>
      other is PositionKey &&
      other.symbol == symbol &&
      other.side == side &&
      other.marginMode == marginMode &&
      other.positionId == positionId;

  @override
  int get hashCode => Object.hash(symbol, side, marginMode, positionId);
}

class TradeExecutionEvent {
  const TradeExecutionEvent({
    required this.id,
    required this.orderId,
    required this.key,
    required this.type,
    required this.occurredAtUtc,
    required this.quantity,
    this.price,
    this.fee,
    this.realizedPnl,
    this.sourceSheet = '',
    this.sourceRowNumber = 0,
  });

  final String id;
  final String orderId;
  final PositionKey key;
  final TradeEventType type;
  final DateTime occurredAtUtc;
  final double quantity;
  final double? price;
  /// Signed source amount. The engine does not change the sign convention.
  final double? fee;
  /// LBank-reported realized P&L. Used as the reporting authority.
  final double? realizedPnl;
  final String sourceSheet;
  final int sourceRowNumber;
}

class ClosedTradeAllocation {
  const ClosedTradeAllocation({
    required this.positionKey,
    required this.openEventId,
    required this.openOrderId,
    required this.closeEventId,
    required this.closeOrderId,
    required this.openedAtUtc,
    required this.closedAtUtc,
    required this.quantity,
    required this.entryPrice,
    required this.exitPrice,
    required this.realizedPnl,
    required this.openFee,
    required this.closeFee,
    required this.forced,
  });

  final PositionKey positionKey;
  final String openEventId;
  final String openOrderId;
  final String closeEventId;
  final String closeOrderId;
  final DateTime openedAtUtc;
  final DateTime closedAtUtc;
  final double quantity;
  final double entryPrice;
  final double exitPrice;
  final double? realizedPnl;
  final double? openFee;
  final double? closeFee;
  final bool forced;
}

class OpenPositionLot {
  const OpenPositionLot({
    required this.positionKey,
    required this.openEventId,
    required this.openOrderId,
    required this.openedAtUtc,
    required this.remainingQuantity,
    required this.entryPrice,
    required this.remainingOpenFee,
  });

  final PositionKey positionKey;
  final String openEventId;
  final String openOrderId;
  final DateTime openedAtUtc;
  final double remainingQuantity;
  final double entryPrice;
  final double? remainingOpenFee;
}

class UnmatchedTradeEvent {
  const UnmatchedTradeEvent({
    required this.event,
    required this.reason,
    this.unmatchedQuantity,
  });

  final TradeExecutionEvent event;
  final String reason;
  final double? unmatchedQuantity;
}

class TradeEngineResult {
  const TradeEngineResult({
    required this.closedAllocations,
    required this.openPositions,
    required this.unmatchedEvents,
  });

  final List<ClosedTradeAllocation> closedAllocations;
  final List<OpenPositionLot> openPositions;
  final List<UnmatchedTradeEvent> unmatchedEvents;
}
