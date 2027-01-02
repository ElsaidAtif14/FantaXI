import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:fantasy/core/error/expentions.dart';
import 'package:fantasy/core/network/dio_client.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('DioClient.get', () {
    test('decodes a JSON object and sends path, query, and headers', () async {
      final spec = _FakeResponseSpec(
        statusCode: 200,
        body: '{"ok": true, "count": 2}',
      );
      late _FakeHttpClient client;
      final dioClient = DioClient();

      final result = await HttpOverrides.runZoned(
        () => dioClient.get(
          '/bootstrap-static/',
          queryParams: {'page': 2, 'q': 'abc'},
        ),
        createHttpClient: (_) => client = _FakeHttpClient(spec),
      );

      expect(result, {'ok': true, 'count': 2});
      expect(client.requests, [
        (
          method: 'GET',
          uri: Uri.parse(
            'https://fantasy.premierleague.com/api/bootstrap-static/?page=2&q=abc',
          ),
        ),
      ]);
      expect(client.requestHeaders, hasLength(1));
      final headers = client.requestHeaders.single;
      expect(headers['Accept'], ['application/json']);
      expect(
        headers['User-Agent']!.single,
        contains('Mozilla/5.0'),
      );
    });

    test('throws a TypeError when the JSON body is a list', () async {
      final spec = _FakeResponseSpec(statusCode: 200, body: '[1, 2, 3]');
      late _FakeHttpClient client;
      final dioClient = DioClient();

      await expectLater(
        HttpOverrides.runZoned(
          () => dioClient.get('/endpoint/'),
          createHttpClient: (_) => client = _FakeHttpClient(spec),
        ),
        throwsA(isA<TypeError>()),
      );
      expect(client.requests, hasLength(1));
    });

    test('maps HTTP errors through handleDioException', () async {
      final spec = _FakeResponseSpec(
        statusCode: 404,
        body: '{"detail": "Entry not found", "status": 404}',
      );
      final dioClient = DioClient();

      await expectLater(
        HttpOverrides.runZoned(
          () => dioClient.get('/entry/999/'),
          createHttpClient: (_) => _FakeHttpClient(spec),
        ),
        throwsA(
          isA<NotFoundException>()
              .having((error) => error.errorModel.status, 'status', 404)
              .having(
                (error) => error.errorModel.errorMessage,
                'message',
                'Entry not found',
              ),
        ),
      );
    });

    test('surfaces a TypeError for an error map with missing fields', () async {
      final spec = _FakeResponseSpec(
        statusCode: 400,
        body: '{"status": 400}',
      );
      final dioClient = DioClient();

      await expectLater(
        HttpOverrides.runZoned(
          () => dioClient.get('/endpoint/'),
          createHttpClient: (_) => _FakeHttpClient(spec),
        ),
        throwsA(isA<TypeError>()),
      );
    });
  });

  group('DioClient.getList', () {
    test('decodes a JSON list and drops non-map entries', () async {
      final spec = _FakeResponseSpec(
        statusCode: 200,
        body: '[{"id": 1}, {"id": 2}, 42, "text", null, [1, 2]]',
      );
      final dioClient = DioClient();

      final result = await HttpOverrides.runZoned(
        () => dioClient.getList('/items/'),
        createHttpClient: (_) => _FakeHttpClient(spec),
      );

      expect(result, [
        {'id': 1},
        {'id': 2},
      ]);
    });

    test('throws FormatException when the body is not a list', () async {
      final spec = _FakeResponseSpec(
        statusCode: 200,
        body: '{"id": 1}',
      );
      final dioClient = DioClient();

      await expectLater(
        HttpOverrides.runZoned(
          () => dioClient.getList('/items/'),
          createHttpClient: (_) => _FakeHttpClient(spec),
        ),
        throwsA(
          isA<FormatException>().having(
            (error) => error.message,
            'message',
            'Expected a list response from the API.',
          ),
        ),
      );
    });

    test('maps HTTP errors through handleDioException', () async {
      final spec = _FakeResponseSpec(
        statusCode: 401,
        body: '{"detail": "Not authenticated", "status": 401}',
      );
      final dioClient = DioClient();

      await expectLater(
        HttpOverrides.runZoned(
          () => dioClient.getList('/items/'),
          createHttpClient: (_) => _FakeHttpClient(spec),
        ),
        throwsA(
          isA<UnauthorizedException>()
              .having((error) => error.errorModel.status, 'status', 401)
              .having(
                (error) => error.errorModel.errorMessage,
                'message',
                'Not authenticated',
              ),
        ),
      );
    });
  });
}

class _FakeResponseSpec {
  const _FakeResponseSpec({
    required this.statusCode,
    required this.body,
  });

  final int statusCode;
  final String body;
}

class _FakeHttpClient implements HttpClient {
  _FakeHttpClient(this.response);

  final _FakeResponseSpec response;
  final List<({String method, Uri uri})> requests = [];
  final List<Map<String, List<String>>> requestHeaders = [];
  @override
  Duration? connectionTimeout;
  @override
  Duration idleTimeout = const Duration(seconds: 15);

  @override
  Future<HttpClientRequest> openUrl(String method, Uri url) async {
    requests.add((method: method, uri: url));
    return _FakeHttpClientRequest(response, requestHeaders.add);
  }

  @override
  void close({bool force = false}) {}

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeHttpClientRequest implements HttpClientRequest {
  _FakeHttpClientRequest(this.response, this.onHeaders);

  final _FakeResponseSpec response;
  final void Function(Map<String, List<String>> headers) onHeaders;
  final _FakeHttpHeaders _headers = _FakeHttpHeaders();
  @override
  HttpHeaders get headers => _headers;
  @override
  bool followRedirects = true;
  @override
  int maxRedirects = 5;
  @override
  bool persistentConnection = true;

  @override
  Future<void> addStream(Stream<List<int>> stream) async {
    await stream.drain<void>();
  }

  @override
  Future<HttpClientResponse> close() async {
    onHeaders(_headers.values);
    return _FakeHttpClientResponse(response);
  }

  @override
  void abort([Object? exception, StackTrace? stackTrace]) {}

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeHttpHeaders implements HttpHeaders {
  final Map<String, List<String>> values = {};

  @override
  void set(String name, Object value, {bool preserveHeaderCase = false}) {
    values[name] = value is List
        ? value.map((item) => item.toString()).toList()
        : [value.toString()];
  }

  @override
  void forEach(void Function(String name, List<String> values) action) {
    values.forEach(action);
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeHttpClientResponse extends Stream<List<int>>
    implements HttpClientResponse {
  _FakeHttpClientResponse(this.spec) {
    headers.set('content-type', 'application/json');
  }

  final _FakeResponseSpec spec;
  @override
  final HttpHeaders headers = _FakeHttpHeaders();

  Stream<List<int>> get _body =>
      Stream.value(Uint8List.fromList(utf8.encode(spec.body)));

  @override
  int get statusCode => spec.statusCode;

  @override
  String get reasonPhrase => 'Fake';

  @override
  bool get isRedirect => false;

  @override
  List<RedirectInfo> get redirects => const [];

  @override
  StreamSubscription<List<int>> listen(
    void Function(List<int> event)? onData, {
    Function? onError,
    void Function()? onDone,
    bool? cancelOnError,
  }) {
    return _body.listen(
      onData,
      onError: onError,
      onDone: onDone,
      cancelOnError: cancelOnError,
    );
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
