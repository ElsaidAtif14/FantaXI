import 'package:fantasy/features/home/data/models/home_league_metadata.dart';
import 'package:fantasy/features/home/domain/models/league_enrichment.dart';

/// Official league groups and verified private-league enrichments for Home.
class HomeLeagueCollection {
  HomeLeagueCollection({
    required List<HomeLeagueMetadata> worldwide,
    required List<HomeLeagueMetadata> national,
    required List<HomeLeagueMetadata> unclassified,
    required List<HomeLeagueMetadata> privateLeagues,
    required List<LeagueEnrichment> privateEnrichments,
    required this.featuredPrivateLeague,
    required this.featuredCoverageComplete,
    required Set<int> incompleteLeagueIds,
    required Set<(int, int)> failedPages,
    required Set<(int, int)> stalePages,
  }) : worldwide = List.unmodifiable(worldwide),
       national = List.unmodifiable(national),
       unclassified = List.unmodifiable(unclassified),
       privateLeagues = List.unmodifiable(privateLeagues),
       privateEnrichments = List.unmodifiable(privateEnrichments),
       incompleteLeagueIds = Set.unmodifiable(incompleteLeagueIds),
       failedPages = Set.unmodifiable(failedPages),
       stalePages = Set.unmodifiable(stalePages);

  final List<HomeLeagueMetadata> worldwide;
  final List<HomeLeagueMetadata> national;
  final List<HomeLeagueMetadata> unclassified;
  final List<HomeLeagueMetadata> privateLeagues;
  final List<LeagueEnrichment> privateEnrichments;
  final LeagueEnrichment? featuredPrivateLeague;
  final bool featuredCoverageComplete;
  final Set<int> incompleteLeagueIds;

  /// Required pages that were missing or failed on the last attempt.
  final Set<(int, int)> failedPages;

  /// Failed required pages whose previously verified page was retained.
  final Set<(int, int)> stalePages;

  List<HomeLeagueMetadata> get allLeagues => [
    ...worldwide,
    ...national,
    ...unclassified,
    ...privateLeagues,
  ];

  bool get isEmpty => allLeagues.isEmpty;

  LeagueEnrichment? enrichmentFor(int leagueId) {
    for (final enrichment in privateEnrichments) {
      if (enrichment.leagueId == leagueId) return enrichment;
    }
    return null;
  }
}
