abstract final class StatementDatabaseSchema {
  static const databaseName = 'statement_local';
  static const version = 1;

  static const datasets = 'datasets';
  static const imports = 'imports';
  static const rawTransactions = 'raw_transactions';
  static const rawFinancialRecords = 'raw_financial_records';
  static const executions = 'executions';
  static const positions = 'positions';
  static const completedTrades = 'completed_trades';
  static const formulas = 'formulas';
  static const formulaVersions = 'formula_versions';
  static const metrics = 'metrics';
  static const calculationRuns = 'calculation_runs';
  static const calculationResults = 'calculation_results';
  static const settings = 'settings';

  static const stores = <String>[
    datasets, imports, rawTransactions, rawFinancialRecords, executions,
    positions, completedTrades, formulas, formulaVersions, metrics,
    calculationRuns, calculationResults, settings,
  ];
}
