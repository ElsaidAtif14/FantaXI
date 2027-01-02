import 'package:fantasy/features/home/data/models/home_league_metadata.dart';
import 'package:fantasy/features/home/domain/calculators/private_league_coverage_calculator.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/home_test_fakes.dart';

void main() {
  group('PrivateLeagueCoverageCalculator.requiredPages', () {
    test('requests leader page plus adjacent competitor page only', () {
      expect(PrivateLeagueCoverageCalculator.requiredPages(null), [1]);
      expect(PrivateLeagueCoverageCalculator.requiredPages(1), [1]);
      expect(PrivateLeagueCoverageCalculator.requiredPages(2), [1]);
      expect(PrivateLeagueCoverageCalculator.requiredPages(50), [1]);
      expect(PrivateLeagueCoverageCalculator.requiredPages(51), [1]);
      expect(PrivateLeagueCoverageCalculator.requiredPages(52), [1, 2]);
      expect(PrivateLeagueCoverageCalculator.requiredPages(101), [1, 2]);
      expect(PrivateLeagueCoverageCalculator.requiredPages(102), [1, 3]);
      expect(PrivateLeagueCoverageCalculator.requiredPages(150), [1, 3]);
      expect(PrivateLeagueCoverageCalculator.requiredPages(152), [1, 4]);
    });

    test('requiredPageKeys includes private leagues only', () {
      final metadata = [
        _metadata(id: 10, rank: 52),
        _metadata(id: 11, rank: 3),
        _metadata(id: 12, rank: null),
        _metadata(
          id: 314,
          rank: 1000,
          leagueType: 's',
          shortName: 'overall',
        ),
        _metadata(
          id: 315,
          rank: 500,
          leagueType: 's',
          shortName: 'region-123',
        ),
        _metadata(id: 99, rank: 1, leagueType: 's', shortName: 'other'),
      ];

      expect(
        PrivateLeagueCoverageCalculator.requiredPageKeys(metadata),
        {(10, 1), (10, 2), (11, 1), (12, 1)},
      );
    });
  });

  group('PrivateLeagueCoverageCalculator.calculate', () {
    test('classifies official groups and enriches complete private leagues', () {
      final leagues = [
        _metadata(
          id: 314,
          rank: 1000,
          leagueType: 's',
          shortName: 'overall',
        ),
        _metadata(
          id: 315,
          rank: 500,
          leagueType: 's',
          shortName: 'region-1',
        ),
        _metadata(id: 99, rank: 10, leagueType: 's', shortName: 'other'),
        _metadata(id: 10, rank: 3, lastRank: 4, rawMemberCount: 20),
        _metadata(id: 11, rank: 2, lastRank: 5, rawMemberCount: 30),
      ];
      final pages = {
        (10, 1): testLeaguePage(
          page: 1,
          standings: [
            standing(entryId: 1, rank: 1, totalPoints: 550),
            standing(entryId: 2, rank: 2, totalPoints: 520),
            standing(entryId: 123, rank: 3, totalPoints: 500),
          ],
        ),
        (11, 1): testLeaguePage(
          page: 1,
          standings: [
            standing(entryId: 3, rank: 1, totalPoints: 600),
            standing(entryId: 123, rank: 2, totalPoints: 500),
          ],
        ),
      };

      final collection = PrivateLeagueCoverageCalculator.calculate(
        leagues: leagues,
        userEntryId: 123,
        userTotalPoints: 500,
        pages: pages,
      );

      expect(collection.worldwide.map((l) => l.id), [314]);
      expect(collection.national.map((l) => l.id), [315]);
      expect(collection.unclassified.map((l) => l.id), [99]);
      expect(collection.privateLeagues.map((l) => l.id), [10, 11]);
      expect(collection.featuredCoverageComplete, isTrue);
      expect(collection.incompleteLeagueIds, isEmpty);
      expect(collection.failedPages, isEmpty);
      expect(collection.stalePages, isEmpty);
      expect(collection.featuredPrivateLeague?.leagueId, 10);

      final first = collection.enrichmentFor(10)!;
      expect(first.leaderTeamName, 'Team 1');
      expect(first.leaderManagerName, 'Manager 1');
      expect(first.leaderPoints, 550);
      expect(first.userRank, 3);
      expect(first.userTotalPoints, 500);
      expect(first.previousRank, 4);
      expect(first.nextHigherRank, 2);
      expect(first.nextHigherTeamName, 'Team 2');
      expect(first.nextHigherPoints, 520);
      expect(first.gapToNextPoints, 20);
      expect(first.verifiedMemberCount, isNull);
      expect(first.isPartial, isFalse);
      expect(first.isProvisional, isFalse);
    });

    test('incomplete coverage suppresses featured league globally', () {
      final leagues = [
        _metadata(id: 10, rank: 3, lastRank: 4),
        _metadata(id: 20, rank: 102, lastRank: 110),
      ];
      final pages = {
        (10, 1): testLeaguePage(
          page: 1,
          standings: [
            standing(entryId: 1, rank: 1, totalPoints: 550),
            standing(entryId: 2, rank: 2, totalPoints: 520),
            standing(entryId: 123, rank: 3, totalPoints: 500),
          ],
        ),
        (20, 1): testLeaguePage(
          page: 1,
          standings: [
            standing(entryId: 4, rank: 1, totalPoints: 700),
            standing(entryId: 123, rank: 102, totalPoints: 500),
          ],
        ),
      };

      final collection = PrivateLeagueCoverageCalculator.calculate(
        leagues: leagues,
        userEntryId: 123,
        userTotalPoints: 500,
        pages: pages,
        failedPages: {(20, 3), (20, 2)},
      );

      expect(collection.featuredCoverageComplete, isFalse);
      expect(collection.featuredPrivateLeague, isNull);
      expect(collection.incompleteLeagueIds, {20});
      expect(collection.failedPages, {(20, 3)});
      expect(collection.stalePages, isEmpty);
      expect(collection.enrichmentFor(20)!.isPartial, isTrue);
      expect(collection.enrichmentFor(10)!.isPartial, isFalse);
    });

    test('missing leader, adjacent row, points, rank, or user points is partial', () {
      final baseLeagues = [_metadata(id: 10, rank: 3)];
      final completeRows = [
        standing(entryId: 1, rank: 1, totalPoints: 550),
        standing(entryId: 2, rank: 2, totalPoints: 520),
        standing(entryId: 123, rank: 3, totalPoints: 500),
      ];

      final noLeader = PrivateLeagueCoverageCalculator.calculate(
        leagues: baseLeagues,
        userEntryId: 123,
        userTotalPoints: 500,
        pages: {
          (10, 1): testLeaguePage(
            page: 1,
            standings: completeRows.skip(1).toList(),
          ),
        },
      );
      expect(noLeader.featuredPrivateLeague, isNull);
      expect(noLeader.incompleteLeagueIds, {10});
      expect(noLeader.enrichmentFor(10)!.leaderTeamName, isNull);

      final noAdjacent = PrivateLeagueCoverageCalculator.calculate(
        leagues: baseLeagues,
        userEntryId: 123,
        userTotalPoints: 500,
        pages: {
          (10, 1): testLeaguePage(
            page: 1,
            standings: [completeRows.first, completeRows.last],
          ),
        },
      );
      expect(noAdjacent.featuredPrivateLeague, isNull);
      expect(noAdjacent.incompleteLeagueIds, {10});
      expect(noAdjacent.enrichmentFor(10)!.nextHigherRank, isNull);
      expect(noAdjacent.enrichmentFor(10)!.gapToNextPoints, isNull);

      final missingPoints = PrivateLeagueCoverageCalculator.calculate(
        leagues: baseLeagues,
        userEntryId: 123,
        userTotalPoints: 500,
        pages: {
          (10, 1): testLeaguePage(
            page: 1,
            standings: [
              completeRows.first,
              standing(entryId: 2, rank: 2),
              completeRows.last,
            ],
          ),
        },
      );
      expect(missingPoints.featuredPrivateLeague, isNull);
      expect(missingPoints.incompleteLeagueIds, {10});

      final unknownRank = PrivateLeagueCoverageCalculator.calculate(
        leagues: [_metadata(id: 10, rank: null)],
        userEntryId: 123,
        userTotalPoints: 500,
        pages: {
          (10, 1): testLeaguePage(page: 1, standings: completeRows),
        },
      );
      expect(unknownRank.featuredPrivateLeague, isNull);
      expect(unknownRank.incompleteLeagueIds, {10});

      final unknownUserPoints = PrivateLeagueCoverageCalculator.calculate(
        leagues: baseLeagues,
        userEntryId: 123,
        userTotalPoints: null,
        pages: {
          (10, 1): testLeaguePage(page: 1, standings: completeRows),
        },
      );
      expect(unknownUserPoints.featuredPrivateLeague, isNull);
      expect(unknownUserPoints.incompleteLeagueIds, {10});
    });

    test('failed required page retains stale marker and previous valid data', () {
      final collection = PrivateLeagueCoverageCalculator.calculate(
        leagues: [_metadata(id: 10, rank: 3, lastRank: 4)],
        userEntryId: 123,
        userTotalPoints: 500,
        pages: {
          (10, 1): testLeaguePage(
            page: 1,
            standings: [
              standing(entryId: 1, rank: 1, totalPoints: 550),
              standing(entryId: 2, rank: 2, totalPoints: 520),
              standing(entryId: 123, rank: 3, totalPoints: 500),
            ],
          ),
        },
        failedPages: {(10, 1)},
      );

      expect(collection.failedPages, {(10, 1)});
      expect(collection.stalePages, {(10, 1)});
      expect(collection.featuredCoverageComplete, isTrue);
      expect(collection.featuredPrivateLeague?.leagueId, 10);
    });

    test('propagates provisional state without inventing missing evidence', () {
      final collection = PrivateLeagueCoverageCalculator.calculate(
        leagues: [_metadata(id: 10, rank: 3, lastRank: 4)],
        userEntryId: 123,
        userTotalPoints: 500,
        pages: {
          (10, 1): testLeaguePage(
            page: 1,
            standings: [
              standing(entryId: 1, rank: 1, totalPoints: 550),
              standing(entryId: 2, rank: 2, totalPoints: 520),
              standing(entryId: 123, rank: 3, totalPoints: 500),
            ],
          ),
        },
        isProvisional: true,
      );

      expect(collection.featuredPrivateLeague?.leagueId, 10);
      expect(collection.enrichmentFor(10)!.isProvisional, isTrue);
    });

    test('empty private leagues have complete coverage and no featured league', () {
      final collection = PrivateLeagueCoverageCalculator.calculate(
        leagues: [
          _metadata(
            id: 314,
            rank: 1000,
            leagueType: 's',
            shortName: 'overall',
          ),
        ],
        userEntryId: 123,
        userTotalPoints: 500,
        pages: const {},
      );

      expect(collection.featuredCoverageComplete, isTrue);
      expect(collection.featuredPrivateLeague, isNull);
      expect(collection.privateLeagues, isEmpty);
      expect(collection.worldwide, hasLength(1));
    });
  });
}

HomeLeagueMetadata _metadata({
  required int id,
  required int? rank,
  int? lastRank,
  String leagueType = 'x',
  String? shortName,
  int? rawMemberCount,
}) {
  return HomeLeagueMetadata(
    id: id,
    name: 'League $id',
    leagueType: leagueType,
    shortName: shortName,
    entryRank: rank,
    entryLastRank: lastRank,
    entryPercentileRank: null,
    rawMemberCount: rawMemberCount,
    memberCountVerified: false,
  );
}
