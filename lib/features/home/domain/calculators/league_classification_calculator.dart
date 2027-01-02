import 'package:fantasy/features/home/data/models/home_league_metadata.dart';
import 'package:fantasy/features/home/domain/models/league_classification.dart';

class LeagueClassificationCalculator {
  const LeagueClassificationCalculator();

  /// Classifies only from official FPL metadata; display names are never used.
  static LeagueClassification classify(HomeLeagueMetadata metadata) {
    final leagueType = metadata.leagueType;
    final shortName = metadata.shortName;

    if (leagueType == 'x') {
      return LeagueClassification.private;
    }
    if (leagueType == 's') {
      if (shortName == 'overall') {
        return LeagueClassification.worldwide;
      }
      if (shortName != null && shortName.startsWith('region-')) {
        return LeagueClassification.national;
      }
    }
    return LeagueClassification.officialUnclassified;
  }
}
