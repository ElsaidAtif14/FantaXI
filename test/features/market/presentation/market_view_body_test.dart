import 'dart:async';

import 'package:dartz/dartz.dart';
import 'package:fantasy/core/error/failure.dart';
import 'package:fantasy/core/theme/app_theme_colors.dart';
import 'package:fantasy/features/bootstrap/data/models/player_model.dart';
import 'package:fantasy/features/bootstrap/data/models/team_model.dart';
import 'package:fantasy/features/bootstrap/domain/repositories/bootstrap_repository.dart';
import 'package:fantasy/features/bootstrap/presentation/cubit/bootstrap_cubit.dart';
import 'package:fantasy/features/market/presentation/widgets/market_docked_comparison_panel.dart';
import 'package:fantasy/features/market/presentation/widgets/market_player_tile.dart';
import 'package:fantasy/features/market/presentation/widgets/market_position_selector.dart';
import 'package:fantasy/features/market/presentation/widgets/market_view_body.dart';
import 'package:fantasy/shared/cubit/dock_cubit.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:skeletonizer/skeletonizer.dart';

void main() {
  group('MarketViewBody', () {
    testWidgets('shows the skeleton while bootstrap has not loaded', (
      tester,
    ) async {
      final repository = _FakeBootstrapRepository(_bootstrap());
      final cubit = BootstrapCubit(repository);
      addTearDown(cubit.close);

      await _pumpMarket(tester, cubit);

      expect(find.byWidgetPredicate((widget) => widget is Skeletonizer), findsOneWidget);
      expect(find.byType(MarketPlayerTile), findsNothing);
      expect(find.textContaining('AVAILABLE PLAYERS'), findsNothing);
    });

    testWidgets('shows bootstrap error and retries with refresh', (
      tester,
    ) async {
      final repository = _FakeBootstrapRepository(_bootstrap())
        ..failure = Failure(errMessage: 'Bootstrap unavailable');
      final cubit = BootstrapCubit(repository);
      addTearDown(cubit.close);
      await cubit.loadBootstrap();

      await _pumpMarket(tester, cubit);

      expect(find.text('Could not load your manager'), findsOneWidget);
      expect(find.text('Bootstrap unavailable'), findsOneWidget);

      repository.failure = null;
      await tester.tap(find.text('Try again'));
      await tester.pump();
      await tester.pump();

      expect(repository.refreshCalls, [false, true]);
      expect(cubit.state, isA<BootstrapLoaded>());
      expect(find.byType(MarketPlayerTile), findsNWidgets(5));
      expect(find.text('Bootstrap unavailable'), findsNothing);
    });

    testWidgets(
      'renders loaded players sorted by points with counts and club names',
      (tester) async {
        final harness = await _loadedHarness();
        addTearDown(harness.cubit.close);

        await _pumpMarket(tester, harness.cubit);

        expect(find.text('AVAILABLE PLAYERS (5)'), findsOneWidget);
        expect(_visibleNames(tester), [
          'Bravo',
          'Alpha',
          'Charlie',
          'Echo',
          'Delta',
        ]);
        expect(find.text('Arsenal'), findsNWidgets(3));
        expect(find.text('Chelsea'), findsNWidgets(2));

        final selectorTexts = tester
            .widgetList<Text>(
              find.descendant(
                of: find.byType(MarketPositionSelector),
                matching: find.byType(Text),
              ),
            )
            .map((text) => text.data)
            .toList();
        expect(selectorTexts, [
          'ALL',
          'GKP',
          '1',
          'DEF',
          '1',
          'MID',
          '1',
          'FWD',
          '2',
        ]);
        expect(
          find.descendant(
            of: find.byType(MarketPositionSelector),
            matching: find.text('ALL'),
          ),
          findsOneWidget,
        );
        expect(find.text('Most points'), findsNothing);
      },
    );

    testWidgets(
      'searches across web, first, second, and club names and clears',
      (tester) async {
        final harness = await _loadedHarness();
        addTearDown(harness.cubit.close);
        await _pumpMarket(tester, harness.cubit);

        await tester.enterText(find.byType(TextField), 'arsenal');
        await tester.pump();
        expect(_visibleNames(tester), ['Alpha', 'Charlie', 'Echo']);
        expect(find.text('AVAILABLE PLAYERS (3)'), findsOneWidget);

        await tester.enterText(find.byType(TextField), 'BEN');
        await tester.pump();
        expect(_visibleNames(tester), ['Bravo']);

        await tester.enterText(find.byType(TextField), 'zulu');
        await tester.pump();
        expect(_visibleNames(tester), ['Alpha']);

        await tester.enterText(find.byType(TextField), '  DELTA  ');
        await tester.pump();
        expect(_visibleNames(tester), ['Delta']);

        await tester.enterText(find.byType(TextField), 'no such player');
        await tester.pump();
        expect(find.text('No players match your search'), findsOneWidget);
        expect(find.text('AVAILABLE PLAYERS (0)'), findsOneWidget);

        await tester.enterText(find.byType(TextField), 'echo');
        await tester.pump();
        expect(find.byTooltip('Clear search'), findsOneWidget);
        await tester.tap(find.byTooltip('Clear search'));
        await tester.pump();

        expect(find.text('AVAILABLE PLAYERS (5)'), findsOneWidget);
        expect(_visibleNames(tester), hasLength(5));
        expect(find.byType(TextField), findsOneWidget);
        expect(tester.widget<TextField>(find.byType(TextField)).controller?.text, '');
      },
    );

    testWidgets('filters players by selected position and resets to all', (
      tester,
    ) async {
      final harness = await _loadedHarness();
      addTearDown(harness.cubit.close);
      await _pumpMarket(tester, harness.cubit);

      await tester.tap(
        find.descendant(
          of: find.byType(MarketPositionSelector),
          matching: find.text('FWD'),
        ),
      );
      await tester.pumpAndSettle();
      expect(_visibleNames(tester), ['Alpha', 'Echo']);
      expect(find.text('AVAILABLE PLAYERS (2)'), findsOneWidget);

      await tester.tap(
        find.descendant(
          of: find.byType(MarketPositionSelector),
          matching: find.text('DEF'),
        ),
      );
      await tester.pumpAndSettle();
      expect(_visibleNames(tester), ['Bravo']);

      await tester.tap(
        find.descendant(
          of: find.byType(MarketPositionSelector),
          matching: find.text('GKP'),
        ),
      );
      await tester.pumpAndSettle();
      expect(_visibleNames(tester), ['Delta']);

      await tester.tap(
        find.descendant(
          of: find.byType(MarketPositionSelector),
          matching: find.text('ALL'),
        ),
      );
      await tester.pumpAndSettle();
      expect(_visibleNames(tester), hasLength(5));
      expect(find.text('AVAILABLE PLAYERS (5)'), findsOneWidget);
    });

    testWidgets('sorts players by form and price through the sort sheet', (
      tester,
    ) async {
      final harness = await _loadedHarness();
      addTearDown(harness.cubit.close);
      await _pumpMarket(tester, harness.cubit);

      await tester.tap(find.byTooltip('Sort players'));
      await tester.pumpAndSettle();
      expect(find.text('Most points'), findsOneWidget);
      expect(find.text('Best form'), findsOneWidget);
      expect(find.text('Highest price'), findsOneWidget);
      expect(find.byIcon(Icons.check), findsOneWidget);

      await tester.tap(find.text('Best form'));
      await tester.pumpAndSettle();
      expect(_visibleNames(tester), [
        'Bravo',
        'Echo',
        'Charlie',
        'Delta',
        'Alpha',
      ]);

      await tester.tap(find.byTooltip('Sort players'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Highest price'));
      await tester.pumpAndSettle();
      expect(_visibleNames(tester), [
        'Charlie',
        'Echo',
        'Alpha',
        'Bravo',
        'Delta',
      ]);

      await tester.tap(find.byTooltip('Sort players'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Most points'));
      await tester.pumpAndSettle();
      expect(_visibleNames(tester).first, 'Bravo');
    });

    testWidgets(
      'compares up to two players and warns when a third is selected',
      (tester) async {
        final harness = await _loadedHarness();
        addTearDown(harness.cubit.close);
        await _pumpMarket(tester, harness.cubit);

        expect(find.byType(MarketDockedComparisonPanel), findsNothing);
        expect(find.textContaining('Comparing '), findsNothing);

        await tester.tap(_tile('Bravo'));
        await tester.pumpAndSettle();

        expect(find.byType(MarketDockedComparisonPanel), findsOneWidget);
        expect(find.text('TACTICAL MATRIX'), findsOneWidget);
        expect(find.text('1/2 locked'), findsOneWidget);
        expect(find.text('Comparing 1/2'), findsOneWidget);
        expect(find.text('Select one more player to compare'), findsOneWidget);
        expect(_tileWidget(tester, 'Bravo').selected, isTrue);

        await tester.tap(_tile('Alpha'));
        await tester.pumpAndSettle();

        expect(find.text('2/2 locked'), findsOneWidget);
        expect(find.text('Comparing 2/2'), findsOneWidget);
        expect(find.text('Select one more player to compare'), findsNothing);
        expect(find.text('TOTAL POINTS'), findsOneWidget);
        expect(find.text('FORM RATING'), findsOneWidget);
        expect(find.text('OWNERSHIP'), findsOneWidget);
        expect(find.text('LAST GW PTS'), findsOneWidget);
        expect(find.text('EXPECTED GOALS/ASSISTS'), findsOneWidget);
        expect(find.text('Transfer management is not supported by this app yet'), findsOneWidget);
        expect(find.text('150'), findsOneWidget);
        expect(find.text('100'), findsOneWidget);
        expect(find.text('20.0%'), findsOneWidget);
        expect(find.text('10.0%'), findsOneWidget);
        expect(find.text('12 pts'), findsOneWidget);
        expect(find.text('8 pts'), findsOneWidget);
        expect(_tileWidget(tester, 'Bravo').selected, isTrue);
        expect(_tileWidget(tester, 'Alpha').selected, isTrue);

        await tester.tap(_tile('Charlie'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));

        expect(find.text('Compare up to two players'), findsOneWidget);
        expect(find.text('Comparing 2/2'), findsOneWidget);
        expect(_tileWidget(tester, 'Charlie').selected, isFalse);
        expect(_tileWidget(tester, 'Bravo').selected, isTrue);
        expect(_tileWidget(tester, 'Alpha').selected, isTrue);
      },
    );

    testWidgets(
      'removes compared players from the docked panel and tiles',
      (tester) async {
        final harness = await _loadedHarness();
        addTearDown(harness.cubit.close);
        await _pumpMarket(tester, harness.cubit);

        await tester.tap(_tile('Bravo'));
        await tester.pumpAndSettle();
        await tester.tap(_tile('Alpha'));
        await tester.pumpAndSettle();
        expect(find.text('2/2 locked'), findsOneWidget);

        await tester.tap(
          find.descendant(
            of: find.byType(MarketFaceOffHeader),
            matching: find.text('Bravo'),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('1/2 locked'), findsOneWidget);
        expect(find.text('Comparing 1/2'), findsOneWidget);
        expect(find.text('Select one more player to compare'), findsOneWidget);
        expect(_tileWidget(tester, 'Bravo').selected, isFalse);
        expect(_tileWidget(tester, 'Alpha').selected, isTrue);

        await tester.tap(_tile('Alpha'));
        await tester.pumpAndSettle();

        expect(find.byType(MarketDockedComparisonPanel), findsNothing);
        expect(find.textContaining('Comparing '), findsNothing);
        expect(_tileWidget(tester, 'Alpha').selected, isFalse);
      },
    );

    testWidgets(
      'collapsing stays collapsed until the last compared player is removed',
      (tester) async {
        final harness = await _loadedHarness();
        addTearDown(harness.cubit.close);
        await _pumpMarket(tester, harness.cubit);

        await tester.tap(_tile('Bravo'));
        await tester.pumpAndSettle();
        expect(find.text('Select one more player to compare'), findsOneWidget);

        await tester.tap(find.text('TACTICAL MATRIX'));
        await tester.pumpAndSettle();
        expect(find.text('TACTICAL MATRIX'), findsOneWidget);
        expect(find.text('1/2 locked'), findsOneWidget);
        expect(find.text('Select one more player to compare'), findsNothing);
        expect(find.byIcon(Icons.keyboard_arrow_up), findsOneWidget);

        await tester.tap(_tile('Alpha'));
        await tester.pumpAndSettle();
        expect(find.text('2/2 locked'), findsOneWidget);
        expect(find.text('Select one more player to compare'), findsNothing);

        await tester.tap(_tile('Alpha'));
        await tester.pumpAndSettle();
        expect(find.text('1/2 locked'), findsOneWidget);
        expect(find.text('Select one more player to compare'), findsNothing);
        expect(find.byIcon(Icons.keyboard_arrow_up), findsOneWidget);

        await tester.tap(_tile('Bravo'));
        await tester.pumpAndSettle();
        expect(find.byType(MarketDockedComparisonPanel), findsNothing);

        await tester.tap(_tile('Charlie'));
        await tester.pumpAndSettle();
        expect(find.text('1/2 locked'), findsOneWidget);
        expect(find.text('Select one more player to compare'), findsOneWidget);
        expect(find.byIcon(Icons.keyboard_arrow_down), findsOneWidget);
      },
    );

    testWidgets(
      'shows the dock for the current route and toggles it on vertical scroll',
      (tester) async {
        final repository = _FakeBootstrapRepository(
          _bootstrap(players: _manyPlayers()),
        );
        final cubit = BootstrapCubit(repository);
        addTearDown(cubit.close);
        await cubit.loadBootstrap();

        final dock = DockCubit()..hide();
        expect(dock.state, isFalse);

        await _pumpMarket(
          tester,
          cubit,
          dock: dock,
          size: const Size(390, 800),
        );
        expect(dock.state, isTrue);

        final verticalList = find.byWidgetPredicate(
          (widget) => widget is ListView && widget.scrollDirection == Axis.vertical,
        );
        await tester.drag(verticalList, const Offset(0, -300));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 400));
        expect(dock.state, isFalse);

        await tester.drag(verticalList, const Offset(0, 300));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 400));
        expect(dock.state, isTrue);
        expect(tester.takeException(), isNull);
      },
    );
  });
}

Future<void> _pumpMarket(
  WidgetTester tester,
  BootstrapCubit cubit, {
  DockCubit? dock,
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
          BlocProvider<DockCubit>(
            create: (_) => dock ?? DockCubit(),
            lazy: false,
          ),
          BlocProvider.value(value: cubit),
        ],
        child: const MarketViewBody(),
      ),
    ),
  );
  await tester.pump();
}

