import 'package:fantasy/features/home/data/models/home_league_page.dart';
import 'package:fantasy/features/home/data/models/home_league_standing.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('HomeLeagueStanding.fromJson', () {
    test('parses numeric strings, trims them, and preserves zero values', () {
      final standing = HomeLeagueStanding.fromJson({
        'id': ' 7 ',
        'entry': '123',
        'player_name': 'Name',
        'entry_name': 'Team',
        'rank': '0',
        'last_rank': 5.9,
        'event_total': '55',
        'total': '510',
      });

      expect(standing.id, 7);
      expect(standing.entryId, 123);
      expect(standing.playerName, 'Name');
      expect(standing.teamName, 'Team');
      expect(standing.rank, 0);
      expect(standing.lastRank, 5);
      expect(standing.eventTotal, 55);
      expect(standing.totalPoints, 510);
    });

    test('leaves malformed and non-string fields null', () {
      final standing = HomeLeagueStanding.fromJson({
        'entry': 'bad',
        'player_name': 123,
        'entry_name': null,
        'rank': '1.5',
        'last_rank': true,
        'event_total': [],
        'total': {'value': 1},
      });

      expect(standing.id, isNull);
      expect(standing.entryId, isNull);
      expect(standing.playerName, isNull);
      expect(standing.teamName, isNull);
      expect(standing.rank, isNull);
      expect(standing.lastRank, isNull);
      expect(standing.eventTotal, isNull);
      expect(standing.totalPoints, isNull);
    });

    test('falls back from missing id to entry for id field', () {
      final standing = HomeLeagueStanding.fromJson({'entry': 77});

      expect(standing.id, 77);
      expect(standing.entryId, 77);
    });
  });

  group('HomeLeaguePage.fromJson', () {
    test('parses standings, trims last update, and detects next page', () {
      final page = HomeLeaguePage.fromJson({
        'standings': {
          'results': [
            {'entry': 1, 'rank': 1},
            'not-a-map',
            {'entry': 2, 'rank': 2},
          ],
          'has_next': true,
        },
        'last_updated_data': '  2026-10-20T12:00:00Z  ',
      }, page: 3);

      expect(page.page, 3);
      expect(page.standings.map((s) => s.entryId), [1, 2]);
      expect(page.hasNext, isTrue);
      expect(page.lastUpdated, '2026-10-20T12:00:00Z');
      expect(() => page.standings.add(HomeLeagueStanding.fromJson({})), throwsUnsupportedError);
    });

    test('returns an empty page for missing or malformed standings', () {
      final missing = HomeLeaguePage.fromJson({}, page: 1);
      final nonMap = HomeLeaguePage.fromJson({'standings': []}, page: 2);
      final nonListResults = HomeLeaguePage.fromJson({
        'standings': {'results': 'bad', 'has_next': 'true'},
      }, page: 3);

      expect(missing.standings, isEmpty);
      expect(missing.hasNext, isFalse);
      expect(missing.lastUpdated, isNull);
      expect(nonMap.standings, isEmpty);
      expect(nonListResults.standings, isEmpty);
      expect(nonListResults.hasNext, isFalse);
    });

    test('treats blank or non-string lastUpdated as null', () {
      final blank = HomeLeaguePage.fromJson({
        'standings': {'results': []},
        'last_updated_data': '   ',
      }, page: 1);
      final nonString = HomeLeaguePage.fromJson({
        'standings': {'results': []},
        'last_updated_data': 123,
      }, page: 1);

      expect(blank.lastUpdated, isNull);
      expect(nonString.lastUpdated, isNull);
    });
  });
}
