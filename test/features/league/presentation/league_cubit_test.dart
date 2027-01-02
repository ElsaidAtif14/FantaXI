import 'dart:async';

import 'package:dartz/dartz.dart';
import 'package:fantasy/core/error/failure.dart';
import 'package:fantasy/features/league/data/models/league_response_model.dart';
import 'package:fantasy/features/league/domain/repositories/league_repository.dart';
import 'package:fantasy/features/league/presentation/cubit/league_cubit.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('LeagueCubit', () {
    test('loadLeague emits loading then loaded with page 2 queued', () async {
      final repository = _FakeLeagueRepository();
      final gate = Completer<Either<Failure, LeagueResponseModel>>();
      repository.enqueue((_, _) => gate.future);
      final cubit = LeagueCubit(repository);
      addTearDown(cubit.close);

      expect(cubit.state, isA<LeagueInitial>());

      final future = cubit.loadLeague(42);
      expect(cubit.state, isA<LeagueLoading>());

      final response = _response(
        leagueId: 42,
        ranks: [1, 2, 3],
        hasNextPage: true,
      );
      gate.complete(Right(response));
      await future;

      final state = cubit.state as LeagueLoaded;
      expect(state.response, same(response));
      expect(state.nextPage, 2);
      expect(state.isLoadingMore, isFalse);
      expect(state.paginationError, isNull);
      expect(repository.calls, [(leagueId: 42, page: 1)]);
    });

    test('loadLeague emits the failure message on error', () async {
      final repository = _FakeLeagueRepository();
      repository.enqueueImmediate(Left(Failure(errMessage: 'League down')));
      final cubit = LeagueCubit(repository);
      addTearDown(cubit.close);

      await cubit.loadLeague(42);

      expect(cubit.state, LeagueError('League down'));
    });

    test('loadNextPage does nothing before load or on an error state', () async {
      final repository = _FakeLeagueRepository();
      repository.enqueueImmediate(Left(Failure(errMessage: 'League down')));
      final cubit = LeagueCubit(repository);
      addTearDown(cubit.close);

      await cubit.loadNextPage();
      expect(cubit.state, isA<LeagueInitial>());
      expect(repository.calls, isEmpty);

      await cubit.loadLeague(42);
      expect(cubit.state, isA<LeagueError>());

      await cubit.loadNextPage();
      expect(repository.calls, [(leagueId: 42, page: 1)]);
    });

    test('loadNextPage does nothing when the response has no next page', () async {
      final repository = _FakeLeagueRepository();
      repository.enqueueImmediate(
        Right(_response(ranks: [1, 2], hasNextPage: false)),
      );
      final cubit = LeagueCubit(repository);
      addTearDown(cubit.close);

      await cubit.loadLeague(42);
      await cubit.loadNextPage();

      expect(repository.calls, [(leagueId: 42, page: 1)]);
      expect(cubit.state, isA<LeagueLoaded>());
    });

    test('loadNextPage merges standings, lastUpdated, and next page', () async {
      final repository = _FakeLeagueRepository();
      repository.enqueueImmediate(
        Right(
          _response(
            leagueId: 42,
            ranks: [1],
            lastUpdated: 'first',
            hasNextPage: true,
          ),
        ),
      );
      final gate = Completer<Either<Failure, LeagueResponseModel>>();
      repository.enqueue((_, _) => gate.future);
      final cubit = LeagueCubit(repository);
      addTearDown(cubit.close);
      await cubit.loadLeague(42);

      final future = cubit.loadNextPage();
      final loadingState = cubit.state as LeagueLoaded;
      expect(loadingState.isLoadingMore, isTrue);
      expect(loadingState.paginationError, isNull);
      expect(repository.calls, [
        (leagueId: 42, page: 1),
        (leagueId: 42, page: 2),
      ]);

      gate.complete(
        Right(
          _response(
            leagueId: 42,
            ranks: [2, 3],
            lastUpdated: 'second',
            hasNextPage: true,
          ),
        ),
      );
      await future;

      final state = cubit.state as LeagueLoaded;
      expect(state.response.league.id, 42);
      expect(state.response.standings.map((s) => s.rank), [1, 2, 3]);
      expect(state.response.lastUpdated, 'second');
      expect(state.response.hasNextPage, isTrue);
      expect(state.nextPage, 3);
      expect(state.isLoadingMore, isFalse);
      expect(state.paginationError, isNull);
    });

    test('loadNextPage treats an empty next page as the end', () async {
      final repository = _FakeLeagueRepository();
      repository.enqueueImmediate(
        Right(_response(ranks: [1], lastUpdated: 'first', hasNextPage: true)),
      );
      repository.enqueueImmediate(
        Right(_response(ranks: [], lastUpdated: 'empty', hasNextPage: true)),
      );
      final cubit = LeagueCubit(repository);
      addTearDown(cubit.close);
      await cubit.loadLeague(42);

      await cubit.loadNextPage();

      final state = cubit.state as LeagueLoaded;
      expect(state.response.standings.map((s) => s.rank), [1]);
      expect(state.response.lastUpdated, 'empty');
      expect(state.response.hasNextPage, isFalse);
      expect(state.nextPage, 3);

      await cubit.loadNextPage();
      expect(repository.calls, [
        (leagueId: 42, page: 1),
        (leagueId: 42, page: 2),
      ]);
    });

    test('pagination failure keeps the page and retries the same page', () async {
      final repository = _FakeLeagueRepository();
      repository.enqueueImmediate(
        Right(_response(ranks: [1], lastUpdated: 'first', hasNextPage: true)),
      );
      repository.enqueueImmediate(Left(Failure(errMessage: 'Page 2 failed')));
      final cubit = LeagueCubit(repository);
      addTearDown(cubit.close);
      await cubit.loadLeague(42);

      await cubit.loadNextPage();

      final failed = cubit.state as LeagueLoaded;
      expect(failed.isLoadingMore, isFalse);
      expect(failed.paginationError, 'Page 2 failed');
      expect(failed.nextPage, 2);
      expect(failed.response.standings.map((s) => s.rank), [1]);

      repository.enqueueImmediate(
        Right(_response(ranks: [2], lastUpdated: 'second', hasNextPage: false)),
      );
      await cubit.loadNextPage();

      expect(repository.calls, [
        (leagueId: 42, page: 1),
        (leagueId: 42, page: 2),
        (leagueId: 42, page: 2),
      ]);
      final loaded = cubit.state as LeagueLoaded;
      expect(loaded.paginationError, isNull);
      expect(loaded.response.standings.map((s) => s.rank), [1, 2]);
      expect(loaded.nextPage, 3);
      expect(loaded.response.hasNextPage, isFalse);
    });

    test('concurrent loadNextPage calls issue only one request', () async {
      final repository = _FakeLeagueRepository();
      repository.enqueueImmediate(
        Right(_response(ranks: [1], hasNextPage: true)),
      );
      final gate = Completer<Either<Failure, LeagueResponseModel>>();
      repository.enqueue((_, _) => gate.future);
      final cubit = LeagueCubit(repository);
      addTearDown(cubit.close);
      await cubit.loadLeague(42);

      final first = cubit.loadNextPage();
      await cubit.loadNextPage();

      expect(repository.calls, [
        (leagueId: 42, page: 1),
        (leagueId: 42, page: 2),
      ]);

      gate.complete(
        Right(_response(ranks: [2], hasNextPage: false)),
      );
      await first;

      final state = cubit.state as LeagueLoaded;
      expect(state.response.standings.map((s) => s.rank), [1, 2]);
      expect(state.nextPage, 3);
    });

    test('ignores a stale pagination success after reloading the league', () async {
      final repository = _FakeLeagueRepository();
      repository.enqueueImmediate(
        Right(_response(ranks: [1], hasNextPage: true)),
      );
      final pageGate = Completer<Either<Failure, LeagueResponseModel>>();
      repository.enqueue((_, _) => pageGate.future);
      final cubit = LeagueCubit(repository);
      addTearDown(cubit.close);
      await cubit.loadLeague(42);

      final pageFuture = cubit.loadNextPage();
      final fresh = _response(
        leagueId: 99,
        ranks: [99],
        lastUpdated: 'fresh',
        hasNextPage: false,
      );
      repository.enqueueImmediate(Right(fresh));
      await cubit.loadLeague(99);

      pageGate.complete(
        Right(_response(ranks: [2], lastUpdated: 'stale', hasNextPage: true)),
      );
      await pageFuture;

      final state = cubit.state as LeagueLoaded;
      expect(state.response, same(fresh));
      expect(state.response.standings.map((s) => s.rank), [99]);
      expect(state.response.lastUpdated, 'fresh');
      expect(state.nextPage, 2);
      expect(state.paginationError, isNull);
    });

    test('ignores a stale pagination failure after reloading the league', () async {
      final repository = _FakeLeagueRepository();
      repository.enqueueImmediate(
        Right(_response(ranks: [1], hasNextPage: true)),
      );
      final pageGate = Completer<Either<Failure, LeagueResponseModel>>();
      repository.enqueue((_, _) => pageGate.future);
      final cubit = LeagueCubit(repository);
      addTearDown(cubit.close);
      await cubit.loadLeague(42);

      final pageFuture = cubit.loadNextPage();
      final fresh = _response(
        leagueId: 99,
        ranks: [99],
        lastUpdated: 'fresh',
        hasNextPage: false,
      );
      repository.enqueueImmediate(Right(fresh));
      await cubit.loadLeague(99);

      pageGate.complete(Left(Failure(errMessage: 'stale failure')));
      await pageFuture;

      final state = cubit.state as LeagueLoaded;
      expect(state.response, same(fresh));
      expect(state.paginationError, isNull);
      expect(state.isLoadingMore, isFalse);
    });

    test(
      'allows an older loadLeague response to overwrite a newer one',
      () async {
        final repository = _FakeLeagueRepository();
        final firstGate = Completer<Either<Failure, LeagueResponseModel>>();
        final secondGate = Completer<Either<Failure, LeagueResponseModel>>();
        repository.enqueue((_, _) => firstGate.future);
        repository.enqueue((_, _) => secondGate.future);
        final cubit = LeagueCubit(repository);
        addTearDown(cubit.close);

        final first = cubit.loadLeague(1);
        final second = cubit.loadLeague(2);
        expect(cubit.state, isA<LeagueLoading>());
        expect(repository.calls, [
          (leagueId: 1, page: 1),
          (leagueId: 2, page: 1),
        ]);

        final newer = _response(leagueId: 2, ranks: [2], lastUpdated: 'new');
        secondGate.complete(Right(newer));
        await second;
        expect((cubit.state as LeagueLoaded).response, same(newer));

        final older = _response(leagueId: 1, ranks: [1], lastUpdated: 'old');
        firstGate.complete(Right(older));
        await first;

        // Characterization of current behavior: loadLeague has no generation
        // guard, so the older response replaces the newer loaded response.
        final state = cubit.state as LeagueLoaded;
        expect(state.response, same(older));
        expect(state.response.league.id, 1);
        expect(state.nextPage, 2);
      },
    );
  });
}

