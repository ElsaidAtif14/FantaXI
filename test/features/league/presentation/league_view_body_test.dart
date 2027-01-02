import 'dart:async';

import 'package:dartz/dartz.dart';
import 'package:fantasy/core/error/failure.dart';
import 'package:fantasy/core/theme/app_theme_colors.dart';
import 'package:fantasy/features/league/data/models/league_response_model.dart';
import 'package:fantasy/features/league/domain/repositories/league_repository.dart';
import 'package:fantasy/features/league/presentation/cubit/league_cubit.dart';
import 'package:fantasy/features/league/presentation/widgets/league_header.dart';
import 'package:fantasy/features/league/presentation/widgets/league_standing_row.dart';
import 'package:fantasy/features/league/presentation/widgets/league_view_body.dart';
import 'package:fantasy/features/league/presentation/widgets/league_loading_view.dart';
import 'package:fantasy/features/league/presentation/widgets/summary_tab.dart';
import 'package:fantasy/shared/cubit/dock_cubit.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({'entry_id': 10});
  });

  group('LeagueViewBody', () {
    testWidgets('shows loading view while the first page is pending', (
      tester,
    ) async {
      final repository = _FakeLeagueRepository();
      final cubit = LeagueCubit(repository);
      addTearDown(cubit.close);
      final gate = Completer<void>();
      repository.gate = gate.future;
      repository.responses[(1, 1)] = Right(_response(standings: _standings()));

      final loadFuture = cubit.loadLeague(1);
      await _pumpLeague(tester, cubit, settle: false);

      expect(find.byType(LeagueLoadingView), findsOneWidget);
      expect(find.text('Loading league'), findsOneWidget);
      expect(find.byType(LeagueStandingRow), findsWidgets);

      gate.complete();
      await loadFuture;
      await tester.pump();
      await tester.pump();

      expect(find.byType(LeagueLoadingView), findsNothing);
      expect(find.text('League 1'), findsOneWidget);
      expect(find.byType(LeagueStandingRow), findsNWidgets(15));
    });

    testWidgets('shows the error message when loading the league fails', (
      tester,
    ) async {
      final repository = _FakeLeagueRepository();
      repository.responses[(1, 1)] = Left(Failure(errMessage: 'League failed'));
      final cubit = LeagueCubit(repository);
      addTearDown(cubit.close);
      await cubit.loadLeague(1);

      await _pumpLeague(tester, cubit);

      expect(find.text('League failed'), findsOneWidget);
      expect(find.byType(LeagueHeader), findsNothing);
      expect(find.byType(LeagueStandingRow), findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets(
      'renders header, summary, rank order, and the stored current manager',
      (tester) async {
        final harness = await _loadedLeagueHarness();
        addTearDown(harness.cubit.close);

        await _pumpLeague(tester, harness.cubit);

        expect(find.text('League 1'), findsOneWidget);
        expect(find.text('15 Managers • League Standings'), findsOneWidget);
        expect(find.text('LEAGUE STANDINGS'), findsOneWidget);
        expect(find.text('AVG: 24 pts'), findsOneWidget);
        expect(find.text('YOUR POSITION'), findsOneWidget);
        expect(find.text('#10'), findsOneWidget);
        expect(find.text('Player 10'), findsNWidgets(2));
        expect(find.text('-90 pts'), findsOneWidget);

        expect(_visibleRanks(tester), [
          for (var rank = 1; rank <= 15; rank++) rank,
        ]);
        final rows = tester
            .widgetList<LeagueStandingRow>(find.byType(LeagueStandingRow))
            .toList();
        expect(
          rows.where((row) => row.isCurrentUser).map((row) => row.standing.rank),
          [10],
        );
        expect(find.text('YOU'), findsOneWidget);
        expect(find.text('Gameweek Points'), findsOneWidget);
        expect(find.text('Overall Standings'), findsOneWidget);
        expect(
          tester
              .widgetList<SummaryTab>(find.byType(SummaryTab))
              .map((tab) => tab.selected),
          [true, false],
        );
      },
    );

    testWidgets(
      'sorts standings by rank or gameweek event points and switches tabs',
      (tester) async {
        final harness = await _loadedLeagueHarness();
        addTearDown(harness.cubit.close);
        await _pumpLeague(tester, harness.cubit);

        await tester.tap(find.text('Gameweek Points'));
        await tester.pumpAndSettle();

        expect(_visibleRanks(tester), [
          for (var rank = 15; rank >= 1; rank--) rank,
        ]);
        expect(
          tester
              .widgetList<LeagueStandingRow>(find.byType(LeagueStandingRow))
              .every((row) => row.gameweekSelected),
          isTrue,
        );
        expect(find.text('45'), findsNWidgets(2));
        expect(find.text('850'), findsNothing);
        expect(
          tester
              .widgetList<SummaryTab>(find.byType(SummaryTab))
              .map((tab) => tab.selected),
          [false, true],
        );

        await tester.tap(find.text('Overall Standings'));
        await tester.pumpAndSettle();

        expect(_visibleRanks(tester).first, 1);
        expect(find.text('990'), findsOneWidget);
        expect(
          tester
              .widgetList<LeagueStandingRow>(find.byType(LeagueStandingRow))
              .every((row) => !row.gameweekSelected),
          isTrue,
        );
      },
    );

    testWidgets('searches by manager and team name and clears', (
      tester,
    ) async {
      final harness = await _loadedLeagueHarness();
      addTearDown(harness.cubit.close);
      await _pumpLeague(tester, harness.cubit);

      await tester.enterText(find.byType(TextField), 'Player 12');
      await tester.pump();
      expect(_visibleRanks(tester), [12]);

      await tester.enterText(find.byType(TextField), 'team 3');
      await tester.pump();
      expect(_visibleRanks(tester), [3]);

      await tester.enterText(find.byType(TextField), 'PLAYER 1');
      await tester.pump();
      expect(_visibleRanks(tester), [1, 10, 11, 12, 13, 14, 15]);

      await tester.enterText(find.byType(TextField), 'nobody');
      await tester.pump();
      expect(find.byType(LeagueStandingRow), findsNothing);
      expect(find.text('No managers match your search.'), findsOneWidget);

      await tester.tap(find.byIcon(Icons.close_rounded));
      await tester.pump();
      expect(find.byType(LeagueStandingRow), findsNWidgets(15));
      expect(find.text('No managers match your search.'), findsNothing);
    });

    testWidgets('applies Top 10, Near Me, and Rivals filters', (tester) async {
      final harness = await _loadedLeagueHarness();
      addTearDown(harness.cubit.close);
      await _pumpLeague(tester, harness.cubit);

      await tester.tap(find.text('Top 10'));
      await tester.pumpAndSettle();
      expect(_visibleRanks(tester), [for (var rank = 1; rank <= 10; rank++) rank]);

      await tester.tap(find.text('Near Me (±5) (11)'));
      await tester.pumpAndSettle();
      expect(_visibleRanks(tester), [for (var rank = 5; rank <= 15; rank++) rank]);

      await tester.tap(find.text('Rivals (4)'));
      await tester.pumpAndSettle();
      expect(_visibleRanks(tester), [8, 9, 11, 12]);

      await tester.tap(find.text('All'));
      await tester.pumpAndSettle();
      expect(find.byType(LeagueStandingRow), findsNWidgets(15));
      expect(tester.takeException(), isNull);
    });

    testWidgets(
      'search composes with the active filter and can return no matches',
      (tester) async {
        final harness = await _loadedLeagueHarness();
        addTearDown(harness.cubit.close);
        await _pumpLeague(tester, harness.cubit);

        await tester.tap(find.text('Top 10'));
        await tester.pumpAndSettle();

        await tester.enterText(find.byType(TextField), 'Player 12');
        await tester.pump();
        expect(find.byType(LeagueStandingRow), findsNothing);
        expect(find.text('No managers match your search.'), findsOneWidget);

        await tester.tap(find.byIcon(Icons.close_rounded));
        await tester.pump();
        expect(find.byType(LeagueStandingRow), findsNWidgets(10));
        expect(_visibleRanks(tester).last, 10);
      },
    );

    testWidgets(
      'loads the next page, shows a spinner, and appends standings',
      (tester) async {
        final repository = _FakeLeagueRepository();
        repository.responses[(1, 1)] = Right(
          _response(standings: _standings(count: 10), hasNextPage: true),
        );
        repository.responses[(1, 2)] = Right(
          _response(
            standings: _standings(from: 11, count: 5),
            hasNextPage: false,
          ),
        );
        final cubit = LeagueCubit(repository);
        addTearDown(cubit.close);
        await cubit.loadLeague(1);

        await _pumpLeague(tester, cubit);

        expect(find.byType(LeagueStandingRow), findsNWidgets(10));
        expect(find.text('Load more standings'), findsOneWidget);

        final gate = Completer<void>();
        repository.gate = gate.future;
        await tester.tap(find.text('Load more standings'));
        await tester.pump();

        expect(find.byType(CupertinoActivityIndicator), findsOneWidget);
        expect(find.text('Load more standings'), findsNothing);
        expect(find.byType(LeagueStandingRow), findsNWidgets(10));

        gate.complete();
        await tester.pump();
        await tester.pumpAndSettle();

        expect(find.byType(CupertinoActivityIndicator), findsNothing);
        expect(find.byType(LeagueStandingRow), findsNWidgets(15));
        expect(find.text('Load more standings'), findsNothing);
        expect(repository.calls, [
          (leagueId: 1, page: 1),
          (leagueId: 1, page: 2),
        ]);
        expect(_visibleRanks(tester), [
          for (var rank = 1; rank <= 15; rank++) rank,
        ]);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'shows pagination error and retries the same page successfully',
      (tester) async {
        final repository = _FakeLeagueRepository();
        repository.responses[(1, 1)] = Right(
          _response(standings: _standings(count: 10), hasNextPage: true),
        );
        repository.responses[(1, 2)] = Left(
          Failure(errMessage: 'Page 2 failed'),
        );
        final cubit = LeagueCubit(repository);
        addTearDown(cubit.close);
        await cubit.loadLeague(1);

        await _pumpLeague(tester, cubit);

        await tester.tap(find.text('Load more standings'));
        await tester.pumpAndSettle();

        expect(find.text('Retry loading standings'), findsOneWidget);
        expect(find.byIcon(Icons.refresh_rounded), findsOneWidget);
        expect(find.byType(LeagueStandingRow), findsNWidgets(10));
        final failedState = cubit.state as LeagueLoaded;
        expect(failedState.paginationError, 'Page 2 failed');
        expect(failedState.nextPage, 2);

        repository.responses[(1, 2)] = Right(
          _response(
            standings: _standings(from: 11, count: 5),
            hasNextPage: false,
          ),
        );
        await tester.tap(find.text('Retry loading standings'));
        await tester.pumpAndSettle();

        expect(find.byType(LeagueStandingRow), findsNWidgets(15));
        expect(find.text('Retry loading standings'), findsNothing);
        expect(repository.calls, [
          (leagueId: 1, page: 1),
          (leagueId: 1, page: 2),
          (leagueId: 1, page: 2),
        ]);
        expect(cubit.state, isA<LeagueLoaded>());
        expect((cubit.state as LeagueLoaded).paginationError, isNull);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets('does not show load more when the first page has no next', (
      tester,
    ) async {
      final harness = await _loadedLeagueHarness();
      addTearDown(harness.cubit.close);
      await _pumpLeague(tester, harness.cubit);

      expect(find.byType(LeagueStandingRow), findsNWidgets(15));
      expect(find.text('Load more standings'), findsNothing);
      expect(find.text('Retry loading standings'), findsNothing);
    });

    testWidgets('copies the league ID to the clipboard and shows a snackbar', (
      tester,
    ) async {
      final calls = <MethodCall>[];
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(SystemChannels.platform, (call) async {
            calls.add(call);
            return null;
          });
      addTearDown(
        () => TestDefaultBinaryMessengerBinding
            .instance
            .defaultBinaryMessenger
            .setMockMethodCallHandler(SystemChannels.platform, null),
      );

      final harness = await _loadedLeagueHarness();
      addTearDown(harness.cubit.close);
      await _pumpLeague(tester, harness.cubit);

      await tester.tap(find.byIcon(Icons.ios_share_rounded));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      expect(
        calls.any(
          (call) =>
              call.method == 'Clipboard.setData' &&
              (call.arguments as Map?)?['text'] == '1',
        ),
        isTrue,
      );
      expect(find.text('League ID copied to clipboard'), findsOneWidget);
    });

    testWidgets(
      'shows the dock on the current route and toggles it on vertical scroll',
      (tester) async {
        final repository = _FakeLeagueRepository();
        repository.responses[(1, 1)] = Right(_response(standings: _standings()));
        final cubit = LeagueCubit(repository);
        addTearDown(cubit.close);
        await cubit.loadLeague(1);
        final dock = DockCubit()..hide();
        expect(dock.state, isFalse);

        await _pumpLeague(
          tester,
          cubit,
          dock: dock,
          size: const Size(390, 800),
        );
        expect(dock.state, isTrue);

        await tester.drag(find.byType(ListView), const Offset(0, -300));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 400));
        expect(dock.state, isFalse);

        await tester.drag(find.byType(ListView), const Offset(0, 300));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 400));
        expect(dock.state, isTrue);
        expect(tester.takeException(), isNull);
      },
    );
  });
}

Future<void> _pumpLeague(
  WidgetTester tester,
  LeagueCubit cubit, {
  DockCubit? dock,
  Size size = const Size(1200, 4000),
  bool settle = true,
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
        child: const LeagueViewBody(),
      ),
    ),
  );
  if (settle) {
    await tester.pumpAndSettle();
  } else {
    await tester.pump();
  }
}

