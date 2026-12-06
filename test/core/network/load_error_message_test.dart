import 'package:animal/core/network/api_exception.dart';
import 'package:animal/core/network/load_error_message.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';

DioException _dio({DioExceptionType? type, int? status}) => DioException(
  requestOptions: RequestOptions(),
  type: type ?? DioExceptionType.badResponse,
  response: status == null
      ? null
      : Response<void>(requestOptions: RequestOptions(), statusCode: status),
);

void main() {
  const fallback = 'Failed to load results';

  group('no connection', () {
    test('for a network failure', () {
      expect(
        loadErrorMessage(const ApiException.network(message: 'x')),
        contains('No connection'),
      );
    });

    for (final type in [
      DioExceptionType.connectionTimeout,
      DioExceptionType.sendTimeout,
      DioExceptionType.receiveTimeout,
      DioExceptionType.connectionError,
    ]) {
      test('for a raw $type', () {
        expect(loadErrorMessage(_dio(type: type)), contains('No connection'));
      });
    }
  });

  group('MyAnimeList answered', () {
    test('a rejected request says so', () {
      expect(
        loadErrorMessage(_dio(status: 400)),
        'MyAnimeList did not accept that request.',
      );
      expect(
        loadErrorMessage(
          const ApiException.server(statusCode: 400, message: 'Bad Request'),
        ),
        'MyAnimeList did not accept that request.',
      );
    });

    test('an expired session says to log in again', () {
      expect(loadErrorMessage(_dio(status: 401)), contains('Log in again'));
      expect(
        loadErrorMessage(const ApiException.unauthorized()),
        contains('Log in again'),
      );
    });

    test('too many requests says to wait', () {
      expect(loadErrorMessage(_dio(status: 429)), contains('Wait a moment'));
      expect(
        loadErrorMessage(
          const ApiException.rateLimited(retryAfter: Duration(seconds: 30)),
        ),
        contains('Wait a moment'),
      );
    });

    test('a server error says MyAnimeList is having trouble', () {
      expect(loadErrorMessage(_dio(status: 500)), contains('having trouble'));
      expect(loadErrorMessage(_dio(status: 503)), contains('having trouble'));
      expect(
        loadErrorMessage(
          const ApiException.server(statusCode: 502, message: 'Bad Gateway'),
        ),
        contains('having trouble'),
      );
    });

    test('a reply that cannot be read says so', () {
      expect(
        loadErrorMessage(const ApiException.parsing(message: 'x')),
        contains('could not read'),
      );
    });
  });

  group('anything else', () {
    test('falls back to the given text', () {
      expect(loadErrorMessage(Exception('boom')), fallback);
      expect(loadErrorMessage(_dio(status: 404)), fallback);
      expect(loadErrorMessage(const ApiException.unknown()), fallback);
      expect(loadErrorMessage(_dio()), fallback);
    });

    test('a custom fallback is used', () {
      expect(
        loadErrorMessage(Exception('boom'), fallback: 'Could not load'),
        'Could not load',
      );
    });
  });
}
