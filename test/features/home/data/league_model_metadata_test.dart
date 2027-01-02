import 'package:fantasy/features/home/data/models/home_league_metadata.dart';
import 'package:fantasy/features/manager/data/models/fantasy_manager_model.dart';
import 'package:fantasy/features/manager/data/models/league_model.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('LeagueModel metadata', () {
    test('preserves legacy fields and official raw metadata', () {
      final league = LeagueModel.fromJson({
        'id': 42,
        'name': 'Office Rivals',
        'entry_rank': 5,
        'entry_last_rank': 8,
        'entry_percentile_rank': 92,
        'league_type': 'x',
        'short_name': 'office',
        'rank_count': 25,
      });

      expect(league.id, 42);
      expect(league.name, 'Office Rivals');
      expect(league.rank, 5);
      expect(league.lastRank, 8);
      expect(league.percentile, 92);
      expect(league.rankMovement, 3);
      expect(league.leagueType, 'x');
      expect(league.shortName, 'office');
      expect(league.rawMemberCount, 25);
      expect(league.rawPercentileRank, 92);
    });

    test('keeps legacy percentile default while rejecting negative metadata', () {
      final league = LeagueModel.fromJson({
        'id': 42,
        'name': 'Malformed',
        'entry_rank': -2,
        'entry_last_rank': null,
        'entry_percentile_rank': -5,
        'league_type': '  ',
        'short_name': '   ',
        'rank_count': -1,
      });

      expect(league.id, 42);
      expect(league.name, 'Malformed');
      expect(league.rank, -2);
      expect(league.lastRank, isNull);
      expect(league.percentile, -5);
      expect(league.leagueType, isNull);
      expect(league.shortName, isNull);
      expect(league.rawMemberCount, isNull);
      expect(league.rawPercentileRank, isNull);
    });

    test('preserves legacy strict parsing for missing required fields', () {
      expect(() => LeagueModel.fromJson(const {}), throwsA(anything));
    });

    test('fromLeagueModel maps to Home metadata without verifying members', () {
      final league = LeagueModel.fromJson({
        'id': 42,
        'name': 'Office Rivals',
        'entry_rank': 5,
        'entry_last_rank': 8,
        'entry_percentile_rank': 92,
        'league_type': 'x',
        'rank_count': 25,
      });

      final metadata = HomeLeagueMetadata.fromLeagueModel(league);

      expect(metadata.id, 42);
      expect(metadata.name, 'Office Rivals');
      expect(metadata.leagueType, 'x');
      expect(metadata.shortName, isNull);
      expect(metadata.entryRank, 5);
      expect(metadata.entryLastRank, 8);
      expect(metadata.entryPercentileRank, 92);
      expect(metadata.rawMemberCount, 25);
      expect(metadata.memberCountVerified, isFalse);
      expect(metadata.verifiedMemberCount, isNull);
    });

    test('fromLeagueModel drops negative ranks', () {
      final league = LeagueModel.fromJson({
        'id': 7,
        'name': 'Malformed',
        'entry_rank': -1,
        'entry_last_rank': -3,
        'league_type': 'x',
      });

      final metadata = HomeLeagueMetadata.fromLeagueModel(league);

      expect(metadata.entryRank, isNull);
      expect(metadata.entryLastRank, isNull);
    });
  });

  group('FantasyManagerModel league preservation', () {
    test('exposes every classic league in order alongside filtered groups', () {
      final manager = FantasyManagerModel.fromJson({
        'id': 123,
        'name': 'Test FC',
        'player_first_name': 'Test',
        'player_last_name': 'Manager',
        'summary_overall_points': 500,
        'summary_overall_rank': 10000,
        'summary_event_points': 50,
        'current_event': 7,
        'entered_events': [1, 2, 7],
        'last_deadline_bank': 15,
        'last_deadline_value': 1005,
        'leagues': {
          'classic': [
            {
              'id': 1,
              'name': 'Private',
              'league_type': 'x',
              'entry_rank': 3,
              'entry_last_rank': 4,
              'rank_count': 20,
            },
            {
              'id': 314,
              'name': 'Overall',
              'league_type': 's',
              'short_name': 'overall',
              'entry_rank': 1000,
            },
            {
              'id': 2,
              'name': 'Second Private',
              'league_type': 'x',
              'entry_rank': 2,
              'entry_last_rank': 2,
            },
            {
              'id': 3,
              'name': 'Unclassified',
              'league_type': null,
              'entry_rank': 4,
            },
          ],
          'cup_matches': [],
        },
      });

      expect(manager.allClassicLeagues.map((l) => l.id), [1, 314, 2, 3]);
      expect(manager.classicLeagues.map((l) => l.id), [1, 2]);
      expect(manager.globalLeagues.map((l) => l.id), [314]);
      expect(manager.globalLeagues.single.shortName, 'overall');
      expect(manager.allClassicLeagues.first.rawMemberCount, 20);
      expect(manager.bank, 1.5);
      expect(manager.teamValue, 100.5);
    });

    test('preserves legacy strict parsing and empty league collections', () {
      final manager = FantasyManagerModel.fromJson({
        'id': 9,
        'name': 'Minimal',
        'player_first_name': 'A',
        'player_last_name': 'B',
        'summary_overall_points': 10,
        'summary_overall_rank': 1,
        'summary_event_points': 1,
        'current_event': 1,
        'entered_events': [1],
        'last_deadline_bank': 0,
        'last_deadline_value': 0,
        'leagues': {'classic': [], 'cup_matches': []},
      });

      expect(manager.id, 9);
      expect(manager.allClassicLeagues, isEmpty);
      expect(manager.classicLeagues, isEmpty);
      expect(manager.globalLeagues, isEmpty);
      expect(manager.cupMatches, isEmpty);
      expect(manager.enteredEvents, [1]);

      expect(
        () => FantasyManagerModel.fromJson({
          'id': 9,
          'leagues': {'classic': null},
        }),
        throwsA(anything),
      );
    });

    test('constructor derives allClassicLeagues when omitted', () {
      final manager = FantasyManagerModel(
        id: 1,
        teamName: 'Team',
        playerFirstName: 'A',
        playerLastName: 'B',
        totalPoints: 10,
        overallRank: 1,
        eventPoints: 1,
        currentEvent: 1,
        enteredEvents: const [1],
        bank: 0,
        teamValue: 0,
        classicLeagues: [LeagueModel.dummy()],
        globalLeagues: [
          LeagueModel(
            id: 2,
            name: 'Overall',
            percentile: 0,
            leagueType: 's',
            shortName: 'overall',
          ),
        ],
        cupMatches: const [],
      );

      expect(manager.allClassicLeagues.map((l) => l.id), [0, 2]);
    });
  });
}
