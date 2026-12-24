import '../errors/app_failure.dart';

sealed class AppResult<T> {
  const AppResult();
  bool get isSuccess => this is Success<T>;
  bool get isFailure => this is Failure<T>;

  R fold<R>({required R Function(T value) onSuccess,
    required R Function(AppFailure failure) onFailure}) => switch (this) {
      Success<T>(:final value) => onSuccess(value),
      Failure<T>(:final failure) => onFailure(failure),
    };
}

final class Success<T> extends AppResult<T> {
  const Success(this.value);
  final T value;
}
final class Failure<T> extends AppResult<T> {
  const Failure(this.failure);
  final AppFailure failure;
}
