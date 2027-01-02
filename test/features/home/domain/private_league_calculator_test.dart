import 'package:fantasy/features/home/data/models/home_league_standing.dart';
import 'package:fantasy/features/home/domain/calculators/private_league_calculator.dart';
import 'package:fantasy/features/home/domain/models/league_enrichment.dart';
import 'package:fantasy/features/league/data/models/league_response_model.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('parser data integrity', () {
    test('missing fields stay unknown instead of using legacy defaults', () {
      final missingIdentityPayload = <String, dynamic>{
        'id': 1,
        'entry': 1,
        'player_name': 'Alex',
        'rank': 1,
        'last_rank': 0,
        'event_total': 10,
        // entry_name and total intentionally omitted.
      };

      final legacy = LeagueStanding.fromJson(missingIdentityPayload);
      expect(legacy.teamName, 'Unknown Team');
      expect(legacy.totalPoints, 0);

      final home = HomeLeagueStanding.fromJson(missingIdentityPayload);
      expect(home.teamName, isNull);
      expect(home.totalPoints, isNull);
      expect(home.rank, 1);
      expect(home.playerName, 'Alex');
      expect(PrivateLeagueCalculator.leader([home]), isNull);
    });

    test('missing adjacent-row points are never treated as a zero gap', () {
      final payload = <String, dynamic>{
        'id': 2,
        'entry': 2,
        'entry_name': 'Second',
        'player_name': 'Manager',
        'rank': 2,
        'last_rank': 0,
        'event_total': 0,
        // total intentionally omitted.
      };

      final legacy = LeagueStanding.fromJson(payload);
      expect(legacy.totalPoints, 0);
      final legacyGap =
          legacy.totalPoints - 0; // Would masquerade as a real zero gap.
      expect(legacyGap, 0);

      final home = HomeLeagueStanding.fromJson(payload);
      expect(home.totalPoints, isNull);
      expect(
        PrivateLeagueCalculator.gapToNext(
          userRank: 3,
          userTotalPoints: 0,
          standings: [home],
        ),
        isNull,
      );
    });

    test('missing adjacent-row team or rank cannot create a gap', () {
      final missingTeamPayload = <String, dynamic>{
        'id': 2,
        'entry': 2,
        'player_name': 'Manager',
        'rank': 2,
        'last_rank': 0,
        'event_total': 0,
        'total': 0,
      };
      final legacyTeam = LeagueStanding.fromJson(missingTeamPayload);
      expect(legacyTeam.teamName, 'Unknown Team');
      final homeTeam = HomeLeagueStanding.fromJson(missingTeamPayload);
      expect(homeTeam.teamName, isNull);
      expect(
        PrivateLeagueCalculator.gapToNext(
          userRank: 3,
          userTotalPoints: 0,
          standings: [homeTeam],
        ),
        isNull,
      );

      final missingRankPayload = <String, dynamic>{
        'id': 2,
        'entry': 2,
        'entry_name': 'Second',
        'player_name': 'Manager',
        'last_rank': 0,
        'event_total': 0,
        'total': 0,
      };
      final legacyRank = LeagueStanding.fromJson(missingRankPayload);
      expect(legacyRank.rank, 0);
      final homeRank = HomeLeagueStanding.fromJson(missingRankPayload);
      expect(homeRank.rank, isNull);
      expect(
        PrivateLeagueCalculator.nextHigherStanding(
          userRank: 3,
          standings: [homeRank],
        ),
        isNull,
      );
    });

    test('legitimate zero points and zero last rank are preserved', () {
      final payload = <String, dynamic>{
        'id': 1,
        'entry': 1,
        'entry_name': 'Zero FC',
        'player_name': 'Zero Manager',
        'rank': 1,
        'last_rank': 0,
        'event_total': 0,
        'total': 0,
      };
      final home = HomeLeagueStanding.fromJson(payload);

      expect(home.lastRank, 0);
      expect(home.totalPoints, 0);
      final leader = PrivateLeagueCalculator.leader([home]);
      expect(leader, isNotNull);
      expect(leader!.points, 0);

      final gap = PrivateLeagueCalculator.gapToNext(
        userRank: 2,
        userTotalPoints: 0,
        standings: [_standing(entryId: 1, rank: 1, points: 0, team: 'Zero FC')],
      );
      expect(gap?.gapPoints, 0);
    });
  });

  group('movement', () {
    test('uses previous rank when both ranks are genuine', () {
      expect(
        PrivateLeagueCalculator.movement(previousRank: 8, currentRank: 5),
        3,
      );
      expect(
        PrivateLeagueCalculator.movement(previousRank: 5, currentRank: 8),
        -3,
      );
      expect(
        PrivateLeagueCalculator.movement(previousRank: 5, currentRank: 5),
        0,
      );
      expect(
        const LeagueEnrichment(
          leagueId: 1,
          previousRank: 8,
          userRank: 5,
        ).movement,
        3,
      );
    });

    test('previous rank zero never produces synthetic movement', () {
      expect(
        PrivateLeagueCalculator.movement(previousRank: 0, currentRank: 5),
        isNull,
      );
      expect(
        const LeagueEnrichment(
          leagueId: 1,
          previousRank: 0,
          userRank: 1,
        ).movement,
        isNull,
      );
    });

    test('missing or invalid ranks produce unknown movement', () {
      expect(
        PrivateLeagueCalculator.movement(previousRank: null, currentRank: 5),
        isNull,
      );
      expect(
        PrivateLeagueCalculator.movement(previousRank: 5, currentRank: null),
        isNull,
      );
      expect(
        PrivateLeagueCalculator.movement(previousRank: 5, currentRank: 0),
        isNull,
      );
      expect(
        PrivateLeagueCalculator.movement(previousRank: -1, currentRank: 5),
        isNull,
      );
    });
  });

  group('gap to next higher team', () {
    test('uses the actual standings row immediately above the user', () {
      final standings = [
        _standing(entryId: 1, rank: 1, points: 1000, team: 'Leader'),
        _standing(entryId: 2, rank: 2, points: 980, team: 'Second'),
        _standing(entryId: 3, rank: 3, points: 950, team: 'Third'),
      ];

      final gap = PrivateLeagueCalculator.gapToNext(
        userRank: 3,
        userTotalPoints: 950,
        standings: standings,
      );

      expect(gap, isNotNull);
      expect(gap!.nextHigherRank, 2);
      expect(gap.nextHigherTeamName, 'Second');
      expect(gap.nextHigherPoints, 980);
      expect(gap.userPoints, 950);
      expect(gap.gapPoints, 30);
    });

    test('requires an actual adjacent row even at a page boundary', () {
      // User is rank 11, page only returned ranks 12..21, so rank 10 is not
      // actually known.
      final standings = [
        for (var rank = 12; rank <= 21; rank++)
          _standing(
            entryId: rank,
            rank: rank,
            points: 1000 - rank,
            team: 'Team $rank',
          ),
      ];

      expect(
        PrivateLeagueCalculator.nextHigherStanding(
          userRank: 11,
          standings: standings,
        ),
        isNull,
      );
      expect(
        PrivateLeagueCalculator.gapToNext(
          userRank: 11,
          userTotalPoints: 989,
          standings: standings,
        ),
        isNull,
      );
      expect(
        PrivateLeagueCalculator.gapToNext(
          userRank: 11,
          userTotalPoints: 989,
          standings: [
            _standing(entryId: 10, rank: 10, points: 990, team: 'Tenth'),
            ...standings,
          ],
        )!.gapPoints,
        1,
      );
    });

    test('rank 1 has no next-higher-team gap', () {
      final standings = [
        _standing(entryId: 1, rank: 1, points: 1000, team: 'Leader'),
      ];

      expect(
        PrivateLeagueCalculator.gapToNext(
          userRank: 1,
          userTotalPoints: 1000,
          standings: standings,
        ),
        isNull,
      );
    });

    test('missing team name, missing points, or negative gap is unknown', () {
      final standings = [
        _standing(entryId: 2, rank: 2, points: 980, team: 'Second'),
      ];

      expect(
        PrivateLeagueCalculator.gapToNext(
          userRank: 3,
          userTotalPoints: null,
          standings: standings,
        ),
        isNull,
      );
      expect(
        PrivateLeagueCalculator.gapToNext(
          userRank: 3,
          userTotalPoints: 990,
          standings: standings,
        ),
        isNull,
      );
      expect(
        PrivateLeagueCalculator.gapToNext(
          userRank: 3,
          userTotalPoints: 950,
          standings: [_standing(entryId: 2, rank: 2, points: 980, team: '   ')],
        ),
        isNull,
      );
      expect(
        PrivateLeagueCalculator.gapToNext(
          userRank: null,
          userTotalPoints: 950,
          standings: standings,
        ),
        isNull,
      );
    });

    test('zero-point gap is genuine', () {
      final gap = PrivateLeagueCalculator.gapToNext(
        userRank: 3,
        userTotalPoints: 950,
        standings: [
          _standing(entryId: 2, rank: 2, points: 950, team: 'Second'),
        ],
      );

      expect(gap?.gapPoints, 0);
    });
  });

  group('leader extraction', () {
    test('comes from actual first-place standings row', () {
      final leader = PrivateLeagueCalculator.leader([
        _standing(entryId: 5, rank: 2, points: 990, team: 'Second'),
        _standing(
          entryId: 1,
          rank: 1,
          points: 1010,
          team: 'Leader FC',
          manager: 'Alex',
        ),
      ]);

      expect(leader, isNotNull);
      expect(leader!.teamName, 'Leader FC');
      expect(leader.managerName, 'Alex');
      expect(leader.points, 1010);
    });

    test('returns null when first-place row or identity is missing', () {
      expect(PrivateLeagueCalculator.leader(const []), isNull);
      expect(
        PrivateLeagueCalculator.leader([
          _standing(entryId: 5, rank: 2, points: 990, team: 'Second'),
        ]),
        isNull,
      );
      expect(
        PrivateLeagueCalculator.leader([
          _standing(
            entryId: 1,
            rank: 1,
            points: 1010,
            team: ' ',
            manager: 'Alex',
          ),
        ]),
        isNull,
      );
      expect(
        PrivateLeagueCalculator.leader([
          _standing(
            entryId: 1,
            rank: 1,
            points: 1010,
            team: 'Leader',
            manager: '  ',
          ),
        ]),
        isNull,
      );
    });
  });

  group('enrich', () {
    test('resolves user row, gap, leader, and metadata', () {
      final enrichment = PrivateLeagueCalculator.enrich(
        leagueId: 42,
        leagueName: 'Office Rivals',
        userEntryId: 3,
        standings: [
          _standing(
            entryId: 1,
            rank: 1,
            points: 1010,
            team: 'Leader FC',
            manager: 'Alex',
          ),
          _standing(entryId: 2, rank: 2, points: 980, team: 'Second'),
          _standing(
            entryId: 3,
            rank: 3,
            points: 950,
            team: 'My Team',
            lastRank: 5,
          ),
        ],
        verifiedMemberCount: 3,
      );

      expect(enrichment.userRank, 3);
      expect(enrichment.userTotalPoints, 950);
      expect(enrichment.previousRank, 5);
      expect(enrichment.movement, 2);
      expect(enrichment.nextHigherRank, 2);
      expect(enrichment.nextHigherTeamName, 'Second');
      expect(enrichment.nextHigherPoints, 980);
      expect(enrichment.gapToNextPoints, 30);
      expect(enrichment.leaderTeamName, 'Leader FC');
      expect(enrichment.leaderManagerName, 'Alex');
      expect(enrichment.leaderPoints, 1010);
      expect(enrichment.verifiedMemberCount, 3);
      expect(enrichment.isPartial, isFalse);
      expect(enrichment.isProvisional, isFalse);
    });

    test('keeps explicit data when userEntryId is absent from rows', () {
      final rows = [
        _standing(
          entryId: 1,
          rank: 1,
          points: 1010,
          team: 'Leader FC',
          manager: 'Alex',
        ),
        _standing(entryId: 2, rank: 2, points: 980, team: 'Second'),
      ];

      final withExplicit = PrivateLeagueCalculator.enrich(
        leagueId: 42,
        userEntryId: 99,
        userRank: 3,
        userTotalPoints: 950,
        previousRank: 4,
        standings: rows,
      );
      expect(withExplicit.userRank, 3);
      expect(withExplicit.userTotalPoints, 950);
      expect(withExplicit.previousRank, 4);
      expect(withExplicit.gapToNextPoints, 30);
      expect(withExplicit.nextHigherRank, 2);
      expect(withExplicit.leaderTeamName, 'Leader FC');

      final withoutExplicit = PrivateLeagueCalculator.enrich(
        leagueId: 42,
        userEntryId: 99,
        standings: rows,
      );
      expect(withoutExplicit.userRank, isNull);
      expect(withoutExplicit.userTotalPoints, isNull);
      expect(withoutExplicit.previousRank, isNull);
      expect(withoutExplicit.gapToNextPoints, isNull);
      expect(withoutExplicit.nextHigherRank, isNull);
      expect(withoutExplicit.leaderTeamName, 'Leader FC');
    });

    test('preserves partial data and does not invent missing values', () {
      final enrichment = PrivateLeagueCalculator.enrich(
        leagueId: 42,
        userEntryId: 3,
        userRank: 3,
        userTotalPoints: 950,
        standings: const [],
        isPartial: true,
        isProvisional: true,
      );

      expect(enrichment.userRank, 3);
      expect(enrichment.gapToNextPoints, isNull);
      expect(enrichment.nextHigherRank, isNull);
      expect(enrichment.leaderTeamName, isNull);
      expect(enrichment.leaderPoints, isNull);
      expect(enrichment.isPartial, isTrue);
      expect(enrichment.isProvisional, isTrue);
    });
  });

  group('selectFeaturedPrivateLeague', () {
    test('selects the eligible league with smallest genuine gap', () {
      final selected = PrivateLeagueCalculator.selectFeaturedPrivateLeague([
        _enrichment(leagueId: 1, rank: 4, userPoints: 900, nextPoints: 940),
        _enrichment(leagueId: 2, rank: 3, userPoints: 900, nextPoints: 905),
        _enrichment(leagueId: 3, rank: 2, userPoints: 900, nextPoints: 920),
      ]);

      expect(selected?.leagueId, 2);
      expect(selected?.gapToNextPoints, 5);
    });

    test('breaks ties deterministically by league id', () {
      final selected = PrivateLeagueCalculator.selectFeaturedPrivateLeague([
        _enrichment(leagueId: 9, rank: 3, userPoints: 900, nextPoints: 905),
        _enrichment(leagueId: 4, rank: 2, userPoints: 900, nextPoints: 905),
      ]);

      expect(selected?.leagueId, 4);
    });

    test('excludes rank 1, partial, incomplete, and inconsistent data', () {
      final selected = PrivateLeagueCalculator.selectFeaturedPrivateLeague([
        _enrichment(leagueId: 1, rank: 1, userPoints: 1000, nextPoints: null),
        _enrichment(
          leagueId: 2,
          rank: 3,
          userPoints: 900,
          nextPoints: 901,
          isPartial: true,
        ),
        const LeagueEnrichment(
          leagueId: 3,
          userRank: 3,
          userTotalPoints: 900,
          gapToNextPoints: 1,
        ),
        const LeagueEnrichment(
          leagueId: 4,
          userRank: 3,
          userTotalPoints: 900,
          nextHigherRank: 2,
          nextHigherTeamName: 'Second',
          nextHigherPoints: 901,
          gapToNextPoints: 5,
        ),
        const LeagueEnrichment(
          leagueId: 5,
          userRank: 3,
          userTotalPoints: 900,
          nextHigherRank: 1,
          nextHigherTeamName: 'Wrong row',
          nextHigherPoints: 901,
          gapToNextPoints: 1,
        ),
        const LeagueEnrichment(
          leagueId: 6,
          userRank: 3,
          userTotalPoints: 900,
          nextHigherRank: 2,
          nextHigherTeamName: 'Second',
          nextHigherPoints: 899,
          gapToNextPoints: -1,
        ),
        const LeagueEnrichment(
          leagueId: 7,
          userRank: 3,
          userTotalPoints: 900,
          nextHigherRank: 2,
          nextHigherTeamName: 'Second',
          nextHigherPoints: 905,
          gapToNextPoints: 5,
        ),
      ]);

      expect(selected?.leagueId, 7);
    });

    test('zero-point gap is eligible and selected', () {
      final selected = PrivateLeagueCalculator.selectFeaturedPrivateLeague([
        _enrichment(leagueId: 1, rank: 2, userPoints: 900, nextPoints: 910),
        _enrichment(leagueId: 2, rank: 3, userPoints: 900, nextPoints: 900),
      ]);

      expect(selected?.leagueId, 2);
      expect(selected?.gapToNextPoints, 0);
    });

    test('provisional league with consistent gap is eligible', () {
      final selected = PrivateLeagueCalculator.selectFeaturedPrivateLeague([
        _enrichment(
          leagueId: 1,
          rank: 2,
          userPoints: 900,
          nextPoints: 905,
          isProvisional: true,
        ),
      ]);

      expect(selected?.leagueId, 1);
      expect(selected?.isProvisional, isTrue);
    });

    test('partial league remains ineligible even when provisional', () {
      final selected = PrivateLeagueCalculator.selectFeaturedPrivateLeague([
        _enrichment(
          leagueId: 1,
          rank: 2,
          userPoints: 900,
          nextPoints: 905,
          isPartial: true,
          isProvisional: true,
        ),
      ]);

      expect(selected, isNull);
    });

    test('returns null when no league has sufficient verified data', () {
      expect(
        PrivateLeagueCalculator.selectFeaturedPrivateLeague(const []),
        isNull,
      );
      expect(
        PrivateLeagueCalculator.selectFeaturedPrivateLeague([
          _enrichment(leagueId: 1, rank: 1, userPoints: 1000, nextPoints: null),
          _enrichment(
            leagueId: 2,
            rank: 3,
            userPoints: 900,
            nextPoints: 905,
            isPartial: true,
          ),
        ]),
        isNull,
      );
    });
  });
}

HomeLeagueStanding _standing({
  required int entryId,
  required int rank,
  required int points,
  required String team,
  String manager = 'Manager',
  int lastRank = 0,
}) {
  return HomeLeagueStanding(
    id: entryId,
    entryId: entryId,
    playerName: manager,
    teamName: team,
    rank: rank,
    lastRank: lastRank,
    eventTotal: 50,
    totalPoints: points,
  );
}

LeagueEnrichment _enrichment({
  required int leagueId,
  required int rank,
  required int userPoints,
  required int? nextPoints,
  bool isPartial = false,
  bool isProvisional = false,
}) {
  return LeagueEnrichment(
    leagueId: leagueId,
    userRank: rank,
    userTotalPoints: userPoints,
    nextHigherRank: nextPoints == null || rank <= 1 ? null : rank - 1,
    nextHigherTeamName: nextPoints == null ? null : 'Team ${rank - 1}',
    nextHigherPoints: nextPoints,
    gapToNextPoints: nextPoints == null ? null : nextPoints - userPoints,
    isPartial: isPartial,
    isProvisional: isProvisional,
  );
}
