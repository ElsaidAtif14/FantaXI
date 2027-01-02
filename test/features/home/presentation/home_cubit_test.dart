import 'dart:async';

import 'package:fake_async/fake_async.dart';
import 'package:fantasy/core/error/failure.dart';
import 'package:fantasy/features/home/domain/models/effective_captain.dart';
import 'package:fantasy/features/home/presentation/cubit/home_cubit.dart';
import 'package:fantasy/features/home/presentation/cubit/home_state.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/home_test_fakes.dart';

void main() {
  test('loads every section through HomeCubit with required requests', () async {
    final h = _Harness();
    addTearDown(h.cubit.close);

    await h.cubit.load(123);

    final state = h.cubit.state;
    expect(state.entryId, 123);
    expect(state.gameweek, 7);
    expect(state.manager.status, HomeSectionStatus.loaded);
    expect(state.manager.data?.id, 123);
    expect(state.bootstrap.status, HomeSectionStatus.loaded);
    expect(state.picks.status, HomeSectionStatus.loaded);
    expect(state.stats.status, HomeSectionStatus.loaded);
    expect(
      state.stats.data!.stats.keys.toSet(),
      {for (var i = 101; i <= 111; i++) i},
    );
    expect(state.fixtures.status, HomeSectionStatus.loaded);
    expect(state.fixtures.data!.single.id, 1);
    expect(state.leagues.status, HomeSectionStatus.loaded);
    expect(state.leagues.data!.featuredPrivateLeague?.leagueId, 1);
    expect(state.leagues.data!.featuredPrivateLeague?.gapToNextPoints, 20);
    expect(state.captain?.elementId, 101);
    expect(state.captain?.role, EffectiveCaptainRole.captain);
    expect(state.captain?.basePoints, 8);
    expect(state.captain?.adjustedPoints, 16);
    expect(state.progress?.effectiveStartingXI, hasLength(11));

    expect(h.manager.calls.single.entryId, 123);
    expect(h.manager.calls.single.refresh, isFalse);
    expect(h.bootstrap.refreshCalls, [false]);
    expect(h.picks.calls.single.entryId, 123);
    expect(h.picks.calls.single.gw, 7);
    expect(h.picks.calls.single.refresh, isFalse);
    expect(h.stats.calls.single.event, 7);
    expect(h.stats.calls.single.refresh, isFalse);
    expect(h.stats.calls.single.ids, hasLength(11));
    expect(h.home.fixtureCalls.single.gameweek, 7);
    expect(h.home.fixtureCalls.single.refresh, isFalse);
    expect(h.home.leaguePageCalls.single.leagueId, 1);
    expect(h.home.leaguePageCalls.single.page, 1);
    expect(h.home.leaguePageCalls.single.refresh, isFalse);
  });

  test('requests only required private-league standings pages', () async {
    final h = _Harness();
    addTearDown(h.cubit.close);
    h.manager.manager = testManager(
      leagues: [
        privateLeague(1, entryRank: 102),
        privateLeague(2, entryRank: 3),
        systemLeague(314, shortName: 'overall', entryRank: 1000),
        systemLeague(315, shortName: 'region-1', entryRank: 500),
      ],
    );

    await h.cubit.load(123);

    final requested = {
      for (final call in h.home.leaguePageCalls) (call.leagueId, call.page),
    };
    expect(requested, {(1, 1), (1, 3), (2, 1)});
    expect(h.home.leaguePageCalls, hasLength(3));
  });

  test('manager failure keeps other sections independent and retries', () async {
    final h = _Harness();
    addTearDown(h.cubit.close);
    h.manager.failure = Failure(errMessage: 'Manager down');

    await h.cubit.load(123);

    expect(h.cubit.state.manager.status, HomeSectionStatus.error);
    expect(h.cubit.state.manager.error, 'Manager down');
    expect(h.cubit.state.gameweek, 7);
    expect(h.cubit.state.picks.status, HomeSectionStatus.loaded);
    expect(h.cubit.state.fixtures.status, HomeSectionStatus.loaded);
    expect(h.cubit.state.stats.status, HomeSectionStatus.loaded);
    expect(h.cubit.state.leagues.status, HomeSectionStatus.error);
    expect(h.picks.calls, hasLength(1));

    h.manager.failure = null;
    await h.cubit.retry(HomeSectionKind.manager);

    expect(h.cubit.state.manager.status, HomeSectionStatus.loaded);
    expect(h.cubit.state.leagues.status, HomeSectionStatus.loaded);
    expect(h.cubit.state.leagues.data!.featuredPrivateLeague?.leagueId, 1);
    expect(h.picks.calls, hasLength(1));
    expect(h.home.leaguePageCalls.last.refresh, isTrue);
  });

  test('bootstrap failure falls back to manager gameweek and retries', () async {
    final h = _Harness();
    addTearDown(h.cubit.close);
    h.bootstrap.failure = Failure(errMessage: 'Bootstrap down');

    await h.cubit.load(123);

    expect(h.cubit.state.bootstrap.status, HomeSectionStatus.error);
    expect(h.cubit.state.gameweek, 7);
    expect(h.cubit.state.picks.status, HomeSectionStatus.loaded);
    expect(h.cubit.state.fixtures.status, HomeSectionStatus.loaded);
    expect(h.cubit.state.stats.status, HomeSectionStatus.loaded);
    expect(h.cubit.state.leagues.status, HomeSectionStatus.loaded);

    h.bootstrap.failure = null;
    await h.cubit.retry(HomeSectionKind.bootstrap);

    expect(h.cubit.state.bootstrap.status, HomeSectionStatus.loaded);
    expect(h.cubit.state.gameweek, 7);
    expect(h.picks.calls, hasLength(1));
    expect(h.home.fixtureCalls, hasLength(1));
    expect(h.stats.calls, hasLength(1));
  });

  test('missing gameweek marks sections unavailable until retried', () async {
    final h = _Harness();
    addTearDown(h.cubit.close);
    h.manager.failure = Failure(errMessage: 'Manager down');
    h.bootstrap.failure = Failure(errMessage: 'Bootstrap down');

    await h.cubit.load(123);

    expect(h.cubit.state.gameweek, isNull);
    expect(h.cubit.state.manager.status, HomeSectionStatus.error);
    expect(h.cubit.state.bootstrap.status, HomeSectionStatus.error);
    expect(h.cubit.state.picks.status, HomeSectionStatus.error);
    expect(h.cubit.state.fixtures.status, HomeSectionStatus.error);
    expect(h.cubit.state.leagues.status, HomeSectionStatus.error);
    expect(h.picks.calls, isEmpty);
    expect(h.home.fixtureCalls, isEmpty);
    expect(h.stats.calls, isEmpty);

    h.bootstrap.failure = null;
    await h.cubit.retry(HomeSectionKind.bootstrap);

    expect(h.cubit.state.gameweek, 7);
    expect(h.cubit.state.bootstrap.status, HomeSectionStatus.loaded);
    expect(h.cubit.state.picks.status, HomeSectionStatus.loaded);
    expect(h.cubit.state.fixtures.status, HomeSectionStatus.loaded);
    expect(h.cubit.state.stats.status, HomeSectionStatus.loaded);
    expect(h.cubit.state.leagues.status, HomeSectionStatus.error);

    h.manager.failure = null;
    await h.cubit.retry(HomeSectionKind.manager);

    expect(h.cubit.state.manager.status, HomeSectionStatus.loaded);
    expect(h.cubit.state.leagues.status, HomeSectionStatus.loaded);
    expect(h.cubit.state.leagues.data!.featuredPrivateLeague?.leagueId, 1);
  });

  test('picks with mismatched event are rejected and retried', () async {
    final h = _Harness();
    addTearDown(h.cubit.close);
    h.picks.picks = testPicks(event: 6);

    await h.cubit.load(123);

    expect(h.cubit.state.picks.status, HomeSectionStatus.error);
    expect(h.cubit.state.picks.error, contains('does not match gameweek 7'));
    expect(h.stats.calls, isEmpty);
    expect(h.cubit.state.captain, isNull);
    expect(h.cubit.state.progress, isNull);
    expect(h.cubit.state.fixtures.status, HomeSectionStatus.loaded);
    expect(h.cubit.state.leagues.status, HomeSectionStatus.loaded);

    h.picks.picks = testPicks(event: 7);
    await h.cubit.retry(HomeSectionKind.picks);

    expect(h.cubit.state.picks.status, HomeSectionStatus.loaded);
    expect(h.stats.calls, hasLength(1));
    expect(h.stats.calls.single.refresh, isFalse);
    expect(h.cubit.state.captain?.elementId, 101);
    expect(h.cubit.state.progress, isNotNull);
  });

  test('event-mismatched player stats are excluded from derived data', () async {
    final h = _Harness();
    addTearDown(h.cubit.close);
    h.stats.ignoreEventMismatch = true;
    h.stats.stats[101] = testStats(event: 6, points: 99);

    await h.cubit.load(123);

    final state = h.cubit.state;
    expect(state.stats.status, HomeSectionStatus.loaded);
    expect(state.stats.data!.stats.containsKey(101), isFalse);
    expect(state.stats.data!.missingIds, contains(101));
    expect(state.captain?.elementId, 101);
    expect(state.captain?.basePoints, isNull);
    expect(state.captain?.adjustedPoints, isNull);
    expect(state.progress?.hasUnknownPlayerStats, isTrue);
  });

  test('failed refresh preserves all previous data and marks it stale', () async {
    final h = _Harness();
    addTearDown(h.cubit.close);
    await h.cubit.load(123);

    final before = h.cubit.state;
    final oldManager = before.manager.data;
    final oldBootstrap = before.bootstrap.data;
    final oldPicks = before.picks.data;
    final oldStats = before.stats.data!.stats;
    final oldFixtures = before.fixtures.data;
    final oldFeatured = before.leagues.data!.featuredPrivateLeague?.leagueId;

    h.manager.failure = Failure(errMessage: 'manager failed');
    h.bootstrap.failure = Failure(errMessage: 'bootstrap failed');
    h.picks.failure = Failure(errMessage: 'picks failed');
    h.stats.failAll = true;
    h.home.fixturesFailure = Failure(errMessage: 'fixtures failed');
    h.home.failingLeaguePages.add((1, 1));

    await h.cubit.refreshAll();

    final state = h.cubit.state;
    expect(state.isRefreshing, isFalse);
    expect(state.manager.data, same(oldManager));
    expect(state.manager.isStale, isTrue);
    expect(state.manager.refreshError, 'manager failed');
    expect(state.manager.isRefreshing, isFalse);
    expect(state.bootstrap.data, same(oldBootstrap));
    expect(state.bootstrap.isStale, isTrue);
    expect(state.bootstrap.refreshError, 'bootstrap failed');
    expect(state.picks.data, same(oldPicks));
    expect(state.picks.isStale, isTrue);
    expect(state.picks.refreshError, 'picks failed');
    expect(state.stats.data!.stats.keys.toSet(), oldStats.keys.toSet());
    expect(state.stats.isStale, isTrue);
    expect(state.stats.refreshError, isNotNull);
    expect(state.fixtures.data, same(oldFixtures));
    expect(state.fixtures.isStale, isTrue);
    expect(state.fixtures.refreshError, 'fixtures failed');
    expect(state.leagues.data!.featuredPrivateLeague?.leagueId, oldFeatured);
    expect(state.leagues.data!.stalePages, {(1, 1)});
    expect(state.leagues.isStale, isTrue);
    expect(state.leagues.refreshError, isNotNull);

    expect(h.manager.calls.last.refresh, isTrue);
    expect(h.bootstrap.refreshCalls.last, isTrue);
    expect(h.picks.calls.last.refresh, isTrue);
    expect(h.stats.calls.last.refresh, isTrue);
    expect(h.home.fixtureCalls.last.refresh, isTrue);
    expect(h.home.leaguePageCalls.last.refresh, isTrue);
  });

  test('manager-only refresh failure marks retained leagues stale', () async {
    final h = _Harness();
    addTearDown(h.cubit.close);
    await h.cubit.load(123);

    final oldLeagues = h.cubit.state.leagues.data;
    h.manager.failure = Failure(errMessage: 'manager failed');

    await h.cubit.refreshAll();

    final state = h.cubit.state;
    expect(state.manager.data?.id, 123);
    expect(state.manager.isStale, isTrue);
    expect(
      state.leagues.data!.featuredPrivateLeague?.leagueId,
      oldLeagues!.featuredPrivateLeague?.leagueId,
    );
    expect(
      state.leagues.data!.featuredPrivateLeague?.gapToNextPoints,
      oldLeagues.featuredPrivateLeague?.gapToNextPoints,
    );
    expect(state.leagues.isStale, isTrue);
    expect(state.leagues.refreshError, 'manager failed');
    expect(state.leagues.isRefreshing, isFalse);
  });

  test('concurrent refreshAll calls share one refresh', () async {
    final h = _Harness();
    addTearDown(h.cubit.close);
    await h.cubit.load(123);

    final gate = Completer<void>();
    h.manager.gate = gate.future;
    final first = h.cubit.refreshAll();
    final second = h.cubit.refreshAll();
    expect(identical(first, second), isTrue);

    await Future<void>.delayed(Duration.zero);
    expect(h.manager.calls, hasLength(2));
    expect(h.picks.calls, hasLength(1));

    gate.complete();
    await first;

    expect(h.manager.calls, hasLength(2));
    expect(h.picks.calls, hasLength(2));
    expect(h.picks.calls.last.refresh, isTrue);
    expect(h.stats.calls.last.refresh, isTrue);
    expect(h.home.fixtureCalls.last.refresh, isTrue);
    expect(h.home.leaguePageCalls.last.refresh, isTrue);
  });

  test('refresh requested during initial load waits without duplicating', () async {
    final h = _Harness();
    addTearDown(h.cubit.close);

    final gate = Completer<void>();
    h.manager.gate = gate.future;
    final loadFuture = h.cubit.load(123);
    final refreshFuture = h.cubit.refreshAll();
    await Future<void>.delayed(Duration.zero);

    expect(h.manager.calls, hasLength(1));
    expect(h.picks.calls, isEmpty);

    gate.complete();
    await Future.wait([loadFuture, refreshFuture]);

    expect(h.manager.calls, hasLength(2));
    expect(h.manager.calls.last.refresh, isTrue);
    expect(h.picks.calls.where((call) => call.refresh), hasLength(1));
    expect(h.picks.calls, hasLength(2));
  });

  test('stats retry requests only failed player IDs', () async {
    final h = _Harness();
    addTearDown(h.cubit.close);
    h.stats.failedIds = {101, 102};

    await h.cubit.load(123);

    expect(h.cubit.state.stats.status, HomeSectionStatus.loaded);
    expect(h.cubit.state.stats.isStale, isTrue);
    expect(h.cubit.state.stats.data!.failedIds, {101, 102});
    expect(h.cubit.state.stats.data!.stats, hasLength(9));

    h.stats.failedIds = {};
    await h.cubit.retry(HomeSectionKind.stats);

    expect(h.stats.calls, hasLength(2));
    expect(h.stats.calls.last.ids, [101, 102]);
    expect(h.stats.calls.last.refresh, isTrue);
    expect(h.cubit.state.stats.isStale, isFalse);
    expect(h.cubit.state.stats.refreshError, isNull);
    expect(h.cubit.state.stats.data!.failedIds, isEmpty);
    expect(h.cubit.state.stats.data!.stats, hasLength(11));
  });

  test('section retries refresh the requested section only', () async {
    final h = _Harness();
    addTearDown(h.cubit.close);
    await h.cubit.load(123);

    h.home.fixturesByGameweek[7] = [
      testFixture(id: 2, started: false, finished: false),
    ];
    await h.cubit.retry(HomeSectionKind.fixtures);
    expect(h.home.fixtureCalls.last.refresh, isTrue);
    expect(h.cubit.state.fixtures.data!.single.id, 2);

    h.picks.picks = testPicks(event: 7, totalPoints: 510);
    await h.cubit.retry(HomeSectionKind.picks);
    expect(h.picks.calls.last.refresh, isTrue);
    expect(h.stats.calls.last.refresh, isFalse);
    expect(
      h.cubit.state.leagues.data!.featuredPrivateLeague?.userTotalPoints,
      510,
    );

    await h.cubit.retry(HomeSectionKind.bootstrap);
    expect(h.bootstrap.refreshCalls.last, isTrue);

    h.home.leaguePages[(1, 1)] = testLeaguePage(
      page: 1,
      standings: [
        standing(entryId: 1, rank: 1, totalPoints: 560),
        standing(entryId: 2, rank: 2, totalPoints: 530),
        standing(entryId: 123, rank: 3, totalPoints: 500),
      ],
    );
    await h.cubit.retry(HomeSectionKind.leagues);
    expect(h.home.leaguePageCalls.last.refresh, isTrue);
    expect(
      h.cubit.state.leagues.data!.featuredPrivateLeague?.gapToNextPoints,
      20,
    );
  });

  test('stale load responses cannot replace a newer entry', () async {
    final h = _Harness();
    addTearDown(h.cubit.close);
    h.manager.managerResolver = (entryId) => testManager(id: entryId);

    final gate = Completer<void>();
    h.manager.gate = gate.future;
    final firstLoad = h.cubit.load(123);
    await Future<void>.delayed(Duration.zero);
    expect(h.manager.calls, hasLength(1));

    await h.cubit.load(456);
    expect(h.cubit.state.entryId, 456);
    expect(h.cubit.state.manager.data?.id, 456);

    gate.complete();
    await firstLoad;

    expect(h.cubit.state.entryId, 456);
    expect(h.cubit.state.manager.data?.id, 456);
  });

  test('polls live fixtures, refreshes picks on transition, and stops', () {
    fakeAsync((async) {
      var now = DateTime.utc(2026, 10, 20, 12);
      final h = _Harness(clock: () => now, liveFixture: true);

      unawaited(h.cubit.load(123));
      async.flushMicrotasks();

      expect(h.home.fixtureCalls, hasLength(1));
      expect(h.picks.calls, hasLength(1));
      expect(h.stats.calls, hasLength(1));
      expect(h.home.leaguePageCalls, hasLength(1));

      now = now.add(const Duration(seconds: 60));
      async.elapse(const Duration(seconds: 60));
      async.flushMicrotasks();

      expect(h.home.fixtureCalls, hasLength(2));
      expect(h.home.fixtureCalls.last.refresh, isTrue);
      expect(h.picks.calls, hasLength(1));
      expect(h.stats.calls, hasLength(1));
      expect(h.home.leaguePageCalls, hasLength(1));

      h.home.fixturesByGameweek[7] = [
        testFixture(
          id: 1,
          started: true,
          finished: false,
          finishedProvisional: true,
        ),
      ];
      now = now.add(const Duration(seconds: 60));
      async.elapse(const Duration(seconds: 60));
      async.flushMicrotasks();

      expect(h.home.fixtureCalls, hasLength(3));
      expect(h.picks.calls, hasLength(2));
      expect(h.picks.calls.last.refresh, isTrue);
      expect(h.stats.calls, hasLength(1));
      expect(h.home.leaguePageCalls, hasLength(1));

      now = now.add(const Duration(minutes: 10));
      async.elapse(const Duration(minutes: 10));
      async.flushMicrotasks();

      expect(h.home.fixtureCalls, hasLength(3));
      expect(h.picks.calls, hasLength(2));
      expect(h.stats.calls, hasLength(1));

      unawaited(h.cubit.close());
    });
  });

  test('picks safety refresh runs at five minutes while live', () {
    fakeAsync((async) {
      var now = DateTime.utc(2026, 10, 20, 12);
      final h = _Harness(clock: () => now, liveFixture: true);

      unawaited(h.cubit.load(123));
      async.flushMicrotasks();
      expect(h.picks.calls, hasLength(1));

      for (var minute = 1; minute <= 4; minute++) {
        now = now.add(const Duration(minutes: 1));
        async.elapse(const Duration(minutes: 1));
        async.flushMicrotasks();
        expect(h.picks.calls, hasLength(1));
      }

      now = now.add(const Duration(minutes: 1));
      async.elapse(const Duration(minutes: 1));
      async.flushMicrotasks();

      expect(h.picks.calls, hasLength(2));
      expect(h.picks.calls.last.refresh, isTrue);
      expect(h.stats.calls, hasLength(1));

      unawaited(h.cubit.close());
    });
  });

  test('polling pauses when app or route is inactive and resumes', () {
    fakeAsync((async) {
      var now = DateTime.utc(2026, 10, 20, 12);
      final h = _Harness(clock: () => now, liveFixture: true);

      unawaited(h.cubit.load(123));
      async.flushMicrotasks();
      expect(h.home.fixtureCalls, hasLength(1));

      h.cubit.setAppActive(false);
      now = now.add(const Duration(minutes: 5));
      async.elapse(const Duration(minutes: 5));
      async.flushMicrotasks();
      expect(h.home.fixtureCalls, hasLength(1));

      h.cubit.setAppActive(true);
      async.flushMicrotasks();
      expect(h.home.fixtureCalls.length, greaterThan(1));
      final afterResume = h.home.fixtureCalls.length;

      now = now.add(const Duration(seconds: 60));
      async.elapse(const Duration(seconds: 60));
      async.flushMicrotasks();
      expect(h.home.fixtureCalls, hasLength(afterResume + 1));

      h.cubit.setRouteActive(false);
      final beforeRoutePause = h.home.fixtureCalls.length;
      now = now.add(const Duration(minutes: 5));
      async.elapse(const Duration(minutes: 5));
      async.flushMicrotasks();
      expect(h.home.fixtureCalls, hasLength(beforeRoutePause));

      h.cubit.setRouteActive(true);
      async.flushMicrotasks();
      expect(h.home.fixtureCalls.length, greaterThan(beforeRoutePause));

      unawaited(h.cubit.close());
    });
  });

  test('failed poll keeps previous fixtures marked stale and continues', () {
    fakeAsync((async) {
      var now = DateTime.utc(2026, 10, 20, 12);
      final h = _Harness(clock: () => now, liveFixture: true);

      unawaited(h.cubit.load(123));
      async.flushMicrotasks();
      final previous = h.cubit.state.fixtures.data;
      expect(previous, isNotNull);

      h.home.fixturesFailure = Failure(errMessage: 'fixtures down');
      now = now.add(const Duration(seconds: 60));
      async.elapse(const Duration(seconds: 60));
      async.flushMicrotasks();

      expect(h.home.fixtureCalls, hasLength(2));
      expect(h.cubit.state.fixtures.data, same(previous));
      expect(h.cubit.state.fixtures.isStale, isTrue);

      h.home.fixturesFailure = null;
      now = now.add(const Duration(seconds: 60));
      async.elapse(const Duration(seconds: 60));
      async.flushMicrotasks();

      expect(h.home.fixtureCalls, hasLength(3));
      expect(h.cubit.state.fixtures.isStale, isFalse);

      unawaited(h.cubit.close());
    });
  });

  test('overlapping poll ticks do not duplicate fixture requests', () {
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

      now = now.add(const Duration(seconds: 60));
      async.elapse(const Duration(seconds: 60));
      async.flushMicrotasks();
      expect(h.home.fixtureCalls, hasLength(2));

      gate.complete();
      async.flushMicrotasks();
      now = now.add(const Duration(seconds: 60));
      async.elapse(const Duration(seconds: 60));
      async.flushMicrotasks();
      expect(h.home.fixtureCalls, hasLength(3));

      unawaited(h.cubit.close());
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
