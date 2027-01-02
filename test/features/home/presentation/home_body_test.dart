import 'dart:async';

import 'package:fantasy/core/error/failure.dart';
import 'package:fantasy/core/theme/app_theme_colors.dart';
import 'package:fantasy/features/home/presentation/cubit/home_cubit.dart';
import 'package:fantasy/features/home/presentation/widgets/home_body.dart';
import 'package:fantasy/shared/cubit/dock_cubit.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/home_test_fakes.dart';

void main() {
  testWidgets('HomeBody shows skeleton then real manager content', (
    tester,
  ) async {
    final h = _Harness();
    addTearDown(h.cubit.close);
    await _pump(tester, h.cubit, managerId: 123);

    expect(find.byKey(const Key('home_loading_hero')), findsOneWidget);
    expect(find.byKey(const Key('home_hero_section')), findsNothing);

    unawaited(h.cubit.load(123));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('home_hero_section')), findsOneWidget);
    expect(find.text('Test FC'), findsOneWidget);
    expect(find.text('Test Manager'), findsOneWidget);
    expect(find.byKey(const Key('home_loading_hero')), findsNothing);
  });

  testWidgets('HomeBody manager error retries in place', (tester) async {
    final h = _Harness();
    addTearDown(h.cubit.close);
    h.manager.failure = Failure(errMessage: 'Manager down');

    await _pump(tester, h.cubit, managerId: 123);
    unawaited(h.cubit.load(123));
    await tester.pumpAndSettle();

    expect(find.text('Could not load your manager'), findsOneWidget);
    expect(find.text('Manager down'), findsOneWidget);

    h.manager.failure = null;
    await tester.tap(find.text('Try again'));
    await tester.pumpAndSettle();

    expect(find.text('Test FC'), findsOneWidget);
    expect(find.text('Could not load your manager'), findsNothing);
  });

  testWidgets('HomeBody keeps content visible during refresh', (tester) async {
    final h = _Harness();
    addTearDown(h.cubit.close);
    await _pump(tester, h.cubit, managerId: 123);
    await h.cubit.load(123);
    await tester.pumpAndSettle();

    final gate = Completer<void>();
    h.manager.gate = gate.future;
    unawaited(h.cubit.refreshAll());
    await tester.pump();
    await tester.pump();

    expect(find.text('Test FC'), findsOneWidget);
    expect(find.byKey(const Key('home_hero_section')), findsOneWidget);
    expect(find.byKey(const Key('home_loading_hero')), findsNothing);
    expect(find.byKey(const Key('home_hero_notice')), findsOneWidget);
    expect(find.text('Updating your manager data…'), findsOneWidget);

    gate.complete();
    await tester.pumpAndSettle();

    expect(find.text('Test FC'), findsOneWidget);
    expect(find.byKey(const Key('home_hero_notice')), findsNothing);
  });

  testWidgets('HomeBody prompts for manager ID when none is stored', (
    tester,
  ) async {
    final h = _Harness();
    addTearDown(h.cubit.close);

    await _pump(tester, h.cubit, managerId: 0);

    expect(find.text('Add your manager ID'), findsOneWidget);
    expect(find.text('Set Manager ID'), findsOneWidget);
    expect(h.manager.calls, isEmpty);
  });

  testWidgets('HomeBody surfaces entry ID read errors', (tester) async {
    final h = _Harness();
    addTearDown(h.cubit.close);

    await _pump(tester, h.cubit, entryIdError: 'Storage unavailable');

    expect(find.text('Could not read your manager ID'), findsOneWidget);
    expect(find.text('Storage unavailable'), findsOneWidget);
  });
}

Future<void> _pump(
  WidgetTester tester,
  HomeCubit cubit, {
  int? managerId,
  String? entryIdError,
}) async {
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
      home: MultiBlocProvider(
        providers: [
          BlocProvider(create: (_) => DockCubit()),
          BlocProvider.value(value: cubit),
        ],
        child: HomeBody(managerId: managerId, entryIdError: entryIdError),
      ),
    ),
  );
  await tester.pump();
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