Future<_MarketHarness> _loadedHarness() async {
  final repository = _FakeBootstrapRepository(_bootstrap());
  final cubit = BootstrapCubit(repository);
  await cubit.loadBootstrap();
  return _MarketHarness(repository: repository, cubit: cubit);
}

class _MarketHarness {
  _MarketHarness({required this.repository, required this.cubit});

  final _FakeBootstrapRepository repository;
  final BootstrapCubit cubit;
}

class _FakeBootstrapRepository implements BootstrapRepository {
  _FakeBootstrapRepository(this.model);

  BootstrapModel model;
  Failure? failure;
  Completer<void>? gate;
  final List<bool> refreshCalls = [];

  @override
  Future<Either<Failure, BootstrapModel>> getBootstrap({
    bool refresh = false,
  }) async {
    refreshCalls.add(refresh);
    final pending = gate;
    if (pending != null) {
      gate = null;
      await pending.future;
    }
    final error = failure;
    if (error != null) return Left(error);
    return Right(model);
  }
}

BootstrapModel _bootstrap({List<PlayerModel>? players}) {
  final playerList = players ?? _players();
  final teams = [
    TeamModel(id: 1, name: 'Arsenal', shortName: 'ARS', code: '3'),
    TeamModel(id: 2, name: 'Chelsea', shortName: 'CHE', code: '4'),
  ];
  return BootstrapModel(
    players: playerList,
    playersMap: {for (final player in playerList) player.id: player},
    teams: teams,
    teamsMap: {for (final team in teams) team.id: team},
  );
}