typedef _LeagueHandler =
    Future<Either<Failure, LeagueResponseModel>> Function(
      int leagueId,
      int page,
    );

class _FakeLeagueRepository implements LeagueRepository {
  final List<({int leagueId, int page})> calls = [];
  final List<_LeagueHandler> _handlers = [];

  void enqueue(_LeagueHandler handler) {
    _handlers.add(handler);
  }

  void enqueueImmediate(Either<Failure, LeagueResponseModel> result) {
    _handlers.add((_, _) async => result);
  }

  @override
  Future<Either<Failure, LeagueResponseModel>> getLeagueStandings(
    int leagueId, {
    int page = 1,
  }) {
    calls.add((leagueId: leagueId, page: page));
    if (_handlers.isEmpty) {
      throw StateError('Unexpected standings request for $leagueId page $page');
    }
    return _handlers.removeAt(0)(leagueId, page);
  }
}

LeagueResponseModel _response({
  int leagueId = 42,
  List<int> ranks = const [1, 2, 3],
  String lastUpdated = 'updated',
  bool hasNextPage = false,
}) {
  return LeagueResponseModel(
    league: LeagueDetails(
      id: leagueId,
      name: 'League $leagueId',
      created: '2026-01-01T00:00:00Z',
      adminEntry: 1,
      hasCup: false,
    ),
    standings: [
      for (final rank in ranks)
        LeagueStanding(
          id: rank,
          entryId: rank,
          playerName: 'Player $rank',
          teamName: 'Team $rank',
          rank: rank,
          lastRank: rank,
          eventTotal: rank * 3,
          totalPoints: 1000 - rank * 10,
        ),
    ],
    lastUpdated: lastUpdated,
    hasNextPage: hasNextPage,
  );
}
