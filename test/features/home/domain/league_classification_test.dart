import 'package:fantasy/features/home/data/models/home_league_metadata.dart';
import 'package:fantasy/features/home/domain/calculators/league_classification_calculator.dart';
import 'package:fantasy/features/home/domain/models/league_classification.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('LeagueClassificationCalculator', () {
    test('classifies private league from league_type x', () {
      expect(
        _classify(leagueType: 'x', shortName: null, name: 'Overall'),
        LeagueClassification.private,
      );
    });

    test('classifies overall system league as worldwide', () {
      expect(
        _classify(
          leagueType: 's',
          shortName: 'overall',
          name: 'Some Display Name',
        ),
        LeagueClassification.worldwide,
      );
    });

    test('classifies region system league as national', () {
      expect(
        _classify(
          leagueType: 's',
          shortName: 'region-123',
          name: 'Some Display Name',
        ),
        LeagueClassification.national,
      );
    });

    test('never classifies by display name', () {
      expect(
        _classify(
          leagueType: 's',
          shortName: null,
          name: 'Overall Worldwide National League',
        ),
        LeagueClassification.officialUnclassified,
      );
      expect(
        _classify(leagueType: null, shortName: 'overall', name: 'Overall'),
        LeagueClassification.officialUnclassified,
      );
      expect(
        _classify(leagueType: 's', shortName: 'region', name: 'Region'),
        LeagueClassification.officialUnclassified,
      );
    });

    test('other system league types are official but unclassified', () {
      for (final shortName in [
        'event-1',
        'broadcast-1',
        'partner-1',
        'top-percent',
        'OVERALL',
        'REGION-1',
        '',
      ]) {
        expect(
          _classify(leagueType: 's', shortName: shortName, name: ''),
          LeagueClassification.officialUnclassified,
          reason: 'short_name=$shortName must not be guessed',
        );
      }
    });

    test('unknown league types and missing metadata are unclassified', () {
      for (final leagueType in [
        null,
        '',
        'private',
        'x ',
        'X',
        's ',
        'event',
      ]) {
        expect(
          _classify(
            leagueType: leagueType,
            shortName: 'overall',
            name: 'Overall',
          ),
          LeagueClassification.officialUnclassified,
          reason: 'league_type=$leagueType must not be guessed',
        );
      }
    });

    test('private classification requires exact official league_type x', () {
      expect(
        _classify(leagueType: 'X', shortName: null, name: 'Private'),
        LeagueClassification.officialUnclassified,
      );
      expect(
        _classify(leagueType: 'x', shortName: 'region-1', name: 'National'),
        LeagueClassification.private,
      );
    });
  });
}

LeagueClassification _classify({
  required String? leagueType,
  required String? shortName,
  required String name,
}) {
  return LeagueClassificationCalculator.classify(
    HomeLeagueMetadata(
      id: 1,
      name: name,
      leagueType: leagueType,
      shortName: shortName,
      entryRank: 1,
      entryLastRank: 1,
      entryPercentileRank: 50,
      rawMemberCount: null,
    ),
  );
}
