import 'package:fantasy/core/theme/app_theme_colors.dart';
import 'package:fantasy/core/theme/theme_cubit.dart';
import 'package:fantasy/features/home/presentation/cubit/home_cubit.dart';
import 'package:fantasy/features/home/presentation/widgets/home_body.dart';
import 'package:fantasy/shared/cubit/dock_cubit.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:hydrated_bloc/hydrated_bloc.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../support/home_test_fakes.dart';

void main() {
  late _MemoryStorage storage;
  late ThemeCubit themeCubit;

  setUp(() async {
    storage = _MemoryStorage();
    HydratedBloc.storage = storage;
    themeCubit = ThemeCubit();
    SharedPreferences.setMockInitialValues({'entry_id': 123});
  });

  tearDown(() async {
    await themeCubit.close();
    await storage.close();
    HydratedBloc.storage = null;
  });

  testWidgets(
    'settings sheet opens from manager action without ListTile assertion and changes theme',
    (tester) async {
      final h = _Harness();
      addTearDown(h.cubit.close);
      await h.cubit.load(123);

      await _pumpHome(tester, h.cubit, themeCubit);
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('home_hero_manager')));
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(
        find.byKey(const Key('home_settings_sheet_surface')),
        findsOneWidget,
      );
      expect(
        find.byKey(const Key('home_settings_sheet_scroll')),
        findsOneWidget,
      );
      expect(
        find.byKey(const Key('home_settings_change_manager')),
        findsOneWidget,
      );
      expect(find.text('Appearance'), findsOneWidget);
      expect(find.text('Change Manager ID'), findsOneWidget);
      expect(find.byType(ListTile), findsOneWidget);

      await tester.tap(find.text('Dark'));
      await tester.pumpAndSettle();

      expect(themeCubit.state, ThemeMode.dark);
      expect(tester.takeException(), isNull);
      expect(
        find.byKey(const Key('home_settings_sheet_surface')),
        findsOneWidget,
      );

      await tester.tap(find.text('System'));
      await tester.pumpAndSettle();
      expect(themeCubit.state, ThemeMode.system);

      await tester.tap(find.text('Light'));
      await tester.pumpAndSettle();
      expect(themeCubit.state, ThemeMode.light);
    },
  );

  testWidgets(
    'Change Manager ID clears stored entry id and navigates to onboarding',
    (tester) async {
      final h = _Harness();
      addTearDown(h.cubit.close);
      await h.cubit.load(123);

      await _pumpHome(tester, h.cubit, themeCubit);
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('home_hero_manager')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('home_settings_change_manager')));
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getString('entry_id'), isNull);
      expect(find.text('Onboarding screen'), findsOneWidget);
    },
  );

  testWidgets(
    'settings sheet labels Set Manager ID when no manager is stored',
    (tester) async {
      final h = _Harness();
      addTearDown(h.cubit.close);

      await _pumpHome(tester, h.cubit, themeCubit, managerId: null);
      await tester.pumpAndSettle();

      await tester.tap(find.text('Set Manager ID'));
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(
        find.byKey(const Key('home_settings_sheet_surface')),
        findsOneWidget,
      );
      expect(find.text('Set Manager ID'), findsWidgets);
      expect(find.text('Change Manager ID'), findsNothing);
    },
  );
}

Future<void> _pumpHome(
  WidgetTester tester,
  HomeCubit homeCubit,
  ThemeCubit themeCubit, {
  int? managerId = 123,
}) async {
  tester.view.physicalSize = const Size(1200, 2400);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);

  final router = GoRouter(
    initialLocation: '/home',
    routes: [
      GoRoute(path: '/home', builder: (_, _) => HomeBody(managerId: managerId)),
      GoRoute(
        path: '/onboarding',
        builder: (_, _) => const Scaffold(body: Text('Onboarding screen')),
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
              BlocProvider.value(value: homeCubit),
              BlocProvider.value(value: themeCubit),
            ],
            child: child!,
          ),
    ),
  );
  await tester.pump();
}

class _MemoryStorage implements Storage {
  final values = <String, dynamic>{};

  @override
  dynamic read(String key) => values[key];

  @override
  Future<void> write(String key, dynamic value) async {
    values[key] = value;
  }

  @override
  Future<void> delete(String key) async {
    values.remove(key);
  }

  @override
  Future<void> clear() async {
    values.clear();
  }

  @override
  Future<void> close() async {}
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
