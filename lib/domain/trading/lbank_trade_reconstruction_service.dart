import '../storage/local_database.dart';
import '../../core/storage/database_schema.dart';
import 'fifo_trade_engine.dart';
import 'funding_allocation.dart';
import 'lbank_trade_event_adapter.dart';
import 'trade_engine_models.dart';

class LBankTradeReconstructionResult {
  const LBankTradeReconstructionResult({
    required this.trades,
    required this.funding,
    required this.unsupportedTradeRows,
    required this.ignoredFinancialRows,
  });
  final TradeEngineResult trades;
  final FundingAllocationResult funding;
  final List<Map<String, Object?>> unsupportedTradeRows;
  final int ignoredFinancialRows;
}

class LBankTradeReconstructionService {
  LBankTradeReconstructionService(
    this._database, {
    LBankTradeEventAdapter tradeAdapter = const LBankTradeEventAdapter(),
    FifoTradeEngine engine = const FifoTradeEngine(),
    FundingAllocator fundingAllocator = const FundingAllocator(),
  }) : _tradeAdapter = tradeAdapter,
       _engine = engine,
       _fundingAllocator = fundingAllocator;

  final LocalDatabase _database;
  final LBankTradeEventAdapter _tradeAdapter;
  final FifoTradeEngine _engine;
  final FundingAllocator _fundingAllocator;

  Future<LBankTradeReconstructionResult> reconstruct() async {
    final rawTrades = await _database.getAll(
      store: StatementDatabaseSchema.rawTransactions,
    );
    final rawFinancial = await _database.getAll(
      store: StatementDatabaseSchema.rawFinancialRecords,
    );

    final adapted = _tradeAdapter.adapt(rawTrades);
    final trades = _engine.process(adapted.events);
    final fundingEvents = <FundingEvent>[];
    var ignoredFinancialRows = 0;

    for (final record in rawFinancial) {
      final normalized = record['normalized'];
      if (normalized is! Map) {
        ignoredFinancialRows++;
        continue;
      }
      final type = (normalized['fundingType'] ?? '').toString().trim().toLowerCase();
      if (type != 'funding fee') {
        ignoredFinancialRows++;
        continue;
      }
      final time = DateTime.tryParse((normalized['timeUtc'] ?? '').toString());
      final amount = _number(normalized['amount']);
      final symbol = (normalized['symbol'] ?? '').toString().trim();
      final asset = (normalized['asset'] ?? '').toString().trim();
      if (time == null || amount == null || symbol.isEmpty || asset.isEmpty) {
        ignoredFinancialRows++;
        continue;
      }
      fundingEvents.add(FundingEvent(
        id: (record['id'] ?? '').toString(),
        symbol: symbol,
        asset: asset,
        occurredAtUtc: time.toUtc(),
        amount: amount,
      ));
    }

    final funding = _fundingAllocator.allocate(
      fundingEvents: fundingEvents,
      trades: trades,
    );
    return LBankTradeReconstructionResult(
      trades: trades,
      funding: funding,
      unsupportedTradeRows: adapted.unsupportedRows,
      ignoredFinancialRows: ignoredFinancialRows,
    );
  }

  double? _number(Object? value) {
    if (value is num) return value.toDouble();
    if (value == null) return null;
    return double.tryParse(value.toString().replaceAll(',', '').trim());
  }
}
