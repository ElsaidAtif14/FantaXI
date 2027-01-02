import 'dart:async';

import 'package:fantasy/core/error/error_model.dart';
import 'package:fantasy/core/error/expentions.dart';
import 'package:fantasy/core/network/dio_client.dart';
import 'package:fantasy/features/home/data/repositories/home_repository_impl.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('HomeRepositoryImpl fixtures', () {
    test('parses fixtures and sends the gameweek query', () async {
      final dio = _FakeDioClient()
        ..fixtureResponses = [
          {
            'id': 15,
            'event': 7,
            'kickoff_time': '2026-10-20T12:00:00Z',
            'team_h': 1,
            'team_a': 2,
            'team_h_score': 2,
            'team_a_score': 1,
            'started': true,
            'finished': false,
            'finished_provisional': true,
            'minutes': 90,
          },
        ];
      final repository = HomeRepositoryImpl(dio);

      final result = await repository.getFixtures(7);

      final fixtures = result.getOrElse(() => []);
      expect(fixtures, hasLength(1));
      expect(fixtures.single.id, 15);
      expect(fixtures.single.gameweek, 7);
      expect(fixtures.single.homeTeamId, 1);
      expect(fixtures.single.finishedProvisional, isTrue);
      expect(dio.listRequests.single.endpoint, '/fixtures/');
      expect(dio.listRequests.single.query, {'event': 7});
    });

    test('serves cached fixtures, honors refresh, and dedupes in-flight', () async {
      final dio = _FakeDioClient()
        ..fixtureResponses = [
          {'id': 1, 'event': 7, 'team_h': 1, 'team_a': 2},
        ];
      final repository = HomeRepositoryImpl(dio);

      await repository.getFixtures(7);
      await repository.getFixtures(7);
      expect(dio.listRequests, hasLength(1));

      await repository.getFixtures(7, refresh: true);
      expect(dio.listRequests, hasLength(2));

      final completer = Completer<List<Map<String, dynamic>>>();
      dio.pendingFixtureResponse = completer.future;
      final first = repository.getFixtures(8);
      final second = repository.getFixtures(8);
      await Future<void>.delayed(Duration.zero);
      expect(
        dio.listRequests.where((request) => request.query?['event'] == 8),
        hasLength(1),
      );
      completer.complete([
        {'id': 2, 'event': 8, 'team_h': 1, 'team_a': 2},
      ]);
      final results = await Future.wait([first, second]);
      expect(results.every((result) => result.isRight()), isTrue);
    });

    test('does not cache failures and rejects invalid gameweeks', () async {
      final dio = _FakeDioClient()
        ..error = ServerException(
          ErrorModel(status: 503, errorMessage: 'Unavailable'),
        );
      final repository = HomeRepositoryImpl(dio);

      final invalid = await repository.getFixtures(0);
      expect(invalid.isLeft(), isTrue);
      expect(dio.listRequests, isEmpty);

      final failed = await repository.getFixtures(7);
      expect(failed.fold((failure) => failure.errMessage, (_) => ''), 'Unavailable');

      dio
        ..error = null
        ..fixtureResponses = [
          {'id': 3, 'event': 7, 'team_h': 1, 'team_a': 2},
        ];
      final retried = await repository.getFixtures(7);
      expect(retried.isRight(), isTrue);
      expect(dio.listRequests, hasLength(2));
    });

    test('expired fixtures cache refetches', () async {
      final dio = _FakeDioClient()
        ..fixtureResponses = [
          {'id': 1, 'event': 7, 'team_h': 1, 'team_a': 2},
        ];
      final repository = HomeRepositoryImpl(
        dio,
        fixturesTtl: Duration.zero,
      );

      await repository.getFixtures(7);
      await repository.getFixtures(7);

      expect(dio.listRequests, hasLength(2));
    });
  });

  group('HomeRepositoryImpl league standings pages', () {
    test('parses nullable standings rows and pagination metadata', () async {
      final dio = _FakeDioClient()
        ..leagueResponse = {
          'last_updated_data': '2026-10-20T12:00:00Z',
          'standings': {
            'has_next': true,
            'results': [
              {
                'id': 10,
                'entry': 123,
                'player_name': 'Test Manager',
                'entry_name': 'Test FC',
                'rank': 3,
                'last_rank': 4,
                'event_total': 50,
                'total': 500,
              },
              {
                'entry': 124,
                'player_name': 'Missing Fields',
                'rank': 2,
              },
            ],
          },
        };
      final repository = HomeRepositoryImpl(dio);

      final result = await repository.getLeagueStandingsPage(42, 2);

      final page = result.getOrElse(
        () => throw StateError('Expected league page'),
      );
      expect(page.page, 2);
      expect(page.hasNext, isTrue);
      expect(page.lastUpdated, '2026-10-20T12:00:00Z');
      expect(page.standings, hasLength(2));
      expect(page.standings.first.entryId, 123);
      expect(page.standings.first.teamName, 'Test FC');
      expect(page.standings.first.totalPoints, 500);
      expect(page.standings.last.teamName, isNull);
      expect(page.standings.last.totalPoints, isNull);
      expect(dio.getRequests.single.endpoint, '/leagues-classic/42/standings/');
      expect(dio.getRequests.single.query, {'page_standings': 2});
    });

    test('caches pages per league and page, refreshes, and dedupes', () async {
      final dio = _FakeDioClient()
        ..leagueResponse = {
          'standings': {'has_next': false, 'results': []},
        };
      final repository = HomeRepositoryImpl(dio);

      await repository.getLeagueStandingsPage(42, 1);
      await repository.getLeagueStandingsPage(42, 1);
      await repository.getLeagueStandingsPage(42, 2);
      expect(dio.getRequests, hasLength(2));

      await repository.getLeagueStandingsPage(42, 1, refresh: true);
      expect(dio.getRequests, hasLength(3));

      final completer = Completer<Map<String, dynamic>>();
      dio.pendingGetResponse = completer.future;
      final first = repository.getLeagueStandingsPage(99, 1);
      final second = repository.getLeagueStandingsPage(99, 1);
      await Future<void>.delayed(Duration.zero);
      expect(
        dio.getRequests.where((request) => request.endpoint.contains('/99/')),
        hasLength(1),
      );
      completer.complete({
        'standings': {'has_next': false, 'results': []},
      });
      await Future.wait([first, second]);
    });

    test('does not cache league page failures and validates args', () async {
      final dio = _FakeDioClient()
        ..error = ServerException(
          ErrorModel(status: 500, errorMessage: 'League unavailable'),
        );
      final repository = HomeRepositoryImpl(dio);

      expect((await repository.getLeagueStandingsPage(0, 1)).isLeft(), isTrue);
      expect((await repository.getLeagueStandingsPage(42, 0)).isLeft(), isTrue);
      expect(dio.getRequests, isEmpty);

      final failed = await repository.getLeagueStandingsPage(42, 1);
      expect(
        failed.fold((failure) => failure.errMessage, (_) => ''),
        'League unavailable',
      );

      dio
        ..error = null
        ..leagueResponse = {
          'standings': {'has_next': false, 'results': []},
        };
      final retried = await repository.getLeagueStandingsPage(42, 1);
      expect(retried.isRight(), isTrue);
      expect(dio.getRequests, hasLength(2));
    });

    test('expired league page cache refetches', () async {
      final dio = _FakeDioClient()
        ..leagueResponse = {
          'standings': {'has_next': false, 'results': []},
        };
      final repository = HomeRepositoryImpl(
        dio,
        leaguePageTtl: Duration.zero,
      );

      await repository.getLeagueStandingsPage(42, 1);
      await repository.getLeagueStandingsPage(42, 1);

      expect(dio.getRequests, hasLength(2));
    });
  });
}

