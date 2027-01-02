import 'dart:async';

import 'package:fake_async/fake_async.dart';
import 'package:fantasy/core/error/failure.dart';
import 'package:fantasy/features/home/presentation/cubit/home_cubit.dart';
import 'package:fantasy/features/home/presentation/cubit/home_state.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/home_test_fakes.dart';

void main() {
  group('HomeCubit lifecycle', () {
    test('invalid manager id does not request any sections', () async {
      final h = _Harness();
      addTearDown(h.cubit.close);

      await h.cubit.load(0);

      final state = h.cubit.state;
      expect(state.entryId, 0);
      expect(state.manager.status, HomeSectionStatus.error);
      expect(state.manager.error, 'Invalid manager ID.');
      expect(state.bootstrap.status, HomeSectionStatus.idle);
      expect(state.picks.status, HomeSectionStatus.idle);
      expect(state.stats.status, HomeSectionStatus.idle);
      expect(state.fixtures.status, HomeSectionStatus.idle);
      expect(state.leagues.status, HomeSectionStatus.idle);
      expect(state.isRefreshing, isFalse);
      expect(h.manager.calls, isEmpty);
      expect(h.bootstrap.refreshCalls, isEmpty);
      expect(h.picks.calls, isEmpty);
      expect(h.stats.calls, isEmpty);
      expect(h.home.fixtureCalls, isEmpty);
      expect(h.home.leaguePageCalls, isEmpty);

      await h.cubit.load(-4);

      expect(h.cubit.state.entryId, -4);
      expect(h.cubit.state.manager.error, 'Invalid manager ID.');
      expect(h.manager.calls, isEmpty);
    });

    test('refreshAll before a valid load is a no-op', () async {
      final h = _Harness();
      addTearDown(h.cubit.close);

      await h.cubit.refreshAll();

      expect(h.cubit.state.entryId, isNull);
      expect(h.cubit.state.isRefreshing, isFalse);
      expect(h.manager.calls, isEmpty);

      await h.cubit.load(0);
      await h.cubit.refreshAll();

      expect(h.cubit.state.isRefreshing, isFalse);
      expect(h.cubit.state.manager.error, 'Invalid manager ID.');
      expect(h.manager.calls, isEmpty);
      expect(h.bootstrap.refreshCalls, isEmpty);
      expect(h.picks.calls, isEmpty);
    });

    test('loading another manager replaces all previous data', () async {
      final h = _Harness();
      addTearDown(h.cubit.close);
      h.manager.managerResolver = (entryId) => testManager(id: entryId);

      await h.cubit.load(123);
      expect(h.cubit.state.entryId, 123);
      expect(h.cubit.state.manager.data?.id, 123);
      expect(h.cubit.state.gameweek, 7);
      expect(h.cubit.state.hasAnyData, isTrue);

      await h.cubit.load(456);

      final state = h.cubit.state;
      expect(state.entryId, 456);
      expect(state.manager.data?.id, 456);
      expect(state.gameweek, 7);
      expect(state.bootstrap.status, HomeSectionStatus.loaded);
      expect(state.picks.status, HomeSectionStatus.loaded);
      expect(state.stats.status, HomeSectionStatus.loaded);
      expect(state.fixtures.status, HomeSectionStatus.loaded);
      expect(state.leagues.status, HomeSectionStatus.loaded);
      expect(h.manager.calls.map((call) => call.entryId), [123, 456]);
      expect(h.manager.calls.every((call) => !call.refresh), isTrue);
      expect(h.bootstrap.refreshCalls, [false, false]);
      expect(h.picks.calls.map((call) => call.entryId), [123, 456]);
      expect(h.stats.calls, hasLength(2));
      expect(h.home.fixtureCalls, hasLength(2));
      expect(h.home.leaguePageCalls.map((call) => call.leagueId), [1, 1]);
    });

    test('close cancels the live timer and ignores an in-flight poll', () {
      fakeAsync((async) {
        var now = DateTime.utc(2026, 10, 20, 12);
        final h = _Harness(clock: () => now, liveFixture: true);

        unawaited(h.cubit.load(123));
        async.flushMicrotasks();
        expect(h.home.fixtureCalls, hasLength(1));

        final gate = Completer<void>();
        h.home.fixturesGate = gate.future;
        now = now.add(const Duration(seconds: 60));
        async.elapse(const Duration(seconds: 60));
        async.flushMicrotasks();
        expect(h.home.fixtureCalls, hasLength(2));

        unawaited(h.cubit.close());
        async.flushMicrotasks();
        expect(h.cubit.isClosed, isTrue);

        gate.complete();
        async.flushMicrotasks();
        now = now.add(const Duration(minutes: 5));
        async.elapse(const Duration(minutes: 5));
        async.flushMicrotasks();

        expect(h.home.fixtureCalls, hasLength(2));
        expect(h.picks.calls, hasLength(1));
      });
    });

    test(
      'resume waits for app and route, deduplicates, and can run again',
      () async {
        final h = _Harness();
        addTearDown(h.cubit.close);
        await h.cubit.load(123);

        h.cubit.setAppActive(true);
        h.cubit.setRouteActive(true);
        await pumpEventQueue();
        expect(h.manager.calls, hasLength(1));

        h.cubit.setAppActive(false);
        h.cubit.setRouteActive(false);
        h.cubit.setAppActive(true);
        await pumpEventQueue();
        expect(h.manager.calls, hasLength(1));

        final gate = Completer<void>();
        h.manager.gate = gate.future;
        h.cubit.setRouteActive(true);
        await pumpEventQueue();

        expect(h.manager.calls, hasLength(2));
        expect(h.bootstrap.refreshCalls, hasLength(2));

        h.cubit.setAppActive(false);
        h.cubit.setAppActive(true);
        await pumpEventQueue();
        expect(h.manager.calls, hasLength(2));
        expect(h.bootstrap.refreshCalls, hasLength(2));

        gate.complete();
        await pumpEventQueue();

        expect(h.manager.calls, hasLength(2));
        expect(h.manager.calls.last.refresh, isFalse);
        expect(h.bootstrap.refreshCalls, [false, false]);
        expect(h.home.fixtureCalls, hasLength(2));
        expect(h.home.fixtureCalls.last.refresh, isFalse);
        expect(h.picks.calls, hasLength(2));
        expect(h.picks.calls.last.refresh, isFalse);
        expect(h.stats.calls, hasLength(1));
        expect(h.home.leaguePageCalls, hasLength(1));

        h.cubit.setAppActive(false);
        h.cubit.setAppActive(true);
        await pumpEventQueue();

        expect(h.manager.calls, hasLength(3));
        expect(h.home.fixtureCalls, hasLength(3));
        expect(h.picks.calls, hasLength(3));
      },
    );

    test('resume refreshes live fixtures and picks after a finish', () async {
      final h = _Harness(liveFixture: true);
      addTearDown(h.cubit.close);
      await h.cubit.load(123);
      expect(h.home.fixtureCalls.single.refresh, isFalse);
      expect(h.picks.calls.single.refresh, isFalse);

      h.cubit.setAppActive(false);
      h.home.fixturesByGameweek[7] = [
        testFixture(id: 1, started: true, finished: true),
      ];
      h.picks.picks = testPicks(totalPoints: 510);
      h.cubit.setAppActive(true);
      await pumpEventQueue();

      expect(h.home.fixtureCalls, hasLength(2));
      expect(h.home.fixtureCalls.last.refresh, isTrue);
      expect(h.cubit.state.fixtures.data!.single.finished, isTrue);
      expect(h.picks.calls, hasLength(2));
      expect(h.picks.calls.last.refresh, isTrue);
      expect(h.cubit.state.picks.data?.stats.totalPoints, 510);
      expect(h.stats.calls, hasLength(1));
      expect(h.home.leaguePageCalls, hasLength(1));
    });

    test('resume reloads league pages only when league metadata changes', () async {
      final h = _Harness();
      addTearDown(h.cubit.close);
      final firstLeague = privateLeague(1, entryRank: 3, entryLastRank: 4);
      h.manager.manager = testManager(leagues: [firstLeague]);
      h.home.leaguePages[(1, 1)] = testLeaguePage(
        page: 1,
        standings: [
          standing(entryId: 1, rank: 1, totalPoints: 550),
          standing(entryId: 2, rank: 2, totalPoints: 520),
          standing(entryId: 123, rank: 3, totalPoints: 500),
        ],
      );
      await h.cubit.load(123);
      expect(h.home.leaguePageCalls, [
        (leagueId: 1, page: 1, refresh: false),
      ]);

      h.cubit.setAppActive(false);
      h.cubit.setAppActive(true);
      await pumpEventQueue();
      expect(h.home.leaguePageCalls, hasLength(1));

      h.manager.manager = testManager(
        leagues: [firstLeague, privateLeague(2, entryRank: 3)],
      );
      h.home.leaguePages[(2, 1)] = testLeaguePage(
        page: 1,
        standings: [
          standing(entryId: 4, rank: 1, totalPoints: 540),
          standing(entryId: 123, rank: 2, totalPoints: 500),
        ],
      );
      h.cubit.setAppActive(false);
      h.cubit.setAppActive(true);
      await pumpEventQueue();

      final resumedCalls = h.home.leaguePageCalls.skip(1).toList();
      expect(
        resumedCalls.map((call) => (call.leagueId, call.page)).toSet(),
        {(1, 1), (2, 1)},
      );
      expect(resumedCalls.every((call) => !call.refresh), isTrue);

      h.cubit.setAppActive(false);
      h.cubit.setAppActive(true);
      await pumpEventQueue();
      expect(h.home.leaguePageCalls, hasLength(3));
    });

    test('resume handles a gameweek change by reloading gameweek data', () async {
      final h = _Harness();
      addTearDown(h.cubit.close);
      await h.cubit.load(123);
      expect(h.cubit.state.gameweek, 7);

      h.manager.manager = testManager(
        currentEvent: 8,
        leagues: [
          privateLeague(1, entryRank: 3, entryLastRank: 4, rawMemberCount: 20),
        ],
      );
      h.bootstrap.model = testBootstrap(currentEvent: 8);
      h.picks.picks = testPicks(event: 8, totalPoints: 520);
      h.stats.stats = {
        for (var id = 101; id <= 111; id++)
          id: testStats(event: 8, points: 9),
      };
      h.home.fixturesByGameweek[8] = [
        testFixture(id: 2, gameweek: 8, started: false, finished: false),
      ];

      h.cubit.setAppActive(false);
      h.cubit.setAppActive(true);
      await pumpEventQueue();

      final state = h.cubit.state;
      expect(state.gameweek, 8);
      expect(state.manager.data?.currentEvent, 8);
      expect(state.bootstrap.data?.currentEvent, 8);
      expect(state.picks.data?.stats.event, 8);
      expect(state.picks.data?.stats.totalPoints, 520);
      expect(state.fixtures.data?.single.gameweek, 8);
      expect(state.stats.data?.event, 8);
      expect(state.stats.data?.stats, hasLength(11));
      expect(state.captain, isNotNull);
      expect(state.progress, isNotNull);
      expect(h.manager.calls, hasLength(2));
      expect(h.manager.calls.last.refresh, isFalse);
      expect(h.bootstrap.refreshCalls, [false, false]);
      expect(h.picks.calls, hasLength(2));
      expect(h.picks.calls.last.gw, 8);
      expect(h.picks.calls.last.refresh, isFalse);
      expect(h.home.fixtureCalls, hasLength(2));
      expect(h.home.fixtureCalls.last.gameweek, 8);
      expect(h.home.fixtureCalls.last.refresh, isFalse);
      expect(h.stats.calls, hasLength(2));
      expect(h.stats.calls.last.event, 8);
      expect(h.stats.calls.last.refresh, isFalse);
      expect(h.home.leaguePageCalls, hasLength(1));
    });

    test('resume failures retain data quietly and mark it stale', () async {
      final h = _Harness();
      addTearDown(h.cubit.close);
      await h.cubit.load(123);

      final oldManager = h.cubit.state.manager.data;
      final oldBootstrap = h.cubit.state.bootstrap.data;
      final oldPicks = h.cubit.state.picks.data;
      final oldFixtures = h.cubit.state.fixtures.data;

      h.manager.failure = Failure(errMessage: 'manager failed');
      h.bootstrap.failure = Failure(errMessage: 'bootstrap failed');
      h.picks.failure = Failure(errMessage: 'picks failed');
      h.home.fixturesFailure = Failure(errMessage: 'fixtures failed');

      h.cubit.setAppActive(false);
      h.cubit.setAppActive(true);
      await pumpEventQueue();

      final state = h.cubit.state;
      expect(state.manager.data, same(oldManager));
      expect(state.manager.isStale, isTrue);
      expect(state.manager.refreshError, isNull);
      expect(state.bootstrap.data, same(oldBootstrap));
      expect(state.bootstrap.isStale, isTrue);
      expect(state.bootstrap.refreshError, isNull);
      expect(state.fixtures.data, same(oldFixtures));
      expect(state.fixtures.isStale, isTrue);
      expect(state.fixtures.refreshError, isNull);
      expect(state.picks.data, same(oldPicks));
      expect(state.picks.isStale, isTrue);
      expect(state.picks.refreshError, 'picks failed');
      expect(state.leagues.isStale, isTrue);
      expect(state.leagues.refreshError, 'Leagues may be out of date.');

      expect(h.manager.calls, hasLength(2));
      expect(h.manager.calls.last.refresh, isFalse);
      expect(h.bootstrap.refreshCalls, [false, false]);
      expect(h.picks.calls, hasLength(2));
      expect(h.picks.calls.last.refresh, isFalse);
      expect(h.home.fixtureCalls, hasLength(2));
      expect(h.home.fixtureCalls.last.refresh, isFalse);
      expect(h.stats.calls, hasLength(1));
      expect(h.home.leaguePageCalls, hasLength(1));
    });

    test('resume is skipped while refreshAll is in flight', () async {
      final h = _Harness();
      addTearDown(h.cubit.close);
      await h.cubit.load(123);

      final gate = Completer<void>();
      h.manager.gate = gate.future;
      final refresh = h.cubit.refreshAll();
      await pumpEventQueue();
      expect(h.manager.calls, hasLength(2));
      expect(h.cubit.state.isRefreshing, isTrue);

      h.cubit.setAppActive(false);
      h.cubit.setAppActive(true);
      await pumpEventQueue();
      expect(h.manager.calls, hasLength(2));
      expect(h.bootstrap.refreshCalls, [false, true]);

      gate.complete();
      await refresh;

      expect(h.manager.calls, hasLength(2));
      expect(h.bootstrap.refreshCalls, [false, true]);
      expect(h.picks.calls, hasLength(2));
      expect(h.picks.calls.last.refresh, isTrue);
      expect(h.stats.calls, hasLength(2));
      expect(h.stats.calls.last.refresh, isTrue);
      expect(h.home.fixtureCalls, hasLength(2));
      expect(h.home.fixtureCalls.last.refresh, isTrue);
      expect(h.home.leaguePageCalls, hasLength(2));
      expect(h.home.leaguePageCalls.last.refresh, isTrue);
      expect(h.cubit.state.isRefreshing, isFalse);
    });
  });
}

