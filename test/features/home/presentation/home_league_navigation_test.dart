import 'package:dartz/dartz.dart';
import 'package:fantasy/core/di/injection.dart';
import 'package:fantasy/core/error/failure.dart';
import 'package:fantasy/core/router/app_router.dart';
import 'package:fantasy/core/theme/app_theme_colors.dart';
import 'package:fantasy/features/home/presentation/cubit/home_cubit.dart';
import 'package:fantasy/features/home/presentation/widgets/home_body.dart';
import 'package:fantasy/features/league/data/models/league_response_model.dart';
import 'package:fantasy/features/league/domain/repositories/league_repository.dart';
import 'package:fantasy/features/league/presentation/cubit/league_cubit.dart';
import 'package:fantasy/features/league/presentation/pages/league_screen.dart';
import 'package:fantasy/features/manager/data/models/league_model.dart';
import 'package:fantasy/shared/cubit/dock_cubit.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../support/home_test_fakes.dart';

void main() {
  setUp(() async {
    await sl.reset();
    SharedPreferences.setMockInitialValues({'entry_id': 123});
  });

  tearDown(() async => sl.reset());

  testWidgets('tapping a private league card opens /league/{actualLeagueId}', (
    tester,
  ) async {
    final h = _Harness(leagues: [privateLeague(42, entryRank: 3)]);
    await _pumpHome(tester, h);

    await h.cubit.load(123);
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('home_private_league_card_42')));
    await tester.pumpAndSettle();

    expect(h.leagueRepository.calls, [42]);
    expect(find.byType(LeagueScreen), findsOneWidget);
    expect(find.text('League 42'), findsOneWidget);
    expect(
      GoRouterState.of(tester.element(find.byType(LeagueScreen))).uri.path,
      '/league/42',
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'tapping Worldwide and National cards passes each actual league ID',
    (tester) async {
      final h = _Harness(
        leagues: [
          privateLeague(1, entryRank: 3),
          systemLeague(314, name: 'Overall', shortName: 'overall'),
          systemLeague(315, name: 'Egypt', shortName: 'region-1'),
        ],
      );
      final router = await _pumpHome(tester, h);

      await h.cubit.load(123);
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('home_global_league_card_314')));
      await tester.pumpAndSettle();

      expect(h.leagueRepository.calls, [314]);
      expect(find.byType(LeagueScreen), findsOneWidget);
      expect(find.text('League 314'), findsOneWidget);
      expect(
        GoRouterState.of(tester.element(find.byType(LeagueScreen))).uri.path,
        '/league/314',
      );

      router.pop();
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('home_global_league_card_315')));
      await tester.pumpAndSettle();

      expect(h.leagueRepository.calls, [314, 315]);
      expect(find.byType(LeagueScreen), findsOneWidget);
      expect(find.text('League 315'), findsOneWidget);
      expect(
        GoRouterState.of(tester.element(find.byType(LeagueScreen))).uri.path,
        '/league/315',
      );
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('invalid league IDs do not trigger navigation', (tester) async {
    final h = _Harness(
      leagues: [
        privateLeague(0, name: 'Invalid private'),
        systemLeague(0, name: 'Invalid global', shortName: 'overall'),
      ],
    );
    final router = await _pumpHome(tester, h);

    await h.cubit.load(123);
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('home_private_league_card_0')));
    await tester.pumpAndSettle();
    expect(h.leagueRepository.calls, isEmpty);
    expect(find.byType(LeagueScreen), findsNothing);
    expect(router.routerDelegate.currentConfiguration.uri.path, '/home');

    await tester.tap(find.byKey(const Key('home_global_league_card_0')));
    await tester.pumpAndSettle();
    expect(h.leagueRepository.calls, isEmpty);
    expect(find.byType(LeagueScreen), findsNothing);
    expect(router.routerDelegate.currentConfiguration.uri.path, '/home');
    expect(tester.takeException(), isNull);
  });

  testWidgets('private league carousel still scrolls without navigating', (
    tester,
  ) async {
    final h = _Harness(
      leagues: [
        privateLeague(42, entryRank: 3),
        privateLeague(43, entryRank: 5),
      ],
    );
    final router = await _pumpHome(tester, h, size: const Size(390, 2000));

    await h.cubit.load(123);
    await tester.pumpAndSettle();

    await tester.drag(
      find.byKey(const Key('home_private_leagues_carousel')),
      const Offset(-200, 0),
    );
    await tester.pumpAndSettle();

    final scrollable = tester.state<ScrollableState>(
      find.descendant(
        of: find.byKey(const Key('home_private_leagues_carousel')),
        matching: find.byType(Scrollable),
      ),
    );
    expect(scrollable.position.pixels, greaterThan(0));
    expect(h.leagueRepository.calls, isEmpty);
    expect(find.byType(LeagueScreen), findsNothing);
    expect(router.routerDelegate.currentConfiguration.uri.path, '/home');
    expect(tester.takeException(), isNull);
  });
}

Future<GoRouter> _pumpHome(
  WidgetTester tester,
  _Harness h, {
  Size size = const Size(1200, 2400),
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);

  final router = GoRouter(
    initialLocation: '/home',
    routes: [
      GoRoute(path: '/home', builder: (_, _) => const HomeBody(managerId: 123)),
      GoRoute(
        path: AppRouter.league,
        builder: (context, state) {
          final id = int.parse(state.pathParameters['id']!);
          return LeagueScreen(leagueId: id);
        },
      ),
    ],
  );
  addTearDown(router.dispose);

  await tester.pumpWidget(
    MaterialApp.router(
      theme: ThemeData(
        useMaterial3: true,
        extensions: const [AppThemeColors.light],
      ),
      routerConfig: router,
      builder:
          (context, child) => MultiBlocProvider(
            providers: [
              BlocProvider(create: (_) => DockCubit()),
              BlocProvider.value(value: h.cubit),
            ],
            child: child!,
          ),
    ),
  );
  await tester.pump();
  return router;
}

class _Harness {
  _Harness({required List<LeagueModel> leagues}) {
    manager = FakeManagerRepository(testManager(leagues: leagues));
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
    leagueRepository = _FakeLeagueRepository();
    sl.registerFactory<LeagueCubit>(() => LeagueCubit(leagueRepository));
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
  late final _FakeLeagueRepository leagueRepository;
  late final HomeCubit cubit;
}

class _FakeLeagueRepository implements LeagueRepository {
  final calls = <int>[];

  @override
  Future<Either<Failure, LeagueResponseModel>> getLeagueStandings(
    int leagueId, {
    int page = 1,
  }) async {
    calls.add(leagueId);
    return Right(
      LeagueResponseModel(
        league: LeagueDetails(id: leagueId, name: 'League $leagueId'),
        standings: [
          LeagueStanding(
            id: 1,
            entryId: 123,
            playerName: 'Test Manager',
            teamName: 'Test FC',
            rank: 1,
            lastRank: 2,
            eventTotal: 50,
            totalPoints: 500,
          ),
        ],
        lastUpdated: '2026-10-20T12:00:00Z',
        hasNextPage: false,
      ),
    );
  }
}
