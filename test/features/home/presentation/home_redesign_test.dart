import 'dart:async';

import 'package:fantasy/core/error/failure.dart';
import 'package:fantasy/core/theme/app_theme_colors.dart';
import 'package:fantasy/features/bootstrap/data/models/player_model.dart';
import 'package:fantasy/features/home/presentation/cubit/home_cubit.dart';
import 'package:fantasy/features/home/presentation/widgets/home_body.dart';
import 'package:fantasy/features/manager/data/models/league_model.dart';
import 'package:fantasy/features/picks/data/models/gameweek_picks_model.dart';
import 'package:fantasy/shared/cubit/dock_cubit.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/home_test_fakes.dart';

void main() {
  testWidgets(
    'active HomeBody renders the five Batch 3 sections in exact order with real data',
    (tester) async {
      final h = _Harness();
      addTearDown(h.cubit.close);
      await _pumpHome(tester, h.cubit, managerId: 123);
      await h.cubit.load(123);
      await tester.pumpAndSettle();

      const orderedKeys = [
        Key('home_hero_section'),
        Key('home_gameweek_progress'),
        Key('home_captain_spotlight'),
        Key('home_private_leagues'),
        Key('home_global_national_leagues'),
      ];
      final positions = <double>[];
      for (final key in orderedKeys) {
        expect(find.byKey(key), findsOneWidget, reason: '$key must render');
        positions.add(tester.getTopLeft(find.byKey(key)).dy);
      }
      for (var i = 1; i < positions.length; i++) {
        expect(
          positions[i],
          greaterThan(positions[i - 1]),
          reason:
              'section order must be hero → progress → captain → private → global',
        );
      }
      expect(find.text('HomeStatsGrid'), findsNothing);
      expect(find.text('Top performers'), findsNothing);

      // Hero: real manager fields and original mascot assets.
      expect(find.text('Test FC'), findsOneWidget);
      expect(find.text('Test Manager'), findsOneWidget);
      expect(find.text('500'), findsOneWidget);
      expect(find.text('+50 pts (GW7)'), findsOneWidget);
      expect(find.textContaining('Avg: 71.4 / GW'), findsOneWidget);
      expect(find.text('10.0K'), findsOneWidget);
      expect(find.text('£100.5m'), findsOneWidget);
      expect(find.text('£1.5m'), findsOneWidget);
      expect(find.text('NO LIVE MATCHES'), findsOneWidget);
      expect(find.byKey(const Key('home_hero_rank_mascot')), findsOneWidget);
      expect(
        find.byKey(const Key('home_hero_team_value_mascot')),
        findsOneWidget,
      );
      expect(find.byKey(const Key('home_hero_bank_mascot')), findsOneWidget);

      // Gameweek progress: effective XI dots and derived progress text.
      expect(
        find.byKey(const Key('home_progress_played_count')),
        findsOneWidget,
      );
      expect(find.text('11/11 PLAYED'), findsOneWidget);
      for (var id = 101; id <= 111; id++) {
        expect(find.byKey(Key('gw_progress_dot_$id')), findsOneWidget);
      }
      expect(find.textContaining('Captain: Player #101 (C)'), findsOneWidget);

      // Captain spotlight: effective captain points from derived state.
      expect(find.byKey(const Key('home_captain_card')), findsOneWidget);
      expect(find.byKey(const Key('home_captain_initial')), findsOneWidget);
      expect(find.text('16 pts'), findsOneWidget);
      expect(find.text('8 × 2 captain'), findsOneWidget);

      // Private leagues: verified enrichment and featured gating.
      expect(
        find.byKey(const Key('home_private_league_card_1')),
        findsOneWidget,
      );
      expect(
        find.byKey(const Key('home_private_league_featured_1')),
        findsOneWidget,
      );
      expect(find.text('Private 1'), findsOneWidget);
      expect(find.text('3'), findsOneWidget);
      expect(find.text('500 pts'), findsWidgets);
      expect(find.text('▲ +1'), findsOneWidget);
      expect(find.text('20 pts to #2'), findsOneWidget);
      expect(find.text('Leader: Team 1'), findsOneWidget);
      expect(find.text('550 pts'), findsOneWidget);
      expect(
        find.byKey(const Key('home_private_league_members_1')),
        findsNothing,
      );

      // Global/national: truthful empty state when no official leagues exist.
      expect(
        find.byKey(const Key('home_global_leagues_empty')),
        findsOneWidget,
      );
      expect(find.text('0 Leagues'), findsOneWidget);
    },
  );

  testWidgets(
    'HomeBody separates worldwide, national, and unclassified official leagues',
    (tester) async {
      final h = _Harness();
      addTearDown(h.cubit.close);
      h.manager.manager = testManager(
        leagues: [
          privateLeague(1, entryRank: 3, entryLastRank: 4),
          LeagueModel(
            id: 314,
            name: 'Overall',
            rank: 40400,
            lastRank: 42200,
            percentile: 0,
            leagueType: 's',
            shortName: 'overall',
            rawPercentileRank: 95,
            rawMemberCount: 999,
          ),
          LeagueModel(
            id: 315,
            name: 'Egypt',
            rank: 500,
            lastRank: 490,
            percentile: 0,
            leagueType: 's',
            shortName: 'region-1',
            rawPercentileRank: 95,
          ),
          LeagueModel(
            id: 316,
            name: 'Event League',
            rank: null,
            lastRank: 0,
            percentile: 0,
            leagueType: 's',
            shortName: 'event-1',
          ),
        ],
      );
      await _pumpHome(tester, h.cubit, managerId: 123);
      await h.cubit.load(123);
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('home_worldwide_leagues')), findsOneWidget);
      expect(find.byKey(const Key('home_national_leagues')), findsOneWidget);
      expect(
        find.byKey(const Key('home_unclassified_leagues')),
        findsOneWidget,
      );
      expect(
        find.byKey(const Key('home_unclassified_leagues_note')),
        findsOneWidget,
      );
      expect(find.byKey(const Key('home_global_league_card_1')), findsNothing);

      final worldwideY =
          tester.getTopLeft(find.byKey(const Key('home_worldwide_leagues'))).dy;
      final nationalY =
          tester.getTopLeft(find.byKey(const Key('home_national_leagues'))).dy;
      final otherY =
          tester
              .getTopLeft(find.byKey(const Key('home_unclassified_leagues')))
              .dy;
      expect(worldwideY, lessThan(nationalY));
      expect(nationalY, lessThan(otherY));

      final worldwideCard = find.byKey(
        const Key('home_global_league_card_314'),
      );
      final nationalCard = find.byKey(const Key('home_global_league_card_315'));
      final otherCard = find.byKey(const Key('home_global_league_card_316'));
      expect(worldwideCard, findsOneWidget);
      expect(nationalCard, findsOneWidget);
      expect(otherCard, findsOneWidget);

      expect(
        find.descendant(of: worldwideCard, matching: find.text('WORLDWIDE')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: nationalCard, matching: find.text('NATIONAL')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: otherCard, matching: find.text('OFFICIAL')),
        findsOneWidget,
      );

      expect(
        tester
            .widget<Text>(find.byKey(const Key('home_global_league_rank_314')))
            .data,
        '40.4K',
      );
      expect(
        tester
            .widget<Text>(find.byKey(const Key('home_global_league_meta_314')))
            .data,
        'YOUR RANK 40.4K • Top 95% Percentile',
      );
      expect(
        tester
            .widget<Text>(
              find.byKey(const Key('home_global_league_movement_314')),
            )
            .data,
        '▲ +1.8K',
      );
      expect(
        tester
            .widget<Text>(
              find.byKey(const Key('home_global_league_points_314')),
            )
            .data,
        '500 pts',
      );
      expect(
        tester
            .widget<Text>(
              find.byKey(const Key('home_global_league_movement_315')),
            )
            .data,
        '▼ -10',
      );
      expect(
        tester
            .widget<Text>(find.byKey(const Key('home_global_league_rank_316')))
            .data,
        '—',
      );
      expect(
        tester
            .widget<Text>(find.byKey(const Key('home_global_league_meta_316')))
            .data,
        'YOUR RANK — • Percentile unavailable',
      );
      expect(
        find.byKey(const Key('home_global_league_movement_316')),
        findsNothing,
      );
      expect(find.textContaining('999'), findsNothing);
    },
  );

  testWidgets('HomeBody renders vice-captain fallback, chip, and player name', (
    tester,
  ) async {
    final h = _Harness();
    addTearDown(h.cubit.close);
    h.bootstrap.model = testBootstrap(
      players: [
        _player(id: 101, webName: 'Haaland', team: 1),
        _player(id: 102, webName: 'Palmer', team: 2),
      ],
    );
    h.picks.picks = GameWeekPicksModel(
      activeChip: 'free_hit',
      autoSubs: const [],
      picks: [
        TeamPick(
          element: 101,
          position: 1,
          multiplier: 1,
          isCaptain: true,
          isViceCaptain: false,
          elementType: 4,
        ),
        TeamPick(
          element: 102,
          position: 2,
          multiplier: 2,
          isCaptain: false,
          isViceCaptain: true,
          elementType: 3,
        ),
        for (var i = 3; i <= 11; i++)
          TeamPick(
            element: 100 + i,
            position: i,
            multiplier: 1,
            isCaptain: false,
            isViceCaptain: false,
            elementType: 3,
          ),
      ],
      stats: testPicks().stats,
    );
    h.stats.stats[101] = testStats(event: 7, points: 3);
    h.stats.stats[102] = testStats(event: 7, points: 6);
    h.home.fixturesByGameweek[7] = [
      testFixture(id: 1, started: true, finished: false),
    ];

    await _pumpHome(tester, h.cubit, managerId: 123);
    await h.cubit.load(123);
    await tester.pumpAndSettle();

    expect(find.text('LIVE'), findsOneWidget);
    expect(find.text('Palmer'), findsOneWidget);
    expect(find.text('×2 VICE CAPTAIN BONUS'), findsOneWidget);
    expect(find.text('12 pts'), findsOneWidget);
    expect(find.text('6 × 2 vice captain'), findsOneWidget);
    expect(
      find.descendant(
        of: find.byKey(const Key('home_captain_badge')),
        matching: find.text('V'),
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: find.byKey(const Key('home_captain_badge')),
        matching: find.text('C'),
      ),
      findsNothing,
    );
    expect(find.byKey(const Key('home_captain_chip')), findsOneWidget);
    expect(find.text('Free Hit'), findsOneWidget);
    expect(find.text('Active chip: Free Hit'), findsOneWidget);
    expect(
      tester
          .widget<Text>(find.byKey(const Key('home_captain_fixture_status')))
          .data,
      "ARS vs CHE • 60' Live",
    );
    expect(find.textContaining('Captain: Palmer (V)'), findsOneWidget);
  });

  testWidgets(
    'refresh button calls HomeCubit.refreshAll and preserves content',
    (tester) async {
      final h = _Harness();
      addTearDown(h.cubit.close);
      await _pumpHome(tester, h.cubit, managerId: 123);
      await h.cubit.load(123);
      await tester.pumpAndSettle();

      final gate = Completer<void>();
      h.manager.gate = gate.future;
      await tester.tap(find.byKey(const Key('home_hero_refresh')));
      await tester.pump();

      expect(h.manager.calls.last.refresh, isTrue);
      expect(find.text('Test FC'), findsOneWidget);
      expect(find.byKey(const Key('home_hero_section')), findsOneWidget);
      expect(find.byKey(const Key('home_hero_notice')), findsOneWidget);
      expect(
        find.byKey(const Key('home_progress_played_count')),
        findsOneWidget,
      );
      expect(find.byKey(const Key('home_captain_card')), findsOneWidget);
      expect(
        find.byKey(const Key('home_private_league_card_1')),
        findsOneWidget,
      );

      gate.complete();
      await tester.pumpAndSettle();

      expect(h.picks.calls.last.refresh, isTrue);
      expect(h.home.fixtureCalls.last.refresh, isTrue);
      expect(h.home.leaguePageCalls.last.refresh, isTrue);
      expect(find.byKey(const Key('home_hero_notice')), findsNothing);
      expect(find.text('Test FC'), findsOneWidget);
      expect(find.byKey(const Key('home_captain_card')), findsOneWidget);
      expect(
        find.byKey(const Key('home_private_league_card_1')),
        findsOneWidget,
      );
    },
  );

  testWidgets('captain unknown points are rendered as pending, never zero', (
    tester,
  ) async {
    final h = _Harness();
    addTearDown(h.cubit.close);
    h.stats.stats.remove(101);
    await _pumpHome(tester, h.cubit, managerId: 123);
    await h.cubit.load(123);
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('home_captain_card')), findsOneWidget);
    expect(
      tester.widget<Text>(find.byKey(const Key('home_captain_points'))).data,
      '—',
    );
    expect(
      tester.widget<Text>(find.byKey(const Key('home_captain_breakdown'))).data,
      'Points pending',
    );
    expect(find.text('0 pts'), findsNothing);
  });

  testWidgets(
    'failed player stats show captain notice and retry independently',
    (tester) async {
      final h = _Harness();
      addTearDown(h.cubit.close);
      h.stats.failAll = true;
      await _pumpHome(tester, h.cubit, managerId: 123);
      await h.cubit.load(123);
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('home_captain_card')), findsOneWidget);
      expect(
        tester.widget<Text>(find.byKey(const Key('home_captain_points'))).data,
        '—',
      );
      expect(
        find.byKey(const Key('home_captain_stats_notice')),
        findsOneWidget,
      );
      expect(
        find.byKey(const Key('home_progress_stats_notice')),
        findsOneWidget,
      );

      h.stats.failAll = false;
      await tester.tap(
        find.descendant(
          of: find.byKey(const Key('home_captain_stats_notice')),
          matching: find.text('Retry'),
        ),
      );
      await tester.pumpAndSettle();

      expect(h.stats.calls.last.refresh, isTrue);
      expect(find.byKey(const Key('home_captain_stats_notice')), findsNothing);
      expect(
        tester.widget<Text>(find.byKey(const Key('home_captain_points'))).data,
        '16 pts',
      );
    },
  );

  testWidgets('official groups keep independent empty coverage', (
    tester,
  ) async {
    final h = _Harness();
    addTearDown(h.cubit.close);
    h.manager.manager = testManager(
      leagues: [
        privateLeague(1, entryRank: 3, entryLastRank: 4),
        LeagueModel(
          id: 314,
          name: 'Overall',
          rank: 40400,
          lastRank: 42200,
          percentile: 0,
          leagueType: 's',
          shortName: 'overall',
          rawPercentileRank: 95,
        ),
      ],
    );
    await _pumpHome(tester, h.cubit, managerId: 123);
    await h.cubit.load(123);
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('home_worldwide_leagues')), findsOneWidget);
    expect(find.byKey(const Key('home_national_leagues')), findsNothing);
    expect(
      find.byKey(const Key('home_national_leagues_empty')),
      findsOneWidget,
    );
    expect(find.byKey(const Key('home_global_leagues_empty')), findsNothing);
  });

  testWidgets('failed private-league page degrades independently and retries', (
    tester,
  ) async {
    final h = _Harness();
    addTearDown(h.cubit.close);
    h.home.failingLeaguePages.add((1, 1));
    await _pumpHome(tester, h.cubit, managerId: 123);
    await h.cubit.load(123);
    await tester.pumpAndSettle();

    // Other sections stay healthy while leagues are partial.
    expect(find.byKey(const Key('home_hero_section')), findsOneWidget);
    expect(find.byKey(const Key('home_gameweek_progress')), findsOneWidget);
    expect(find.byKey(const Key('home_captain_card')), findsOneWidget);
    expect(
      find.byKey(const Key('home_private_leagues_notice')),
      findsOneWidget,
    );
    expect(
      find.text('Some private league standings could not be loaded.'),
      findsOneWidget,
    );
    expect(
      find.byKey(const Key('home_private_league_featured_1')),
      findsNothing,
    );
    expect(
      find.byKey(const Key('home_private_league_partial_1')),
      findsOneWidget,
    );
    expect(find.text('20 pts to #2'), findsNothing);
    expect(
      tester
          .widget<Text>(find.byKey(const Key('home_private_league_gap_1')))
          .data,
      '—',
    );

    h.home.failingLeaguePages.clear();
    await tester.tap(
      find.descendant(
        of: find.byKey(const Key('home_private_leagues_notice')),
        matching: find.text('Retry'),
      ),
    );
    await tester.pumpAndSettle();

    expect(h.home.leaguePageCalls.last.refresh, isTrue);
    expect(find.byKey(const Key('home_private_leagues_notice')), findsNothing);
    expect(
      find.byKey(const Key('home_private_league_featured_1')),
      findsOneWidget,
    );
    expect(find.text('20 pts to #2'), findsOneWidget);
  });

  testWidgets(
    'failed picks are isolated and retried from the progress section',
    (tester) async {
      final h = _Harness();
      addTearDown(h.cubit.close);
      h.picks.failure = Failure(errMessage: 'Picks offline');
      await _pumpHome(tester, h.cubit, managerId: 123);
      await h.cubit.load(123);
      await tester.pumpAndSettle();

      expect(find.text('Test FC'), findsOneWidget);
      expect(find.byKey(const Key('home_progress_error')), findsOneWidget);
      expect(find.byKey(const Key('home_captain_error')), findsOneWidget);
      expect(
        find.byKey(const Key('home_private_league_card_1')),
        findsOneWidget,
      );

      h.picks.failure = null;
      await tester.tap(
        find.descendant(
          of: find.byKey(const Key('home_progress_error')),
          matching: find.text('Try again'),
        ),
      );
      await tester.pumpAndSettle();

      expect(h.picks.calls.last.refresh, isTrue);
      expect(find.byKey(const Key('home_progress_error')), findsNothing);
      expect(find.text('11/11 PLAYED'), findsOneWidget);
      expect(find.byKey(const Key('home_captain_card')), findsOneWidget);
    },
  );

  testWidgets(
    'HomeBody renders cleanly across phone, tablet, and desktop widths',
    (tester) async {
      for (final width in [320.0, 390.0, 768.0, 1200.0]) {
        final h = _Harness();
        addTearDown(h.cubit.close);
        await _pumpHome(
          tester,
          h.cubit,
          managerId: 123,
          size: Size(width, 4000),
        );
        await h.cubit.load(123);
        await tester.pumpAndSettle();

        expect(find.byKey(const Key('home_hero_section')), findsOneWidget);
        expect(find.byKey(const Key('home_gameweek_progress')), findsOneWidget);
        expect(find.byKey(const Key('home_captain_spotlight')), findsOneWidget);
        expect(find.byKey(const Key('home_private_leagues')), findsOneWidget);
        expect(
          find.byKey(const Key('home_global_national_leagues')),
          findsOneWidget,
        );
        expect(tester.takeException(), isNull, reason: 'no overflow at $width');
      }
    },
  );

  testWidgets(
    'HomeBody follows Light, Dark, and System brightness via HomeTheme',
    (tester) async {
      final h = _Harness();
      addTearDown(h.cubit.close);
      await h.cubit.load(123);

      tester.view.physicalSize = const Size(1200, 2400);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      Widget app({required ThemeMode mode}) => MaterialApp(
        theme: ThemeData(
          useMaterial3: true,
          brightness: Brightness.light,
          extensions: const [AppThemeColors.light],
        ),
        darkTheme: ThemeData(
          useMaterial3: true,
          brightness: Brightness.dark,
          extensions: const [AppThemeColors.dark],
        ),
        themeMode: mode,
        home: MultiBlocProvider(
          providers: [
            BlocProvider(create: (_) => DockCubit()),
            BlocProvider.value(value: h.cubit),
          ],
          child: const HomeBody(managerId: 123),
        ),
      );

      await tester.pumpWidget(app(mode: ThemeMode.light));
      await tester.pumpAndSettle();
      expect(
        tester.widget<Text>(find.text('Test FC')).style?.color,
        isNot(const Color(0xFFFFFFFF)),
      );
      expect(
        tester.widget<Scaffold>(find.byType(Scaffold).first).backgroundColor,
        const Color(0xFFF6F7FB),
      );

      await tester.pumpWidget(app(mode: ThemeMode.dark));
      await tester.pumpAndSettle();
      expect(
        tester.widget<Text>(find.text('Test FC')).style?.color,
        const Color(0xFFFFFFFF),
      );
      expect(
        tester.widget<Scaffold>(find.byType(Scaffold).first).backgroundColor,
        const Color(0xFF07080D),
      );

      tester.platformDispatcher.platformBrightnessTestValue = Brightness.dark;
      addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
      await tester.pumpWidget(app(mode: ThemeMode.system));
      await tester.pumpAndSettle();
      expect(
        tester.widget<Scaffold>(find.byType(Scaffold).first).backgroundColor,
        const Color(0xFF07080D),
      );

      tester.platformDispatcher.platformBrightnessTestValue = Brightness.light;
      await tester.pumpAndSettle();
      expect(
        tester.widget<Scaffold>(find.byType(Scaffold).first).backgroundColor,
        const Color(0xFFF6F7FB),
      );
    },
  );
}