List<PlayerModel> _players() => [
  _player(
    id: 1,
    webName: 'Alpha',
    firstName: 'Adam',
    secondName: 'Zulu',
    team: 1,
    position: 4,
    points: 100,
    form: 2.0,
    cost: 80,
    ownership: '10.0',
    eventPoints: 8,
  ),
  _player(
    id: 2,
    webName: 'Bravo',
    firstName: 'Ben',
    secondName: 'Young',
    team: 2,
    position: 2,
    points: 150,
    form: 9.5,
    cost: 55,
    ownership: '20.0',
    eventPoints: 12,
  ),
  _player(
    id: 3,
    webName: 'Charlie',
    firstName: 'Carl',
    secondName: 'Smith',
    team: 1,
    position: 3,
    points: 75,
    form: 6.0,
    cost: 120,
    ownership: '5.0',
    eventPoints: 6,
  ),
  _player(
    id: 4,
    webName: 'Delta',
    firstName: 'Dan',
    secondName: 'Brown',
    team: 2,
    position: 1,
    points: 50,
    form: 4.0,
    cost: 45,
    ownership: '15.0',
    eventPoints: 3,
  ),
  _player(
    id: 5,
    webName: 'Echo',
    firstName: 'Eli',
    secondName: 'Green',
    team: 1,
    position: 4,
    points: 60,
    form: 7.5,
    cost: 95,
    ownership: '8.0',
    eventPoints: 5,
  ),
];

