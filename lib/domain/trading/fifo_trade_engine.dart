import 'trade_engine_models.dart';

/// Deterministic FIFO matcher. It deliberately consumes already-normalized
/// events; exchange-specific labels are mapped by a separate adapter.
class FifoTradeEngine {
  const FifoTradeEngine({this.quantityEpsilon = 1e-10});

  final double quantityEpsilon;

  TradeEngineResult process(Iterable<TradeExecutionEvent> sourceEvents) {
    final events = sourceEvents.toList()
      ..sort((a, b) {
        final timeOrder = a.occurredAtUtc.compareTo(b.occurredAtUtc);
        if (timeOrder != 0) return timeOrder;
        final rowOrder = a.sourceRowNumber.compareTo(b.sourceRowNumber);
        if (rowOrder != 0) return rowOrder;
        return a.id.compareTo(b.id);
      });

    final queues = <PositionKey, List<_OpenLot>>{};
    final closed = <ClosedTradeAllocation>[];
    final unmatched = <UnmatchedTradeEvent>[];

    for (final event in events) {
      if (event.quantity <= quantityEpsilon ||
          !event.quantity.isFinite ||
          (event.type != TradeEventType.open &&
              (event.price == null || !event.price!.isFinite))) {
        unmatched.add(UnmatchedTradeEvent(
          event: event,
          reason: 'حجم یا قیمت رویداد معتبر نیست.',
          unmatchedQuantity: event.quantity,
        ));
        continue;
      }

      if (event.type == TradeEventType.open) {
        if (event.price == null || !event.price!.isFinite) {
          unmatched.add(UnmatchedTradeEvent(
            event: event,
            reason: 'قیمت ورود معتبر نیست.',
            unmatchedQuantity: event.quantity,
          ));
          continue;
        }
        queues.putIfAbsent(event.key, () => <_OpenLot>[]).add(
          _OpenLot(event),
        );
        continue;
      }

      final queue = queues[event.key];
      if (queue == null || queue.isEmpty) {
        unmatched.add(UnmatchedTradeEvent(
          event: event,
          reason: 'برای این نماد، سمت و حالت مارجین موقعیت بازی پیدا نشد.',
          unmatchedQuantity: event.quantity,
        ));
        continue;
      }

      var remaining = event.quantity;
      final matchedQuantity = queue.fold<double>(
        0, (sum, lot) => sum + lot.remainingQuantity,
      );
      final quantityToMatch = remaining < matchedQuantity
          ? remaining : matchedQuantity;

      while (remaining > quantityEpsilon && queue.isNotEmpty) {
        final lot = queue.first;
        final allocated = remaining < lot.remainingQuantity
            ? remaining : lot.remainingQuantity;
        final openFee = lot.remainingOpenFee == null
            ? null
            : lot.remainingOpenFee! * allocated / lot.remainingQuantity;
        final closeFee = event.fee == null
            ? null
            : event.fee! * allocated / event.quantity;
        final realized = event.realizedPnl == null
            ? null
            : event.realizedPnl! * allocated / event.quantity;

        closed.add(ClosedTradeAllocation(
          positionKey: event.key,
          openEventId: lot.event.id,
          openOrderId: lot.event.orderId,
          closeEventId: event.id,
          closeOrderId: event.orderId,
          openedAtUtc: lot.event.occurredAtUtc,
          closedAtUtc: event.occurredAtUtc,
          quantity: allocated,
          entryPrice: lot.event.price!,
          exitPrice: event.price!,
          realizedPnl: realized,
          openFee: openFee,
          closeFee: closeFee,
          forced: event.type == TradeEventType.forcedClose,
        ));

        lot.consume(allocated, openFee);
        remaining -= allocated;
        if (lot.remainingQuantity <= quantityEpsilon) {
          queue.removeAt(0);
        }
      }

      if (remaining > quantityEpsilon) {
        unmatched.add(UnmatchedTradeEvent(
          event: event,
          reason: 'حجم خروج از حجم موقعیت باز بیشتر است.',
          unmatchedQuantity: remaining,
        ));
      }
    }

    final openPositions = <OpenPositionLot>[];
    for (final entry in queues.entries) {
      for (final lot in entry.value) {
        if (lot.remainingQuantity > quantityEpsilon) {
          openPositions.add(OpenPositionLot(
            positionKey: entry.key,
            openEventId: lot.event.id,
            openOrderId: lot.event.orderId,
            openedAtUtc: lot.event.occurredAtUtc,
            remainingQuantity: lot.remainingQuantity,
            entryPrice: lot.event.price!,
            remainingOpenFee: lot.remainingOpenFee,
          ));
        }
      }
    }
    openPositions.sort((a, b) => a.openedAtUtc.compareTo(b.openedAtUtc));

    return TradeEngineResult(
      closedAllocations: List.unmodifiable(closed),
      openPositions: List.unmodifiable(openPositions),
      unmatchedEvents: List.unmodifiable(unmatched),
    );
  }
}

class _OpenLot {
  _OpenLot(this.event)
      : remainingQuantity = event.quantity,
        remainingOpenFee = event.fee;

  final TradeExecutionEvent event;
  double remainingQuantity;
  double? remainingOpenFee;

  void consume(double quantity, double? allocatedFee) {
    final oldQuantity = remainingQuantity;
    remainingQuantity -= quantity;
    if (remainingOpenFee != null && allocatedFee != null) {
      remainingOpenFee = remainingOpenFee! - allocatedFee;
    }
    if (remainingQuantity < 0 && remainingQuantity > -1e-9) {
      remainingQuantity = 0;
    }
    if (oldQuantity <= 0) remainingOpenFee = null;
  }
}
