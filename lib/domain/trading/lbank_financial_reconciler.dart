import 'funding_allocation.dart';
import 'trade_engine_models.dart';

enum ReconciliationStatus { matched, mismatch, unverifiable, incomplete }

class PnlReconciliationItem {
  const PnlReconciliationItem({
    required this.openEventId,
    required this.closeEventId,
    required this.symbol,
    required this.side,
    required this.quantity,
    required this.exchangeRealizedPnl,
    required this.independentGrossPnl,
    required this.difference,
    required this.status,
  });

  final String openEventId;
  final String closeEventId;
  final String symbol;
  final TradeSide side;
  final double quantity;
  final double? exchangeRealizedPnl;
  final double independentGrossPnl;
  final double? difference;
  final ReconciliationStatus status;
}

class FinancialReconciliationResult {
  const FinancialReconciliationResult({
    required this.pnlItems,
    required this.pnlMatchedCount,
    required this.pnlMismatchCount,
    required this.pnlUnverifiableCount,
    required this.sourceFeeTotal,
    required this.allocatedFeeTotal,
    required this.unallocatedFeeDifference,
    required this.fundingSourceTotal,
    required this.fundingAllocatedTotal,
    required this.fundingUnallocatedTotal,
    required this.fundingConservationDifference,
    required this.hasUnmatchedTradeEvents,
  });

  final List<PnlReconciliationItem> pnlItems;
  final int pnlMatchedCount;
  final int pnlMismatchCount;
  final int pnlUnverifiableCount;
  final double sourceFeeTotal;
  final double allocatedFeeTotal;
  final double unallocatedFeeDifference;
  final double fundingSourceTotal;
  final double fundingAllocatedTotal;
  final double fundingUnallocatedTotal;
  final double fundingConservationDifference;
  final bool hasUnmatchedTradeEvents;

  bool get pnlFullyMatched =>
      pnlMismatchCount == 0 && pnlUnverifiableCount == 0;
  bool get feesFullyAllocated =>
      unallocatedFeeDifference.abs() <= 1e-8 && !hasUnmatchedTradeEvents;
  bool get fundingConserved =>
      fundingConservationDifference.abs() <= 1e-8;
}

class LBankFinancialReconciler {
  const LBankFinancialReconciler({this.tolerance = 1e-8});
  final double tolerance;

  FinancialReconciliationResult reconcile({
    required Iterable<TradeExecutionEvent> events,
    required TradeEngineResult trades,
    required Iterable<FundingEvent> fundingEvents,
    required FundingAllocationResult funding,
  }) {
    final eventById = {for (final event in events) event.id: event};
    final pnlItems = <PnlReconciliationItem>[];
    var matched = 0;
    var mismatch = 0;
    var unverifiable = 0;

    for (final trade in trades.closedAllocations) {
      final closeEvent = eventById[trade.closeEventId];
      final exchangePnl = trade.realizedPnl;
      final grossPnl = (trade.exitPrice - trade.entryPrice) *
          trade.quantity *
          (trade.positionKey.side == TradeSide.long ? 1 : -1);
      final difference = exchangePnl == null ? null : grossPnl - exchangePnl;
      final status = exchangePnl == null
          ? ReconciliationStatus.unverifiable
          : difference!.abs() <= tolerance
              ? ReconciliationStatus.matched
              : ReconciliationStatus.mismatch;
      if (status == ReconciliationStatus.matched) matched++;
      if (status == ReconciliationStatus.mismatch) mismatch++;
      if (status == ReconciliationStatus.unverifiable) unverifiable++;
      pnlItems.add(PnlReconciliationItem(
        openEventId: trade.openEventId,
        closeEventId: trade.closeEventId,
        symbol: trade.positionKey.symbol,
        side: trade.positionKey.side,
        quantity: trade.quantity,
        exchangeRealizedPnl: exchangePnl,
        independentGrossPnl: grossPnl,
        difference: difference,
        status: status,
      ));
    }

    final sourceFeeTotal = events.fold<double>(
      0, (sum, event) => sum + (event.fee ?? 0),
    );
    final closedFeeTotal = trades.closedAllocations.fold<double>(
      0, (sum, trade) => sum + (trade.openFee ?? 0) + (trade.closeFee ?? 0),
    );
    final remainingOpenFeeTotal = trades.openPositions.fold<double>(
      0, (sum, position) => sum + (position.remainingOpenFee ?? 0),
    );
    final allocatedFeeTotal = closedFeeTotal + remainingOpenFeeTotal;

    final sourceFundingById = <String, double>{
      for (final event in fundingEvents) event.id: event.amount,
    };
    final allocatedFundingById = <String, double>{};
    for (final allocation in funding.allocations) {
      allocatedFundingById.update(
        allocation.fundingEventId,
        (value) => value + allocation.amount,
        ifAbsent: () => allocation.amount,
      );
    }
    final unallocatedFundingById = <String, double>{
      for (final item in funding.unallocated) item.event.id: item.event.amount,
    };
    var fundingSourceTotal = 0.0;
    var fundingAllocatedTotal = 0.0;
    var fundingUnallocatedTotal = 0.0;
    var fundingConservationDifference = 0.0;
    for (final entry in sourceFundingById.entries) {
      final allocated = allocatedFundingById[entry.key] ?? 0;
      final unallocated = unallocatedFundingById[entry.key] ?? 0;
      fundingSourceTotal += entry.value;
      fundingAllocatedTotal += allocated;
      fundingUnallocatedTotal += unallocated;
      fundingConservationDifference += entry.value - allocated - unallocated;
    }

    return FinancialReconciliationResult(
      pnlItems: List.unmodifiable(pnlItems),
      pnlMatchedCount: matched,
      pnlMismatchCount: mismatch,
      pnlUnverifiableCount: unverifiable,
      sourceFeeTotal: sourceFeeTotal,
      allocatedFeeTotal: allocatedFeeTotal,
      unallocatedFeeDifference: sourceFeeTotal - allocatedFeeTotal,
      fundingSourceTotal: fundingSourceTotal,
      fundingAllocatedTotal: fundingAllocatedTotal,
      fundingUnallocatedTotal: fundingUnallocatedTotal,
      fundingConservationDifference: fundingConservationDifference,
      hasUnmatchedTradeEvents: trades.unmatchedEvents.isNotEmpty,
    );
  }
}
