import 'package:dio/dio.dart';
import 'package:fantasy/core/error/expentions.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('handleDioException', () {
    final mappedStatuses = <({int status, Matcher matcher})>[
      (
        status: 400,
        matcher: _mapped<BadResponseException>(400, 'detail 400'),
      ),
      (
        status: 401,
        matcher: _mapped<UnauthorizedException>(401, 'detail 401'),
      ),
      (
        status: 403,
        matcher: _mapped<ForbiddenException>(403, 'detail 403'),
      ),
      (
        status: 404,
        matcher: _mapped<NotFoundException>(404, 'detail 404'),
      ),
      (
        status: 409,
        matcher: _mapped<CofficientException>(409, 'detail 409'),
      ),
    ];

    for (final entry in mappedStatuses) {
      test('maps badResponse ${entry.status} to its exception', () {
        final exception = _badResponse(
          entry.status,
          {'detail': 'detail ${entry.status}', 'status': entry.status},
        );

        expect(() => handleDioException(exception), throwsA(entry.matcher));
      });
    }

    test('maps unmapped status responses to ServerException', () {
      final exception = _badResponse(418, 'teapot');

      expect(
        () => handleDioException(exception),
        throwsA(
          isA<ServerException>()
              .having((e) => e.runtimeType, 'runtimeType', ServerException)
              .having((e) => e.errorModel.status, 'status', 418)
              .having((e) => e.errorModel.errorMessage, 'message', 'teapot'),
        ),
      );
    });

    test('falls back to the transport message when response data is null', () {
      final exception = _badResponse(500, null, message: 'server exploded');

      expect(
        () => handleDioException(exception),
        throwsA(
          isA<ServerException>()
              .having((e) => e.errorModel.status, 'status', 500)
              .having(
                (e) => e.errorModel.errorMessage,
                'message',
                'server exploded',
              ),
        ),
      );
    });

    test('maps cancel to CancelException with fixed message and status', () {
      final exception = DioException(
        requestOptions: RequestOptions(path: '/'),
        type: DioExceptionType.cancel,
      );

      expect(
        () => handleDioException(exception),
        throwsA(
          isA<CancelException>()
              .having((e) => e.errorModel.status, 'status', 500)
              .having(
                (e) => e.errorModel.errorMessage,
                'message',
                'Request to API server was cancelled',
              ),
        ),
      );
    });

    test('maps receiveTimeout using the response body when present', () {
      final exception = DioException(
        requestOptions: RequestOptions(path: '/'),
        type: DioExceptionType.receiveTimeout,
        response: Response(
          requestOptions: RequestOptions(path: '/'),
          statusCode: 408,
          data: {'detail': 'slow downstream', 'status': 408},
        ),
      );

      expect(
        () => handleDioException(exception),
        throwsA(_mapped<ReceiveTimeoutException>(408, 'slow downstream')),
      );
    });

    test('maps sendTimeout using the transport message', () {
      final exception = DioException(
        requestOptions: RequestOptions(path: '/'),
        type: DioExceptionType.sendTimeout,
        message: 'send timed out',
      );

      expect(
        () => handleDioException(exception),
        throwsA(_mapped<SendTimeoutException>(500, 'send timed out')),
      );
    });

    test('maps badCertificate using the response body when present', () {
      final exception = DioException(
        requestOptions: RequestOptions(path: '/'),
        type: DioExceptionType.badCertificate,
        response: Response(
          requestOptions: RequestOptions(path: '/'),
          statusCode: 495,
          data: {'detail': 'bad cert', 'status': 495},
        ),
      );

      expect(
        () => handleDioException(exception),
        throwsA(_mapped<BadCertificateException>(495, 'bad cert')),
      );
    });

    test('maps unknown without a message to the fallback message', () {
      final exception = DioException(
        requestOptions: RequestOptions(path: '/'),
        type: DioExceptionType.unknown,
      );

      expect(
        () => handleDioException(exception),
        throwsA(_mapped<UnknownException>(500, 'Unknown error')),
      );
    });

    test('connectionError keeps its hardcoded message and response status', () {
      final exception = DioException(
        requestOptions: RequestOptions(path: '/'),
        type: DioExceptionType.connectionError,
        message: 'connection failed',
        response: Response(
          requestOptions: RequestOptions(path: '/'),
          statusCode: 502,
          data: {'detail': 'ignored body detail', 'status': 502},
        ),
      );

      expect(
        () => handleDioException(exception),
        throwsA(
          isA<ConnectionErrorException>()
              .having((e) => e.errorModel.status, 'status', 502)
              .having(
                (e) => e.errorModel.errorMessage,
                'message',
                'Unable to connect to the internet. Check your connection and try again.',
              ),
        ),
      );
    });

    test('malformed error map escapes as a TypeError', () {
      final exception = _badResponse(400, {'status': 400});

      // Characterization of current behavior: ErrorModel.fromJson assigns
      // missing fields without validation, so the TypeError escapes instead
      // of producing a mapped ServerException.
      expect(() => handleDioException(exception), throwsA(isA<TypeError>()));
    });
  });
}

DioException _badResponse(int statusCode, Object? data, {String? message}) {
  final options = RequestOptions(path: '/');
  return DioException(
    requestOptions: options,
    type: DioExceptionType.badResponse,
    message: message,
    response: Response(
      requestOptions: options,
      statusCode: statusCode,
      data: data,
    ),
  );
}

Matcher _mapped<T extends ServerException>(int status, String message) {
  return isA<T>()
      .having((e) => e.errorModel.status, 'status', status)
      .having((e) => e.errorModel.errorMessage, 'message', message);
}
