import 'dart:async';

import 'package:dartz/dartz.dart';
import 'package:fantasy/core/error/failure.dart';
import 'package:fantasy/features/history/data/models/manager_history_model.dart';
import 'package:fantasy/features/picks/data/models/gameweek_picks_model.dart';
import 'package:fantasy/features/picks/data/models/player_event_stats.dart';
import 'package:fantasy/features/picks/domain/models/player_stats_batch.dart';
import 'package:fantasy/features/picks/domain/repositories/player_event_history_repository.dart';
import 'package:fantasy/features/picks/domain/repositories/picks_repository.dart';
import 'package:fantasy/features/picks/presentation/cubit/picks_cubit.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('PicksCubit', () {
    test('starts in the initial state', () {
      final cubit = PicksCubit(
        _FakePicksRepository(),
        _FakePlayerEventHistoryRepository(),
      );
      addTearDown(cubit.close);

      expect(cubit.state, isA<PicksInitial>());
    });

    final invalidCases = <({int entryId, int gw, String label})>[
      (entryId: 0, gw: 1, label: 'zero entry id'),
      (entryId: -1, gw: 1, label: 'negative entry id'),
      (entryId: 1, gw: 0, label: 'zero gameweek'),
      (entryId: 1, gw: -3, label: 'negative gameweek'),
    ];
    for (final invalid in invalidCases) {
      test('rejects ${invalid.label} before calling repositories', () async {
        final picksRepository = _FakePicksRepository();
        final statsRepository = _FakePlayerEventHistoryRepository();
        final cubit = PicksCubit(picksRepository, statsRepository);
        addTearDown(cubit.close);

        await cubit.loadPicks(
          invalid.entryId,
          invalid.gw,
          refresh: true,
          includePlayerStats: true,
        );

        expect(cubit.state, PicksError('Invalid manager ID or gameweek.'));
        expect(picksRepository.calls, isEmpty);
        expect(statsRepository.statsCalls, isEmpty);
      });
    }

    test('emits loading then loaded and forwards entry, gameweek, refresh', () async {
      final picks = _picks([11, 12, 13]);
      final gate = Completer<Either<Failure, GameWeekPicksModel>>();
      final picksRepository = _FakePicksRepository()
        ..enqueue((_, _, _) => gate.future);
      final statsRepository = _FakePlayerEventHistoryRepository();
      final cubit = PicksCubit(picksRepository, statsRepository);
      addTearDown(cubit.close);

      final future = cubit.loadPicks(5, 7, refresh: true);
      expect(cubit.state, isA<PicksLoading>());
      expect(picksRepository.calls, [
        (entryId: 5, gw: 7, refresh: true),
      ]);

      gate.complete(Right(picks));
      await future;

      final state = cubit.state as PicksLoaded;
      expect(state.picks, same(picks));
      expect(state.playerStats, isEmpty);
      expect(statsRepository.statsCalls, isEmpty);
    });

    test('loads player stats when requested', () async {
      final picks = _picks([11, 12, 13]);
      final picksRepository = _FakePicksRepository()
        ..enqueueImmediate(Right(picks));
      final statsGate = Completer<Map<int, PlayerEventStats>>();
      final statsRepository = _FakePlayerEventHistoryRepository()
        ..enqueue((_, _) => statsGate.future);
      final cubit = PicksCubit(picksRepository, statsRepository);
      addTearDown(cubit.close);

      final future = cubit.loadPicks(5, 7, includePlayerStats: true);
      await pumpEventQueue();

      expect(cubit.state, isA<PicksLoading>());
      expect(statsRepository.statsCalls, hasLength(1));
      expect(statsRepository.statsCalls.single.playerIds, [11, 12, 13]);
      expect(statsRepository.statsCalls.single.event, 7);

      final stats = {
        11: _stats(event: 7, points: 12),
        12: _stats(event: 7, points: 6),
      };
      statsGate.complete(stats);
      await future;

      final state = cubit.state as PicksLoaded;
      expect(state.picks, same(picks));
      expect(state.playerStats, same(stats));
    });

    test('emits the failure message and skips stats on picks failure', () async {
      final picksRepository = _FakePicksRepository()
        ..enqueueImmediate(Left(Failure(errMessage: 'Picks unavailable')));
      final statsRepository = _FakePlayerEventHistoryRepository();
      final cubit = PicksCubit(picksRepository, statsRepository);
      addTearDown(cubit.close);

      await cubit.loadPicks(5, 7, includePlayerStats: true);

      expect(cubit.state, PicksError('Picks unavailable'));
      expect(statsRepository.statsCalls, isEmpty);
    });

    test('ignores a stale picks response after a newer load starts', () async {
      final firstGate = Completer<Either<Failure, GameWeekPicksModel>>();
      final picksRepository = _FakePicksRepository()
        ..enqueue((_, _, _) => firstGate.future);
      final firstPicks = _picks([1]);
      final secondPicks = _picks([2]);
      final statsRepository = _FakePlayerEventHistoryRepository();
      final cubit = PicksCubit(picksRepository, statsRepository);
      addTearDown(cubit.close);

      final first = cubit.loadPicks(1, 7);
      picksRepository.enqueueImmediate(Right(secondPicks));
      final second = cubit.loadPicks(2, 7);
      await second;
      expect((cubit.state as PicksLoaded).picks, same(secondPicks));

      firstGate.complete(Right(firstPicks));
      await first;

      final state = cubit.state as PicksLoaded;
      expect(state.picks, same(secondPicks));
    });

    test('ignores stale stats from an older load', () async {
      final firstPicks = _picks([1]);
      final secondPicks = _picks([2]);
      final statsGate = Completer<Map<int, PlayerEventStats>>();
      final picksRepository = _FakePicksRepository()
        ..enqueueImmediate(Right(firstPicks))
        ..enqueueImmediate(Right(secondPicks));
      final statsRepository = _FakePlayerEventHistoryRepository()
        ..enqueue((_, _) => statsGate.future);
      final cubit = PicksCubit(picksRepository, statsRepository);
      addTearDown(cubit.close);

      final first = cubit.loadPicks(1, 7, includePlayerStats: true);
      await pumpEventQueue();
      expect(statsRepository.statsCalls, hasLength(1));

      await cubit.loadPicks(2, 7);
      expect((cubit.state as PicksLoaded).picks, same(secondPicks));

      statsGate.complete({1: _stats(event: 7, points: 20)});
      await first;

      final state = cubit.state as PicksLoaded;
      expect(state.picks, same(secondPicks));
      expect(state.playerStats, isEmpty);
    });

    test('an invalid call does not cancel an in-flight load', () async {
      final gate = Completer<Either<Failure, GameWeekPicksModel>>();
      final picks = _picks([11]);
      final picksRepository = _FakePicksRepository()
        ..enqueue((_, _, _) => gate.future);
      final cubit = PicksCubit(
        picksRepository,
        _FakePlayerEventHistoryRepository(),
      );
      addTearDown(cubit.close);

      final pending = cubit.loadPicks(5, 7);
      await cubit.loadPicks(0, 7);
      expect(cubit.state, PicksError('Invalid manager ID or gameweek.'));

      gate.complete(Right(picks));
      await pending;

      // Characterization of current behavior: validation returns before the
      // generation counter is bumped, so the pending load still emits.
      expect((cubit.state as PicksLoaded).picks, same(picks));
    });
  });
}