Future<_LeagueHarness> _loadedLeagueHarness() async {
  final repository = _FakeLeagueRepository();
  repository.responses[(1, 1)] = Right(_response(standings: _standings()));
  final cubit = LeagueCubit(repository);
  await cubit.loadLeague(1);
  return _LeagueHarness(repository: repository, cubit: cubit);
}

class _LeagueHarness {
  _LeagueHarness({required this.repository, required this.cubit});

  final _FakeLeagueRepository repository;
  final LeagueCubit cubit;
}

class _FakeLeagueRepository implements LeagueRepository {
  final List<({int leagueId, int page})> calls = [];
  final Map<(int, int), Either<Failure, LeagueResponseModel>> responses = {};
  Future<void>? gate;

  @override
  Future<Either<Failure, LeagueResponseModel>> getLeagueStandings(
    int leagueId, {
    int page = 1,
  }) async {
    calls.add((leagueId: leagueId, page: page));
    final pending = gate;
    if (pending != null) {
      gate = null;
      await pending;
    }
    return responses[(leagueId, page)] ??
        Left(Failure(errMessage: 'No response for $leagueId page $page'));
  }
}

LeagueResponseModel _response({
  required List<LeagueStanding> standings,
  bool hasNextPage = false,
}) {
  return LeagueResponseModel(
    league: LeagueDetails(
      id: 1,
      name: 'League 1',
      created: '2026-01-01T00:00:00Z',
      adminEntry: 1,
      hasCup: false,
    ),
    standings: standings,
    lastUpdated: '2026-10-20T12:00:00Z',
    hasNextPage: hasNextPage,
  );
}

List<LeagueStanding> _standings({int from = 1, int count = 15}) {
  return [
    for (var rank = from; rank < from + count; rank++)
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
  ];
}

List<int> _visibleRanks(WidgetTester tester) => tester
    .widgetList<LeagueStandingRow>(find.byType(LeagueStandingRow))
    .map((row) => row.standing.rank)
    .toList();
