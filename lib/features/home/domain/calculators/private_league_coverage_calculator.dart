import 'package:fantasy/features/home/data/models/home_league_metadata.dart';
import 'package:fantasy/features/home/data/models/home_league_page.dart';
import 'package:fantasy/features/home/data/models/home_league_standing.dart';
import 'package:fantasy/features/home/domain/calculators/league_classification_calculator.dart';
import 'package:fantasy/features/home/domain/calculators/private_league_calculator.dart';
import 'package:fantasy/features/home/domain/models/home_league_collection.dart';
import 'package:fantasy/features/home/domain/models/league_classification.dart';
import 'package:fantasy/features/home/domain/models/league_enrichment.dart';

/// Plans the minimum classic-league standings pages required for the leader
/// and the adjacent higher-ranked competitor, and gates the featured league on
/// complete verified coverage.
class PrivateLeagueCoverageCalculator {
  const PrivateLeagueCoverageCalculator();

  static const int pageSize = 50;

  static List<int> requiredPages(int? entryRank) {
    final pages = <int>{1};
    if (entryRank != null && entryRank > 1) {
      final adjacentRank = entryRank - 1;
      pages.add(((adjacentRank - 1) ~/ pageSize) + 1);
    }
    final sorted = pages.toList()..sort();
    return List.unmodifiable(sorted);
  }

  static Set<(int, int)> requiredPageKeys(
    Iterable<HomeLeagueMetadata> leagues,
  ) {
    final keys = <(int, int)>{};
    for (final league in leagues) {
      if (LeagueClassificationCalculator.classify(league) !=
          LeagueClassification.private) {
        continue;
      }
      for (final page in requiredPages(league.entryRank)) {
        keys.add((league.id, page));
      }
    }
    return keys;
  }

  static HomeLeagueCollection calculate({
    required List<HomeLeagueMetadata> leagues,
    required int? userEntryId,
    required int? userTotalPoints,
    required Map<(int, int), HomeLeaguePage> pages,
    Set<(int, int)> failedPages = const {},
    bool isProvisional = false,
  }) {
    final worldwide = <HomeLeagueMetadata>[];
    final national = <HomeLeagueMetadata>[];
    final unclassified = <HomeLeagueMetadata>[];
    final privateLeagues = <HomeLeagueMetadata>[];

    for (final league in leagues) {
      switch (LeagueClassificationCalculator.classify(league)) {
        case LeagueClassification.worldwide:
          worldwide.add(league);
        case LeagueClassification.national:
          national.add(league);
        case LeagueClassification.officialUnclassified:
          unclassified.add(league);
        case LeagueClassification.private:
          privateLeagues.add(league);
      }
    }

    final requiredKeys = requiredPageKeys(privateLeagues);
    final failedRequired = failedPages.where(requiredKeys.contains).toSet();
    final missingRequired =
        requiredKeys.where((key) => !pages.containsKey(key)).toSet();
    final stalePages =
        failedRequired.where((key) => pages.containsKey(key)).toSet();
    final reportedFailedPages = {...failedRequired, ...missingRequired};

    final enrichments = <LeagueEnrichment>[];
    final incompleteLeagueIds = <int>{};

    for (final league in privateLeagues) {
      final required = requiredPages(league.entryRank);
      final hasAllPages =
          required.every((page) => pages.containsKey((league.id, page)));
      final hasPageOne = pages.containsKey((league.id, 1));
      final standings = <HomeLeagueStanding>[];
      for (final pageNumber in required) {
        final page = pages[(league.id, pageNumber)];
        if (page != null) standings.addAll(page.standings);
      }

      final rank = league.entryRank;
      final validRank = rank != null && rank >= 1;
      final hasLeaderRow = standings.any((row) => row.rank == 1);
      final userPointsKnown = userTotalPoints != null;

      final adjacentRank = validRank && rank > 1 ? rank - 1 : null;
      final adjacentPage =
          adjacentRank == null ? null : ((adjacentRank - 1) ~/ pageSize) + 1;
      final hasAdjacentPage =
          adjacentPage == null ||
          pages.containsKey((league.id, adjacentPage));
      final hasAdjacentRow =
          adjacentRank == null ||
          standings.any((row) => row.rank == adjacentRank);
      final gap = PrivateLeagueCalculator.gapToNext(
        userRank: validRank ? rank : null,
        userTotalPoints: userTotalPoints,
        standings: standings,
      );

      final isPartial =
          !validRank ||
          !hasAllPages ||
          !hasPageOne ||
          !hasLeaderRow ||
          !userPointsKnown ||
          (rank > 1 && (!hasAdjacentPage || !hasAdjacentRow || gap == null));

      if (isPartial) incompleteLeagueIds.add(league.id);

      enrichments.add(
        PrivateLeagueCalculator.enrich(
          leagueId: league.id,
          leagueName: league.name,
          userEntryId: userEntryId,
          userRank: validRank ? rank : null,
          userTotalPoints: userTotalPoints,
          previousRank: league.entryLastRank,
          standings: standings,
          verifiedMemberCount: league.verifiedMemberCount,
          isPartial: isPartial,
          isProvisional: isProvisional,
        ),
      );
    }

    final coverageComplete = incompleteLeagueIds.isEmpty;
    final featured =
        coverageComplete
            ? PrivateLeagueCalculator.selectFeaturedPrivateLeague(enrichments)
            : null;

    return HomeLeagueCollection(
      worldwide: worldwide,
      national: national,
      unclassified: unclassified,
      privateLeagues: privateLeagues,
      privateEnrichments: enrichments,
      featuredPrivateLeague: featured,
      featuredCoverageComplete: coverageComplete,
      incompleteLeagueIds: incompleteLeagueIds,
      failedPages: reportedFailedPages,
      stalePages: stalePages,
    );
  }
}
