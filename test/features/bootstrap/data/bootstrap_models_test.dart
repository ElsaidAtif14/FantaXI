import 'package:fantasy/features/bootstrap/data/models/bootstrap_model.dart';
import 'package:fantasy/features/bootstrap/data/models/gameweek_model.dart';
import 'package:fantasy/features/bootstrap/data/models/player_model.dart';
import 'package:fantasy/features/bootstrap/data/models/team_model.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('PlayerModel.fromJson', () {
    test('parses numeric strings and coerces malformed optional values', () {
      final player = PlayerModel.fromJson({
        'id': 7,
        'first_name': 'Bukayo',
        'second_name': 'Saka',
        'web_name': 'Saka',
        'team': 1,
        'element_type': 3,
        'now_cost': 99,
        'photo': '123.jpg',
        'form': '6.5',
        'total_points': '42',
        'status': 'a',
        'news': null,
        'event_points': 9,
        'selected_by_percent': 12.3,
        'minutes': '450',
        'goals_scored': 3,
        'assists': '4',
        'clean_sheets': 'oops',
        'bonus': null,
      });

      expect(player.id, 7);
      expect(player.firstName, 'Bukayo');
      expect(player.secondName, 'Saka');
      expect(player.webName, 'Saka');
      expect(player.team, 1);
      expect(player.elementType, 3);
      expect(player.nowCost, 99);
      expect(player.photo, '123.jpg');
      expect(player.form, 6.5);
      expect(player.totalPoints, 42);
      expect(player.status, 'a');
      expect(player.news, '');
      expect(player.eventPoints, 9);
      expect(player.selectedByPercent, '12.3');
      expect(player.minutes, 450);
      expect(player.goalsScored, 3);
      expect(player.assists, 4);
      expect(player.cleanSheets, 0);
      expect(player.bonus, 0);
    });

    test('falls back to empty strings and zero values when fields are absent', () {
      final player = PlayerModel.fromJson({
        'id': 1,
        'team': 2,
        'element_type': 1,
        'now_cost': 40,
      });

      expect(player.firstName, '');
      expect(player.secondName, '');
      expect(player.webName, '');
      expect(player.photo, '');
      expect(player.form, 0.0);
      expect(player.totalPoints, 0);
      expect(player.status, '');
      expect(player.news, '');
      expect(player.eventPoints, 0);
      expect(player.selectedByPercent, '0');
      expect(player.minutes, 0);
      expect(player.goalsScored, 0);
      expect(player.assists, 0);
      expect(player.cleanSheets, 0);
      expect(player.bonus, 0);
    });

    test('does not coerce string IDs, prices, or teams', () {
      expect(
        () => PlayerModel.fromJson({
          'id': '1',
          'team': 1,
          'element_type': 1,
          'now_cost': 40,
        }),
        throwsA(isA<TypeError>()),
      );
      expect(
        () => PlayerModel.fromJson({'team': 1, 'element_type': 1, 'now_cost': 40}),
        throwsA(isA<TypeError>()),
      );
      expect(
        () => PlayerModel.fromJson({
          'id': 1,
          'team': '1',
          'element_type': 1,
          'now_cost': 40,
        }),
        throwsA(isA<TypeError>()),
      );
      expect(
        () => PlayerModel.fromJson({
          'id': 1,
          'team': 1,
          'element_type': 1,
          'now_cost': '40',
        }),
        throwsA(isA<TypeError>()),
      );
    });

    test('throws when form is a JSON number instead of a string', () {
      // Characterization: form is passed to double.tryParse without toString,
      // so FPL-like numeric form fields throw instead of parsing.
      expect(
        () => PlayerModel.fromJson({
          'id': 1,
          'team': 1,
          'element_type': 1,
          'now_cost': 40,
          'form': 5.0,
        }),
        throwsA(isA<TypeError>()),
      );
    });

    test('fallback form string handles invalid values', () {
      final player = PlayerModel.fromJson({
        'id': 1,
        'team': 1,
        'element_type': 1,
        'now_cost': 40,
        'form': 'not-a-number',
      });

      expect(player.form, 0.0);
    });
  });

  group('TeamModel.fromJson', () {
    test('uses sentinel defaults for optional fields', () {
      final team = TeamModel.fromJson({'id': 5});

      expect(team.id, 5);
      expect(team.name, 'Unknown Team');
      expect(team.shortName, 'UNK');
      expect(team.code, '');
    });

    test('stringifies numeric code and throws without ID', () {
      final team = TeamModel.fromJson({
        'id': 5,
        'name': 'Arsenal',
        'short_name': 'ARS',
        'code': 3,
      });

      expect(team.code, '3');
      expect(() => TeamModel.fromJson({}), throwsA(isA<TypeError>()));
    });
  });

  group('GameweekModel.fromJson', () {
    test('only accepts numeric IDs and literal true flags', () {
      final fromNumeric = GameweekModel.fromJson({
        'id': 12.9,
        'is_current': true,
        'is_next': false,
      });
      final fromString = GameweekModel.fromJson({
        'id': '12',
        'is_current': 1,
        'is_next': 'true',
      });

      expect(fromNumeric.id, 12);
      expect(fromNumeric.isCurrent, isTrue);
      expect(fromNumeric.isNext, isFalse);
      expect(fromString.id, 0);
      expect(fromString.isCurrent, isFalse);
      expect(fromString.isNext, isFalse);
    });
  });

  group('BootstrapModel.fromJson', () {
    test('builds lookup maps and filters malformed or zero-id gameweeks', () {
      final bootstrap = BootstrapModel.fromJson({
        'elements': [
          {
            'id': 1,
            'team': 10,
            'element_type': 1,
            'now_cost': 40,
          },
          {
            'id': 2,
            'team': 20,
            'element_type': 4,
            'now_cost': 100,
          },
        ],
        'teams': [
          {'id': 10, 'name': 'Team A'},
          {'id': 20, 'name': 'Team B'},
        ],
        'events': [
          {'id': 1, 'is_current': false, 'is_next': true},
          'not-a-map',
          {'id': 0, 'is_current': true},
          {'id': '7', 'is_current': true},
          {'id': 8, 'is_current': true},
        ],
      });

      expect(bootstrap.players.map((p) => p.id), [1, 2]);
      expect(bootstrap.getPlayer(2)?.team, 20);
      expect(bootstrap.getPlayer(999), isNull);
      expect(bootstrap.teams.map((t) => t.id), [10, 20]);
      expect(bootstrap.getTeam(10)?.name, 'Team A');
      expect(bootstrap.getTeam(999), isNull);
      expect(bootstrap.gameweeks.map((g) => g.id), [1, 8]);
      expect(bootstrap.currentEvent, 8);
    });

    test('defaults teams and gameweeks to empty when absent', () {
      final bootstrap = BootstrapModel.fromJson({'elements': []});

      expect(bootstrap.players, isEmpty);
      expect(bootstrap.playersMap, isEmpty);
      expect(bootstrap.teams, isEmpty);
      expect(bootstrap.teamsMap, isEmpty);
      expect(bootstrap.gameweeks, isEmpty);
      expect(bootstrap.currentEvent, isNull);
    });

    test('throws when elements is missing or malformed', () {
      expect(
        () => BootstrapModel.fromJson({
          'teams': [],
        }),
        throwsA(isA<TypeError>()),
      );
      expect(
        () => BootstrapModel.fromJson({
          'elements': 'not-a-list',
        }),
        throwsA(isA<TypeError>()),
      );
      expect(
        () => BootstrapModel.fromJson({
          'elements': [1],
        }),
        throwsA(isA<TypeError>()),
      );
      expect(
        () => BootstrapModel.fromJson({
          'elements': [],
          'events': 'not-a-list',
        }),
        throwsA(isA<TypeError>()),
      );
    });
  });
}
