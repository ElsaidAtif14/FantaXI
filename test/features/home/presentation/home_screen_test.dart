import 'package:fantasy/core/di/injection.dart';
import 'package:fantasy/core/theme/app_theme_colors.dart';
import 'package:fantasy/features/home/presentation/cubit/home_cubit.dart';
import 'package:fantasy/features/home/presentation/pages/home_screen.dart';
import 'package:fantasy/shared/cubit/dock_cubit.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../support/home_test_fakes.dart';

void main() {
  setUp(() async {
    await sl.reset();
    SharedPreferences.setMockInitialValues({'entry_id': 123});
  });

  tearDown(() async => sl.reset());

  testWidgets('HomeScreen loads the stored manager and closes its cubit', (
    tester,
  ) async {
    final h = _Harness();
    sl.registerFactory<HomeCubit>(() => h.cubit);
    tester.view.physicalSize = const Size(1200, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData(
          useMaterial3: true,
          extensions: const [AppThemeColors.light],
        ),
        home: BlocProvider(
          create: (_) => DockCubit(),
          child: const HomeScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(h.manager.calls.single.entryId, 123);
    expect(find.text('Test FC'), findsOneWidget);
    expect(find.byKey(const Key('home_hero_section')), findsOneWidget);
    expect(find.byKey(const Key('home_gameweek_progress')), findsOneWidget);
    expect(find.byKey(const Key('home_captain_spotlight')), findsOneWidget);
    expect(find.byKey(const Key('home_private_leagues')), findsOneWidget);
    expect(
      find.byKey(const Key('home_global_national_leagues')),
      findsOneWidget,
    );

    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    await tester.pump();
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pumpAndSettle();
    expect(find.text('Test FC'), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
    expect(h.cubit.isClosed, isTrue);
  });
}

class _Harness {
  _Harness() {
    manager = FakeManagerRepository(testManager());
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
