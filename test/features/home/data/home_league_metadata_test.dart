import 'package:fantasy/features/home/data/models/home_league_metadata.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('HomeLeagueMetadata.fromJson', () {
    test('retains official classification and rank metadata', () {
      final metadata = HomeLeagueMetadata.fromJson({
        'id': 123,
        'name': 'Office Rivals',
        'league_type': 'x',
        'short_name': null,
        'entry_rank': 5,
        'entry_last_rank': 8,
        'entry_percentile_rank': 92,
        'rank_count': 42,
      });

      expect(metadata.id, 123);
      expect(metadata.name, 'Office Rivals');
      expect(metadata.leagueType, 'x');
      expect(metadata.shortName, isNull);
      expect(metadata.entryRank, 5);
      expect(metadata.entryLastRank, 8);
      expect(metadata.entryPercentileRank, 92);
      expect(metadata.rawMemberCount, 42);
      expect(metadata.memberCountVerified, isFalse);
      expect(metadata.verifiedMemberCount, isNull);
    });

    test('retains official system league short names', () {
      final overall = HomeLeagueMetadata.fromJson({
        'id': 314,
        'name': 'Overall',
        'league_type': 's',
        'short_name': 'overall',
        'entry_rank': 1000,
        'entry_last_rank': 900,
        'entry_percentile_rank': 99,
      });
      final region = HomeLeagueMetadata.fromJson({
        'id': 315,
        'name': 'Egypt',
        'league_type': 's',
        'short_name': 'region-123',
      });

      expect(overall.leagueType, 's');
      expect(overall.shortName, 'overall');
      expect(region.shortName, 'region-123');
      expect(region.entryRank, isNull);
    });

    test('retains zero previous rank without treating it as ranked', () {
      final metadata = HomeLeagueMetadata.fromJson({
        'id': 9,
        'name': 'New Entry League',
        'league_type': 'x',
        'entry_rank': 0,
        'entry_last_rank': 0,
      });

      expect(metadata.entryRank, 0);
      expect(metadata.entryLastRank, 0);
    });

    test('parses numeric strings and trims metadata fields', () {
      final metadata = HomeLeagueMetadata.fromJson({
        'id': '77',
        'name': 'Friends',
        'league_type': ' x ',
        'short_name': ' overall ',
        'entry_rank': '12',
        'entry_last_rank': '10',
        'entry_percentile_rank': '80',
        'rank_count': '25',
      });

      expect(metadata.id, 77);
      expect(metadata.leagueType, 'x');
      expect(metadata.shortName, 'overall');
      expect(metadata.entryRank, 12);
      expect(metadata.entryLastRank, 10);
      expect(metadata.entryPercentileRank, 80);
      expect(metadata.rawMemberCount, 25);
    });

    test('handles missing and malformed fields safely', () {
      final metadata = HomeLeagueMetadata.fromJson({
        'id': 'not-an-int',
        'name': 123,
        'league_type': 5,
        'short_name': '   ',
        'entry_rank': -1,
        'entry_last_rank': 'bad',
        'entry_percentile_rank': -20,
        'rank_count': -3,
      });

      expect(metadata.id, 0);
      expect(metadata.name, '');
      expect(metadata.leagueType, isNull);
      expect(metadata.shortName, isNull);
      expect(metadata.entryRank, isNull);
      expect(metadata.entryLastRank, isNull);
      expect(metadata.entryPercentileRank, isNull);
      expect(metadata.rawMemberCount, isNull);
      expect(metadata.memberCountVerified, isFalse);
      expect(metadata.verifiedMemberCount, isNull);
    });

    test('verified member count is returned only when explicitly verified', () {
      const metadata = HomeLeagueMetadata(
        id: 1,
        name: 'League',
        leagueType: 'x',
        shortName: null,
        entryRank: 2,
        entryLastRank: 3,
        entryPercentileRank: 50,
        rawMemberCount: 10,
        memberCountVerified: true,
      );

      expect(metadata.verifiedMemberCount, 10);

      const unverified = HomeLeagueMetadata(
        id: 1,
        name: 'League',
        leagueType: 'x',
        shortName: null,
        entryRank: 2,
        entryLastRank: 3,
        entryPercentileRank: 50,
        rawMemberCount: 10,
      );

      expect(unverified.memberCountVerified, isFalse);
      expect(unverified.verifiedMemberCount, isNull);
    });
  });
}