class _FakeDioClient extends DioClient {
  List<Map<String, dynamic>> fixtureResponses = [];
  Future<List<Map<String, dynamic>>>? pendingFixtureResponse;
  Map<String, dynamic>? leagueResponse;
  Future<Map<String, dynamic>>? pendingGetResponse;
  Object? error;

  final List<({String endpoint, Map<String, dynamic>? query})> listRequests = [];
  final List<({String endpoint, Map<String, dynamic>? query})> getRequests = [];

  @override
  Future<List<Map<String, dynamic>>> getList(
    String endpoint, {
    Map<String, dynamic>? queryParams,
  }) async {
    listRequests.add((endpoint: endpoint, query: queryParams));
    final pending = pendingFixtureResponse;
    if (pending != null) {
      pendingFixtureResponse = null;
      return pending;
    }
    final currentError = error;
    if (currentError != null) throw currentError;
    return fixtureResponses;
  }

  @override
  Future get(
    String endpoint, {
    Map<String, dynamic>? queryParams,
  }) async {
    getRequests.add((endpoint: endpoint, query: queryParams));
    final pending = pendingGetResponse;
    if (pending != null) {
      pendingGetResponse = null;
      return pending;
    }
    final currentError = error;
    if (currentError != null) throw currentError;
    return leagueResponse!;
  }
}
