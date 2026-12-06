/// Represents API errors in a type-safe manner.
sealed class ApiException implements Exception {
  const new();

  const factory network({required String message}) = NetworkException;

  const factory server({required int statusCode, required String message}) =
      ServerException;

  const factory parsing({required String message}) = ParsingException;

  const factory unauthorized({String? message}) = UnauthorizedException;

  const factory unknown({String? message}) = UnknownApiException;

  const factory rateLimited({required Duration retryAfter, String? message}) =
      RateLimitException;
}

class NetworkException extends ApiException {
  const new({required this.message});
  final String message;
}

class ServerException extends ApiException {
  const new({required this.statusCode, required this.message});
  final int statusCode;
  final String message;
}

class ParsingException extends ApiException {
  const new({required this.message});
  final String message;
}

class UnauthorizedException extends ApiException {
  const new({this.message});
  final String? message;
}

class UnknownApiException extends ApiException {
  const new({this.message});
  final String? message;
}

/// HTTP 429 — caller decides fallback.
class RateLimitException extends ApiException {
  const new({required this.retryAfter, this.message});
  final Duration retryAfter;
  final String? message;
}
