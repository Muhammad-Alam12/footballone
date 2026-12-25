/// Errors surfaced by the data layer, with user-facing messages.
sealed class AppException implements Exception {
  const AppException(this.message);
  final String message;

  @override
  String toString() => '$runtimeType: $message';
}

/// The device could not reach the server and nothing was cached.
class NetworkException extends AppException {
  const NetworkException([super.message = 'No connection. Check your internet and try again.']);
}

/// The server answered 404.
class NotFoundException extends AppException {
  const NotFoundException([super.message = 'Not found.']);
}

/// The server answered with an error status or an unexpected body.
class ServerException extends AppException {
  const ServerException(super.message, {this.statusCode});
  final int? statusCode;
}

/// The response could not be parsed.
class ParseException extends AppException {
  const ParseException([super.message = 'Unexpected data from the server.']);
}

String friendlyError(Object error) {
  if (error is AppException) return error.message;
  return 'Something went wrong. Please try again.';
}
