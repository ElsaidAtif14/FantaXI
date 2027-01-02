import 'package:fantasy/core/theme/app_theme_colors.dart';
import 'package:fantasy/features/home/data/models/home_league_metadata.dart';
import 'package:fantasy/features/home/domain/calculators/private_league_coverage_calculator.dart';
import 'package:fantasy/features/home/presentation/cubit/home_state.dart';
import 'package:fantasy/features/home/presentation/widgets/home_private_leagues_section.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/home_test_fakes.dart';

void main() {
  testWidgets('shows member count only when metadata marks it verified', (
    tester,
  ) async {
    await _pumpCard(tester, verified: true);

    expect(
      find.byKey(const Key('home_private_league_members_1')),
      findsOneWidget,
    );
    expect(find.text('1500 teams'), findsOneWidget);
    expect(
      tester
          .widget<Text>(find.byKey(const Key('home_private_league_rank_1')))
          .data,
      '1',
    );
    expect(
      tester
          .widget<Text>(find.byKey(const Key('home_private_league_points_1')))
          .data,
      '600 pts',
    );
    expect(find.text('Leader: My Team'), findsOneWidget);
  });

  testWidgets('hides unverified member count and never invents missing data', (
    tester,
  ) async {
    await _pumpCard(tester, verified: false);

    expect(
      find.byKey(const Key('home_private_league_members_1')),
      findsNothing,
    );
    expect(find.textContaining('1500'), findsNothing);
    expect(
      tester
          .widget<Text>(find.byKey(const Key('home_private_league_rank_1')))
          .data,
      '1',
    );
    expect(
      tester
          .widget<Text>(find.byKey(const Key('home_private_league_movement_1')))
          .data,
      '—',
    );
    expect(
      tester
          .widget<Text>(find.byKey(const Key('home_private_league_gap_1')))
          .data,
      'Top spot',
    );
  });
}

Future<void> _pumpCard(WidgetTester tester, {required bool verified}) async {
  tester.view.physicalSize = const Size(390, 800);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);

  final metadata = HomeLeagueMetadata(
    id: 1,
    name: 'Verified League',
    leagueType: 'x',
    shortName: null,
    entryRank: 1,
    entryLastRank: 0,
    entryPercentileRank: null,
    rawMemberCount: 1500,
    memberCountVerified: verified,
  );
  final collection = PrivateLeagueCoverageCalculator.calculate(
    leagues: [metadata],
    userEntryId: 123,
    userTotalPoints: 600,
    pages: {
      (1, 1): testLeaguePage(
        page: 1,
        standings: [
          standing(
            entryId: 123,
            rank: 1,
            totalPoints: 600,
            teamName: 'My Team',
            playerName: 'Me',
          ),
        ],
      ),
    },
  );
  final state = HomeState(leagues: HomeSection.loaded(collection));

  await tester.pumpWidget(
    MaterialApp(
      theme: ThemeData(
        useMaterial3: true,
        extensions: const [AppThemeColors.light],
      ),
      home: Scaffold(
        body: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: HomePrivateLeaguesSection(state: state),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}
