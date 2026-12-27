/// Exception thrown when the PopNow API returns an error response or
/// an invalid payload.
class PopNowException implements Exception {
  /// Creates a [PopNowException].
  const PopNowException(
    this.message, {
    this.statusCode,
    this.code,
    this.requestId,
  });

  /// Human-readable error message.
  final String message;

  /// HTTP status code if an HTTP response was received.
  final int? statusCode;

  /// PopNow API envelope `code` if present.
  final int? code;

  /// PopNow API `request_id` for tracing and support.
  final String? requestId;

  @override
  String toString() {
    final parts = <String>['PopNowException: $message'];
    if (statusCode != null) {
      parts.add('statusCode=$statusCode');
    }
    if (code != null) {
      parts.add('code=$code');
    }
    if (requestId != null && requestId!.isNotEmpty) {
      parts.add('requestId=$requestId');
    }
    return parts.join(', ');
  }
}

/// Exception thrown when polling for task completion exceeds its timeout.
class PopNowTimeoutException extends PopNowException {
  /// Creates a [PopNowTimeoutException].
  const PopNowTimeoutException(
    super.message, {
    required this.taskId,
    super.requestId,
  });

  /// Identifier of the task that did not reach a terminal state in time.
  final String taskId;
}