Future<void> _pumpHome(
  WidgetTester tester,
  HomeCubit cubit, {
  int? managerId,
  Size size = const Size(1200, 2400),
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  await tester.pumpWidget(
    MaterialApp(
      theme: ThemeData(
        useMaterial3: true,
        extensions: const [AppThemeColors.light],
      ),
      home: MultiBlocProvider(
        providers: [
          BlocProvider(create: (_) => DockCubit()),
          BlocProvider.value(value: cubit),
        ],
        child: HomeBody(managerId: managerId),
      ),
    ),
  );
  await tester.pump();
}

PlayerModel _player({
  required int id,
  required String webName,
  required int team,
}) {
  return PlayerModel(
    id: id,
    firstName: webName,
    secondName: 'Test',
    webName: webName,
    team: team,
    elementType: 3,
    nowCost: 80,
    photo: '',
    form: 5,
    totalPoints: 50,
    status: 'a',
    news: '',
    eventPoints: 6,
    selectedByPercent: '10',
    minutes: 90,
    goalsScored: 1,
    assists: 1,
    cleanSheets: 0,
    bonus: 0,
  );
}

class _Harness {
  _Harness() {
    manager = FakeManagerRepository(
      testManager(leagues: [privateLeague(1, entryRank: 3, entryLastRank: 4)]),
    );
    bootstrap = FakeBootstrapRepository(testBootstrap());
    picks = FakePicksRepository(testPicks());
    stats = FakePlayerEventHistoryRepository();
    for (var id = 101; id <= 111; id++) {
      stats.stats[id] = testStats(event: 7);
    }
    home = FakeHomeRepository();
    home.fixturesByGameweek[7] = [
      testFixture(id: 1, started: false, finished: false),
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
    );
  }

  late final FakeManagerRepository manager;
  late final FakeBootstrapRepository bootstrap;
  late final FakePicksRepository picks;
  late final FakePlayerEventHistoryRepository stats;
  late final FakeHomeRepository home;
  late final HomeCubit cubit;
}