List<PlayerModel> _manyPlayers() => [
  for (var i = 1; i <= 20; i++)
    _player(
      id: i,
      webName: 'Player $i',
      firstName: 'First $i',
      secondName: 'Second $i',
      team: i.isEven ? 2 : 1,
      position: (i % 4) + 1,
      points: 100 + i,
      form: i / 2,
      cost: 40 + i,
      ownership: '$i.0',
      eventPoints: i,
    ),
];

PlayerModel _player({
  required int id,
  required String webName,
  required String firstName,
  required String secondName,
  required int team,
  required int position,
  required int points,
  required double form,
  required int cost,
  required String ownership,
  required int eventPoints,
}) {
  return PlayerModel(
    id: id,
    firstName: firstName,
    secondName: secondName,
    webName: webName,
    team: team,
    elementType: position,
    nowCost: cost,
    photo: '$id',
    form: form,
    totalPoints: points,
    status: 'a',
    news: '',
    eventPoints: eventPoints,
    selectedByPercent: ownership,
    minutes: 900,
    goalsScored: 1,
    assists: 1,
    cleanSheets: 0,
    bonus: 0,
  );
}

Finder _tile(String name) => find.widgetWithText(MarketPlayerTile, name);

MarketPlayerTile _tileWidget(WidgetTester tester, String name) =>
    tester.widget<MarketPlayerTile>(_tile(name));

List<String> _visibleNames(WidgetTester tester) => tester
    .widgetList<MarketPlayerTile>(find.byType(MarketPlayerTile))
    .map((tile) => tile.player.webName)
    .toList();
