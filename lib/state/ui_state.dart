sealed class UiState<T> {
  const UiState();
}

class Idle<T> extends UiState<T> {
  const Idle();
}

class Loading<T> extends UiState<T> {
  final T? previous;
  const Loading({this.previous});
}

class Success<T> extends UiState<T> {
  final T data;
  final bool fromCache;
  final DateTime? savedAt;

  const Success(
    this.data, {
    this.fromCache = false,
    this.savedAt,
  });
}

class Failure<T> extends UiState<T> {
  final String message;
  final T? previous;

  const Failure(this.message, {this.previous});
}