typedef _PicksHandler =
    Future<Either<Failure, GameWeekPicksModel>> Function(
      int entryId,
      int gw,
      bool refresh,
    );

class _FakePicksRepository implements PicksRepository {
  final List<({int entryId, int gw, bool refresh})> calls = [];
  final List<_PicksHandler> _handlers = [];

  void enqueue(_PicksHandler handler) {
    _handlers.add(handler);
  }

  void enqueueImmediate(Either<Failure, GameWeekPicksModel> result) {
    _handlers.add((_, _, _) async => result);
  }

  @override
  Future<Either<Failure, GameWeekPicksModel>> getPicks(
    int entryId,
    int gw, {
    bool refresh = false,
  }) {
    calls.add((entryId: entryId, gw: gw, refresh: refresh));
    if (_handlers.isEmpty) {
      throw StateError('Unexpected picks request for $entryId/$gw');
    }
    return _handlers.removeAt(0)(entryId, gw, refresh);
  }
}

class _FakePlayerEventHistoryRepository
    implements PlayerEventHistoryRepository {
  final List<({List<int> playerIds, int event})> statsCalls = [];
  final List<Future<Map<int, PlayerEventStats>> Function(List<int>, int)>
  _handlers = [];

  void enqueue(
    Future<Map<int, PlayerEventStats>> Function(List<int> ids, int event)
    handler,
  ) {
    _handlers.add(handler);
  }

  @override
  Future<Map<int, PlayerEventStats>> getPlayersEventStats(
    List<int> playerIds,
    int event,
  ) {
    statsCalls.add((playerIds: List<int>.of(playerIds), event: event));
    if (_handlers.isEmpty) {
      throw StateError('Unexpected stats request for $playerIds at $event');
    }
    return _handlers.removeAt(0)(playerIds, event);
  }

  @override
  Future<PlayerStatsBatch> getPlayersEventStatsBatch(
    List<int> playerIds,
    int event, {
    bool refresh = false,
  }) {
    throw UnimplementedError();
  }
}

GameWeekPicksModel _picks(List<int> elements) {
  return GameWeekPicksModel(
    activeChip: null,
    autoSubs: [],
    picks: [
      for (var i = 0; i < elements.length; i++)
        TeamPick(
          element: elements[i],
          position: i + 1,
          multiplier: i == 0 ? 2 : 1,
          isCaptain: i == 0,
          isViceCaptain: i == 1,
          elementType: 1,
        ),
    ],
    stats: EventHistory.dummy(),
  );
}

PlayerEventStats _stats({required int event, required int points}) {
  return PlayerEventStats(
    event: event,
    minutes: 90,
    totalPoints: points,
    goalsScored: 1,
    assists: 0,
    cleanSheets: 0,
    bonus: 0,
  );
}
