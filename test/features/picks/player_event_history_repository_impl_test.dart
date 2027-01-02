import 'dart:async';

import 'package:fantasy/core/error/error_model.dart';
import 'package:fantasy/core/error/expentions.dart';
import 'package:fantasy/core/network/dio_client.dart';
import 'package:fantasy/features/picks/data/repositories/player_event_history_repository_impl.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('PlayerEventHistoryRepositoryImpl', () {
    test('separates loaded, missing, and failed player stats', () async {
      final dio = _FakeDioClient()
        ..responses['/element-summary/1/'] = _summary(7)
        ..responses['/element-summary/2/'] = {'history': []}
        ..failing.add('/element-summary/3/');
      final repository = PlayerEventHistoryRepositoryImpl(dio);

      final batch = await repository.getPlayersEventStatsBatch(
        [1, 1, 2, 3],
        7,
      );

      expect(batch.event, 7);
      expect(batch.requestedIds, [1, 2, 3]);
      expect(batch.stats.keys, [1]);
      expect(batch.stats[1]!.totalPoints, 8);
      expect(batch.missingIds, {2});
      expect(batch.failedIds, {3});
      expect(batch.hasFailures, isTrue);
      expect(batch.isComplete, isFalse);
      expect(dio.requests, hasLength(3));
    });

    test('successful empty history is missing, not failed', () async {
      final dio = _FakeDioClient()..responses['/element-summary/1/'] = {'history': []};
      final repository = PlayerEventHistoryRepositoryImpl(dio);

      final batch = await repository.getPlayersEventStatsBatch([1], 7);

      expect(batch.stats, isEmpty);
      expect(batch.missingIds, {1});
      expect(batch.failedIds, isEmpty);
      expect(batch.isComplete, isTrue);
    });

    test('caps concurrent player requests at three', () async {
      final dio = _FakeDioClient()..deferResponses = true;
      final repository = PlayerEventHistoryRepositoryImpl(
        dio,
        maxConcurrentRequests: 3,
      );

      final future = repository.getPlayersEventStatsBatch(
        [1, 2, 3, 4, 5, 6, 7],
        7,
      );
      await Future<void>.delayed(Duration.zero);

      expect(dio.pending.keys, hasLength(3));
      expect(dio.maxActive, 3);

      while (dio.pending.isNotEmpty) {
        final endpoint = dio.pending.keys.first;
        dio.pending[endpoint]!.complete(_summary(7));
        await Future<void>.delayed(Duration.zero);
        expect(dio.active, lessThanOrEqualTo(3));
      }

      final batch = await future;
      expect(batch.stats, hasLength(7));
      expect(dio.requests, hasLength(7));
      expect(dio.maxActive, 3);
    });

    test('uses the ten-minute cache and forced refresh refetches', () async {
      final dio = _FakeDioClient()
        ..responses['/element-summary/1/'] = _summary(7)
        ..responses['/element-summary/2/'] = _summary(7);
      final repository = PlayerEventHistoryRepositoryImpl(dio);

      await repository.getPlayersEventStatsBatch([1, 2], 7);
      await repository.getPlayersEventStatsBatch([1, 2], 7);
      expect(dio.requests, hasLength(2));

      await repository.getPlayersEventStatsBatch([1, 2], 7, refresh: true);
      expect(dio.requests, hasLength(4));
    });

    test('expired stats cache refetches', () async {
      final dio = _FakeDioClient()..responses['/element-summary/1/'] = _summary(7);
      final repository = PlayerEventHistoryRepositoryImpl(
        dio,
        ttl: Duration.zero,
      );

      await repository.getPlayersEventStatsBatch([1], 7);
      await repository.getPlayersEventStatsBatch([1], 7);

      expect(dio.requests, hasLength(2));
    });

    test('does not cache failed player requests', () async {
      final dio = _FakeDioClient()
        ..responses['/element-summary/1/'] = _summary(7)
        ..failing.add('/element-summary/1/');
      final repository = PlayerEventHistoryRepositoryImpl(dio);

      final failed = await repository.getPlayersEventStatsBatch([1], 7);
      expect(failed.failedIds, {1});

      dio.failing.remove('/element-summary/1/');
      final retried = await repository.getPlayersEventStatsBatch([1], 7);
      expect(retried.stats.keys, [1]);
      expect(retried.failedIds, isEmpty);
      expect(dio.requests, hasLength(2));
    });

    test('invalid event fails all players without requests', () async {
      final dio = _FakeDioClient();
      final repository = PlayerEventHistoryRepositoryImpl(dio);

      final batch = await repository.getPlayersEventStatsBatch([1, 2], 0);

      expect(batch.failedIds, {1, 2});
      expect(batch.stats, isEmpty);
      expect(dio.requests, isEmpty);
    });

    test('compatibility adapter returns only loaded stats', () async {
      final dio = _FakeDioClient()
        ..responses['/element-summary/1/'] = _summary(7)
        ..responses['/element-summary/2/'] = {'history': []}
        ..failing.add('/element-summary/3/');
      final repository = PlayerEventHistoryRepositoryImpl(dio);

      final stats = await repository.getPlayersEventStats([1, 2, 3], 7);

      expect(stats.keys, [1]);
      expect(stats[1]!.event, 7);
    });
  });
}

Map<String, dynamic> _summary(int event) {
  return {
    'history': [
      {
        'round': event,
        'minutes': 90,
        'total_points': 8,
        'goals_scored': 1,
        'assists': 0,
        'clean_sheets': 0,
        'bonus': 0,
      },
    ],
  };
}

class _FakeDioClient extends DioClient {
  final Map<String, Map<String, dynamic>> responses = {};
  final Set<String> failing = {};
  final Map<String, Completer<Map<String, dynamic>>> pending = {};
  final List<String> requests = [];
  bool deferResponses = false;
  int active = 0;
  int maxActive = 0;

  @override
  Future get(
    String endpoint, {
    Map<String, dynamic>? queryParams,
  }) async {
    requests.add(endpoint);
    active++;
    if (active > maxActive) maxActive = active;
    try {
      if (deferResponses) {
        final completer = Completer<Map<String, dynamic>>();
        pending[endpoint] = completer;
        try {
          final result = await completer.future;
          if (failing.contains(endpoint)) {
            throw ServerException(
              ErrorModel(status: 500, errorMessage: 'Player failed'),
            );
          }
          return result;
        } finally {
          pending.remove(endpoint);
        }
      }
      if (failing.contains(endpoint)) {
        throw ServerException(
          ErrorModel(status: 500, errorMessage: 'Player failed'),
        );
      }
      return responses[endpoint] ?? {'history': []};
    } finally {
      active--;
    }
  }
}
