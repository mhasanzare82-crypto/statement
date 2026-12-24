sealed class AppFailure {
  const AppFailure(this.message, {this.cause});
  final String message;
  final Object? cause;
}

final class ValidationFailure extends AppFailure {
  const ValidationFailure(super.message, {super.cause});
}
final class StorageFailure extends AppFailure {
  const StorageFailure(super.message, {super.cause});
}
final class ImportFailure extends AppFailure {
  const ImportFailure(super.message, {super.cause});
}
final class CalculationFailure extends AppFailure {
  const CalculationFailure(super.message, {super.cause});
}
