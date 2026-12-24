import 'funding_allocation.dart';
import 'trade_engine_models.dart';

class TradePerformanceMetrics {
  const TradePerformanceMetrics({
    required this.closedTradeCount,
    required this.winCount,
    required this.lossCount,
    required this.breakEvenCount,
    required this.winRate,
    required this.profitFactor,
    required this.totalGrossPnl,
    required this.totalFees,
    required this.totalFunding,
    required this.totalNetPnl,
    required this.averageNetPnl,
    required this.averageWin,
    required this.averageLoss,
    required this.largestWin,
    required this.largestLoss,
    required this.maxDrawdown,
    required this.maxDrawdownPercent,
    required this.maxConsecutiveWins,
    required this.maxConsecutiveLosses,
    required this.openPositionCount,
    required this.unmatchedEventCount,
    required this.excludedMissingPnlCount,
    required this.returnOnCapitalPercent,
  });

  final int closedTradeCount;
  final int winCount;
  final int lossCount;
  final int breakEvenCount;
  final double? winRate;
  /// Null when no losing trades exist because the ratio is unbounded/undefined.\n  final double? profitFactor;
  final double totalGrossPnl;
  final double totalFees;
  final double totalFunding;
  final double totalNetPnl;
  final double? averageNetPnl;
  final double? averageWin;
  final double? averageLoss;
  final double? largestWin;
  final double? largestLoss;
  final double maxDrawdown;
  final double? maxDrawdownPercent;
  final int maxConsecutiveWins;
  final int maxConsecutiveLosses;
  final int openPositionCount;
  final int unmatchedEventCount;
  final int excludedMissingPnlCount;
  /// Net return relative to an explicitly supplied capital basis.
  final double? returnOnCapitalPercent;
  /// Arithmetic expectancy per eligible closed trade.
  double? get expectancy => averageNetPnl;
}

class TradingPerformanceMetricsCalculator {
  const TradingPerformanceMetricsCalculator({this.epsilon = 1e-8});
  final double epsilon;

  TradePerformanceMetrics calculate({
    required TradeEngineResult trades,
    required FundingAllocationResult funding,
    double? initialCapital,
  }) {
    final fundingByOpenEvent = <String, double>{};
    for (final item in funding.allocations) {
      fundingByOpenEvent.update(
        item.positionOpenEventId,
        (value) => value + item.amount,
        ifAbsent: () => item.amount,
      );
    }

    final completed = trades.closedAllocations
        .where((trade) => trade.realizedPnl != null)
        .toList()
      ..sort((a, b) {
        final time = a.closedAtUtc.compareTo(b.closedAtUtc);
        if (time != 0) return time;
        return a.closeEventId.compareTo(b.closeEventId);
      });

    var gross = 0.0;
    var fees = 0.0;
    var fundingTotal = 0.0;
    var wins = 0;
    var losses = 0;
    var breakEven = 0;
    var sumWins = 0.0;
    var sumLosses = 0.0;
    double? largestWin;
    double? largestLoss;
    var currentWinStreak = 0;
    var currentLossStreak = 0;
    var maxWinStreak = 0;
    var maxLossStreak = 0;
    var equity = 0.0;
    var peak = 0.0;
    var maxDrawdown = 0.0;
    double? maxDrawdownPercent;

    for (final trade in completed) {
      final tradeGross = trade.realizedPnl!;
      final tradeFees = (trade.openFee ?? 0) + (trade.closeFee ?? 0);
      final tradeFunding = fundingByOpenEvent[trade.openEventId] ?? 0;
      final net = tradeGross + tradeFees + tradeFunding;

      gross += tradeGross;
      fees += tradeFees;
      fundingTotal += tradeFunding;
      if (net > epsilon) {
        wins++;
        sumWins += net;
        if (largestWin == null || net > largestWin) largestWin = net;
        currentWinStreak++;
        currentLossStreak = 0;
        if (currentWinStreak > maxWinStreak) maxWinStreak = currentWinStreak;
      } else if (net < -epsilon) {
        losses++;
        sumLosses += net;
        if (largestLoss == null || net < largestLoss) largestLoss = net;
        currentLossStreak++;
        currentWinStreak = 0;
        if (currentLossStreak > maxLossStreak) maxLossStreak = currentLossStreak;
      } else {
        breakEven++;
        currentWinStreak = 0;
        currentLossStreak = 0;
      }

      equity += net;
      if (equity > peak) peak = equity;
      final drawdown = peak - equity;
      if (drawdown > maxDrawdown) {
        maxDrawdown = drawdown;
        if (peak > epsilon) maxDrawdownPercent = drawdown / peak * 100;
      }
    }

    final totalNet = gross + fees + fundingTotal;
    final hasLosses = sumLosses.abs() > epsilon;
    final totalProfit = sumWins;
    final totalLoss = sumLosses.abs();

    return TradePerformanceMetrics(
      closedTradeCount: completed.length,
      winCount: wins,
      lossCount: losses,
      breakEvenCount: breakEven,
      winRate: completed.isEmpty ? null : wins / completed.length * 100,
      profitFactor: hasLosses ? totalProfit / totalLoss : null,
      totalGrossPnl: gross,
      totalFees: fees,
      totalFunding: fundingTotal,
      totalNetPnl: totalNet,
      averageNetPnl: completed.isEmpty ? null : totalNet / completed.length,
      averageWin: wins == 0 ? null : sumWins / wins,
      averageLoss: losses == 0 ? null : sumLosses / losses,
      largestWin: largestWin,
      largestLoss: largestLoss,
      maxDrawdown: maxDrawdown,
      maxDrawdownPercent: maxDrawdownPercent,
      maxConsecutiveWins: maxWinStreak,
      maxConsecutiveLosses: maxLossStreak,
      openPositionCount: trades.openPositions.length,
      unmatchedEventCount: trades.unmatchedEvents.length,
      excludedMissingPnlCount:
          trades.closedAllocations.length - completed.length,
      returnOnCapitalPercent: initialCapital == null || initialCapital <= epsilon
          ? null
          : totalNet / initialCapital * 100,
    );
  }
}
