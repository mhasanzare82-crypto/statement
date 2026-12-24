import 'trade_engine_models.dart';

class FundingEvent {
  const FundingEvent({
    required this.id,
    required this.symbol,
    required this.asset,
    required this.occurredAtUtc,
    required this.amount,
  });
  final String id;
  final String symbol;
  final String asset;
  final DateTime occurredAtUtc;
  /// Signed source amount, retained without sign conversion.
  final double amount;
}

class FundingAllocation {
  const FundingAllocation({
    required this.fundingEventId,
    required this.asset,
    required this.positionOpenEventId,
    required this.positionOpenOrderId,
    required this.side,
    required this.quantityWeight,
    required this.amount,
  });
  final String fundingEventId;
  final String asset;
  final String positionOpenEventId;
  final String positionOpenOrderId;
  final TradeSide side;
  final double quantityWeight;
  final double amount;
}

class UnallocatedFundingEvent {
  const UnallocatedFundingEvent({
    required this.event,
    required this.reason,
  });
  final FundingEvent event;
  final String reason;
}

class FundingAllocationResult {
  const FundingAllocationResult({
    required this.allocations,
    required this.unallocated,
  });
  final List<FundingAllocation> allocations;
  final List<UnallocatedFundingEvent> unallocated;
}

/// Allocates a symbol-level funding row only to exposure that existed at the
/// funding timestamp. Quantity is the allocation weight; the exposure interval
/// (openedAt <= fundingAt < closedAt) determines eligibility.
class FundingAllocator {
  const FundingAllocator({this.quantityEpsilon = 1e-10});
  final double quantityEpsilon;

  FundingAllocationResult allocate({
    required Iterable<FundingEvent> fundingEvents,
    required TradeEngineResult trades,
  }) {
    final allocations = <FundingAllocation>[];
    final unallocated = <UnallocatedFundingEvent>[];

    for (final funding in fundingEvents) {
      if (funding.symbol.trim().isEmpty || funding.asset.trim().isEmpty ||
          !funding.amount.isFinite) {
        unallocated.add(UnallocatedFundingEvent(
          event: funding,
          reason: 'نماد، دارایی یا مبلغ Funding معتبر نیست.',
        ));
        continue;
      }

      final exposures = <_Exposure>[];
      for (final closed in trades.closedAllocations) {
        if (closed.positionKey.symbol != funding.symbol ||
            !closed.openedAtUtc.isBefore(funding.occurredAtUtc) &&
                !closed.openedAtUtc.isAtSameMomentAs(funding.occurredAtUtc) ||
            !funding.occurredAtUtc.isBefore(closed.closedAtUtc)) {
          continue;
        }
        exposures.add(_Exposure(
          eventId: closed.openEventId,
          orderId: closed.openOrderId,
          side: closed.positionKey.side,
          quantity: closed.quantity,
        ));
      }
      for (final open in trades.openPositions) {
        if (open.positionKey.symbol != funding.symbol ||
            open.openedAtUtc.isAfter(funding.occurredAtUtc)) {
          continue;
        }
        exposures.add(_Exposure(
          eventId: open.openEventId,
          orderId: open.openOrderId,
          side: open.positionKey.side,
          quantity: open.remainingQuantity,
        ));
      }

      final totalWeight = exposures.fold<double>(
        0, (sum, exposure) => sum + exposure.quantity,
      );
      if (totalWeight <= quantityEpsilon) {
        unallocated.add(UnallocatedFundingEvent(
          event: funding,
          reason: 'در زمان ثبت Funding هیچ موقعیت بازی برای این نماد وجود نداشت.',
        ));
        continue;
      }

      for (final exposure in exposures) {
        allocations.add(FundingAllocation(
          fundingEventId: funding.id,
          asset: funding.asset,
          positionOpenEventId: exposure.eventId,
          positionOpenOrderId: exposure.orderId,
          side: exposure.side,
          quantityWeight: exposure.quantity,
          amount: funding.amount * exposure.quantity / totalWeight,
        ));
      }
    }

    return FundingAllocationResult(
      allocations: List.unmodifiable(allocations),
      unallocated: List.unmodifiable(unallocated),
    );
  }
}

class _Exposure {
  const _Exposure({
    required this.eventId,
    required this.orderId,
    required this.side,
    required this.quantity,
  });
  final String eventId;
  final String orderId;
  final TradeSide side;
  final double quantity;
}