class _Harness {
  _Harness({DateTime Function()? clock, bool liveFixture = false}) {
    manager = FakeManagerRepository(
      testManager(
        leagues: [
          privateLeague(1, entryRank: 3, entryLastRank: 4, rawMemberCount: 20),
        ],
      ),
    );
    bootstrap = FakeBootstrapRepository(testBootstrap());
    picks = FakePicksRepository(testPicks());
    stats = FakePlayerEventHistoryRepository();
    for (var id = 101; id <= 111; id++) {
      stats.stats[id] = testStats(event: 7);
    }
    home = FakeHomeRepository();
    home.fixturesByGameweek[7] = [
      liveFixture
          ? testFixture(id: 1, started: true, finished: false)
          : testFixture(id: 1, started: false, finished: false),
    ];
    home.leaguePages[(1, 1)] = testLeaguePage(
      page: 1,
      standings: [
        standing(entryId: 1, rank: 1, totalPoints: 550),
        standing(entryId: 2, rank: 2, totalPoints: 520),
        standing(entryId: 123, rank: 3, totalPoints: 500),
      ],
    );
    cubit = HomeCubit(
      managerRepository: manager,
      bootstrapRepository: bootstrap,
      picksRepository: picks,
      playerEventHistoryRepository: stats,
      homeRepository: home,
      clock: clock,
    );
  }

  late final FakeManagerRepository manager;
  late final FakeBootstrapRepository bootstrap;
  late final FakePicksRepository picks;
  late final FakePlayerEventHistoryRepository stats;
  late final FakeHomeRepository home;
  late final HomeCubit cubit;
}
