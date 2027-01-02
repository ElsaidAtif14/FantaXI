import 'package:fantasy/features/manager/data/models/fantasy_manager_model.dart';
import 'package:fantasy/features/manager/data/models/league_model.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('LeagueModel.fromJson', () {
    test('parses raw metadata and derives rank movement', () {
      final league = LeagueModel.fromJson({
        'id': 1,
        'name': 'Private',
        'league_type': ' x ',
        'short_name': ' overall ',
        'entry_rank': 3,
        'entry_last_rank': 8,
        'entry_percentile_rank': 90,
        'rank_count': 20,
      });

      expect(league.id, 1);
      expect(league.name, 'Private');
      expect(league.rank, 3);
      expect(league.lastRank, 8);
      expect(league.percentile, 90);
      expect(league.leagueType, 'x');
      expect(league.shortName, 'overall');
      expect(league.rawMemberCount, 20);
      expect(league.rawPercentileRank, 90);
      expect(league.rankMovement, 5);
    });

    test('normalizes blank and invalid metadata to null', () {
      final league = LeagueModel.fromJson({
        'id': 1,
        'name': 'Private',
        'league_type': '  ',
        'short_name': 5,
        'entry_rank': 3,
        'entry_last_rank': 8,
        'entry_percentile_rank': 0,
        'rank_count': 0,
      });

      expect(league.leagueType, isNull);
      expect(league.shortName, isNull);
      expect(league.rawMemberCount, 0);
      expect(league.rawPercentileRank, 0);
      expect(league.percentile, 0);
    });

    test('parses numeric strings for raw member count and requires core fields', () {
      final league = LeagueModel.fromJson({
        'id': 1,
        'name': 'Private',
        'rank_count': '15',
      });

      expect(league.rawMemberCount, 15);
      expect(league.rawPercentileRank, isNull);
      expect(() => LeagueModel.fromJson({'name': 'x'}), throwsA(isA<TypeError>()));
      expect(() => LeagueModel.fromJson({'id': 1}), throwsA(isA<TypeError>()));
      // Characterization: rawPercentileRank is parsed from a string, but
      // percentile receives the same value directly as an int, so a numeric
      // string still throws before construction completes.
      expect(
        () => LeagueModel.fromJson({
          'id': 1,
          'name': 'Private',
          'entry_percentile_rank': '75',
        }),
        throwsA(isA<TypeError>()),
      );
    });
  });

  group('FantasyManagerModel.fromJson', () {
    Map<String, dynamic> validJson() => {
      'id': 123,
      'name': 'Test FC',
      'player_first_name': 'Test',
      'player_last_name': 'Manager',
      'summary_overall_points': 500,
      'summary_overall_rank': 10000,
      'summary_event_points': 55,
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
          },
          {
            'id': 314,
            'name': 'Overall',
            'league_type': 's',
            'short_name': 'overall',
            'entry_rank': 1000,
          },
        ],
        'cup_matches': [],
      },
    };

    test('parses manager fields and partitions classic leagues', () {
      final manager = FantasyManagerModel.fromJson(validJson());

      expect(manager.id, 123);
      expect(manager.teamName, 'Test FC');
      expect(manager.fullName, 'Test Manager');
      expect(manager.totalPoints, 500);
      expect(manager.overallRank, 10000);
      expect(manager.eventPoints, 55);
      expect(manager.currentEvent, 7);
      expect(manager.enteredEvents, [1, 2, 7]);
      expect(manager.bank, 1.5);
      expect(manager.teamValue, 100.5);
      expect(manager.classicLeagues.map((l) => l.id), [1]);
      expect(manager.globalLeagues.map((l) => l.id), [314]);
      expect(manager.allClassicLeagues.map((l) => l.id), [1, 314]);
      expect(manager.cupMatches, isEmpty);
      expect(manager.totalPlayedGWs, 3);
      expect(manager.activeGW, 7);
    });

    test('parses cup matches using the manager ID for home/away context', () {
      final json = validJson();
      (json['leagues'] as Map<String, dynamic>)['cup_matches'] = [
        {
          'entry_1_entry': 123,
          'entry_1_player_name': 'Me',
          'entry_2_entry': 456,
          'entry_2_player_name': 'Opponent',
          'entry_1_points': 55,
          'entry_2_points': 40,
          'event': 7,
          'winner': 123,
          'knockout_name': 'Final',
        },
      ];

      final manager = FantasyManagerModel.fromJson(json);
      final match = manager.cupMatches.single;

      expect(match.event, 7);
      expect(match.opponentName, 'Opponent');
      expect(match.myPoints, 55);
      expect(match.opponentPoints, 40);
      expect(match.isWinner, isTrue);
      expect(match.knockoutName, 'Final');
    });

    test('throws when required manager or league collections are missing', () {
      for (final key in [
        'id',
        'name',
        'player_first_name',
        'player_last_name',
        'summary_overall_points',
        'summary_overall_rank',
        'summary_event_points',
        'current_event',
        'entered_events',
        'leagues',
      ]) {
        final json = validJson()..remove(key);
        expect(
          () => FantasyManagerModel.fromJson(json),
          throwsA(anything),
          reason: 'missing $key should throw',
        );
      }

      final noClassic = validJson();
      (noClassic['leagues'] as Map<String, dynamic>).remove('classic');
      expect(
        () => FantasyManagerModel.fromJson(noClassic),
        throwsA(anything),
      );

      final noCupMatches = validJson();
      (noCupMatches['leagues'] as Map<String, dynamic>).remove('cup_matches');
      expect(
        () => FantasyManagerModel.fromJson(noCupMatches),
        throwsA(anything),
      );
    });
  });
}
