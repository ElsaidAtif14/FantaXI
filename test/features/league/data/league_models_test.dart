import 'package:fantasy/features/league/data/models/league_response_model.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('LeagueDetails.fromJson', () {
    test('parses details and defaults the name', () {
      final details = LeagueDetails.fromJson({
        'id': 42,
        'name': 'Office',
        'created': '2026-01-01',
        'admin_entry': 7,
        'has_cup': true,
      });
      final defaulted = LeagueDetails.fromJson({'id': 1});

      expect(details.id, 42);
      expect(details.name, 'Office');
      expect(details.created, '2026-01-01');
      expect(details.adminEntry, 7);
      expect(details.hasCup, isTrue);
      expect(defaulted.name, 'Unknown League');
      expect(defaulted.created, isNull);
      expect(defaulted.adminEntry, isNull);
      expect(defaulted.hasCup, isNull);
    });

    test('throws when required ID is missing or wrong type', () {
      expect(() => LeagueDetails.fromJson({'name': 'x'}), throwsA(isA<TypeError>()));
      expect(
        () => LeagueDetails.fromJson({'id': '42', 'name': 'x'}),
        throwsA(isA<TypeError>()),
      );
    });
  });

  group('LeagueStanding.fromJson', () {
    test('parses full row and movement', () {
      final standing = LeagueStanding.fromJson({
        'id': 11,
        'entry': 123,
        'player_name': 'Name',
        'entry_name': 'Team',
        'rank': 5,
        'last_rank': 8,
        'event_total': 55,
        'total': 510,
      });

      expect(standing.id, 11);
      expect(standing.entryId, 123);
      expect(standing.playerName, 'Name');
      expect(standing.teamName, 'Team');
      expect(standing.rank, 5);
      expect(standing.lastRank, 8);
      expect(standing.eventTotal, 55);
      expect(standing.totalPoints, 510);
      expect(standing.movement, 3);
    });

    test('falls back to entry as ID and sentinel defaults for optional fields', () {
      final standing = LeagueStanding.fromJson({'entry': 123});

      expect(standing.id, 123);
      expect(standing.entryId, 123);
      expect(standing.playerName, 'Unknown');
      expect(standing.teamName, 'Unknown Team');
      expect(standing.rank, 0);
      expect(standing.lastRank, 0);
      expect(standing.eventTotal, 0);
      expect(standing.totalPoints, 0);
      expect(standing.movement, 1);
    });

    test('throws when entry ID is missing or malformed', () {
      expect(() => LeagueStanding.fromJson({'id': 1}), throwsA(isA<TypeError>()));
      expect(
        () => LeagueStanding.fromJson({'entry': '123'}),
        throwsA(isA<TypeError>()),
      );
      expect(
        () => LeagueStanding.fromJson({'entry': 123, 'rank': '5'}),
        throwsA(isA<TypeError>()),
      );
      expect(
        () => LeagueStanding.fromJson({'entry': 123, 'player_name': 7}),
        throwsA(isA<TypeError>()),
      );
    });
  });

  group('LeagueResponseModel.fromJson', () {
    test('parses nested response with defaults for missing optional fields', () {
      final response = LeagueResponseModel.fromJson({
        'league': {'id': 42, 'name': 'Office'},
        'standings': {
          'results': [
            {'entry': 123},
          ],
          'has_next': true,
        },
        'last_updated_data': '2026-10-20T12:00:00Z',
      });

      expect(response.league.id, 42);
      expect(response.standings.single.entryId, 123);
      expect(response.hasNextPage, isTrue);
      expect(response.lastUpdated, '2026-10-20T12:00:00Z');

      final defaults = LeagueResponseModel.fromJson({
        'league': {'id': 42, 'name': 'Office'},
        'standings': {'results': []},
      });

      expect(defaults.hasNextPage, isFalse);
      expect(defaults.lastUpdated, '');
      expect(defaults.standings, isEmpty);
    });

    test('hasNextPage requires a boolean value', () {
      final response = LeagueResponseModel.fromJson({
        'league': {'id': 42, 'name': 'Office'},
        'standings': {
          'results': [],
          'has_next': false,
        },
      });

      expect(response.hasNextPage, isFalse);
      // Characterization: a non-boolean has_next throws a TypeError instead
      // of coercing to false.
      expect(
        () => LeagueResponseModel.fromJson({
          'league': {'id': 42, 'name': 'Office'},
          'standings': {
            'results': [],
            'has_next': 'true',
          },
        }),
        throwsA(isA<TypeError>()),
      );
    });

    test('throws when nested payload is missing or malformed', () {
      expect(
        () => LeagueResponseModel.fromJson({
          'standings': {'results': []},
        }),
        throwsA(isA<TypeError>()),
      );
      expect(
        () => LeagueResponseModel.fromJson({
          'league': {'id': 42, 'name': 'Office'},
        }),
        throwsA(isA<NoSuchMethodError>()),
      );
      expect(
        () => LeagueResponseModel.fromJson({
          'league': {'id': 42, 'name': 'Office'},
          'standings': {'results': 'bad'},
        }),
        throwsA(isA<TypeError>()),
      );
      expect(
        () => LeagueResponseModel.fromJson({
          'league': {'id': 42, 'name': 'Office'},
          'standings': {
            'results': [1],
          },
        }),
        throwsA(isA<TypeError>()),
      );
    });
  });
}
