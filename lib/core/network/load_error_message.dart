import 'package:animal/core/network/api_exception.dart';
import 'package:dio/dio.dart';

const _noConnection = 'No connection. Check your internet and try again.';
const _sessionExpired = 'Your MyAnimeList session expired. Log in again.';
const _tooManyRequests = 'Too many requests. Wait a moment and try again.';
const _rejected = 'MyAnimeList did not accept that request.';
const _serverTrouble =
    'MyAnimeList is having trouble right now. Try again in a bit.';

/// What to tell the user about a failed load: the cause when it is known,
/// [fallback] otherwise.
String loadErrorMessage(
  Object error, {
  String fallback = 'Failed to load results',
}) {
  final status = switch (error) {
    ServerException(:final statusCode) => statusCode,
    DioException(:final response) => response?.statusCode,
    _ => null,
  };
  return switch (error) {
    NetworkException() => _noConnection,
    DioException(
      type: DioExceptionType.connectionTimeout ||
          DioExceptionType.sendTimeout ||
          DioExceptionType.receiveTimeout ||
          DioExceptionType.connectionError,
    ) =>
      _noConnection,
    RateLimitException() => _tooManyRequests,
    UnauthorizedException() => _sessionExpired,
    ParsingException() => 'MyAnimeList sent a reply the app could not read.',
    _ => switch (status) {
      401 => _sessionExpired,
      429 => _tooManyRequests,
      400 => _rejected,
      != null && >= 500 => _serverTrouble,
      _ => fallback,
    },
  };
}
