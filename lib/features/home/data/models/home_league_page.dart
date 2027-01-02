import 'package:fantasy/features/home/data/models/home_league_standing.dart';

/// One page of a classic-league standings response parsed for Home.
class HomeLeaguePage {
  const HomeLeaguePage({
    required this.page,
    required this.standings,
    required this.hasNext,
    this.lastUpdated,
  });

  final int page;
  final List<HomeLeagueStanding> standings;
  final bool hasNext;
  final String? lastUpdated;

  factory HomeLeaguePage.fromJson(
    Map<String, dynamic> json, {
    required int page,
  }) {
    final standingsJson = json['standings'];
    final standingsMap =
        standingsJson is Map
            ? Map<String, dynamic>.from(standingsJson)
            : const <String, dynamic>{};
    final results = standingsMap['results'];
    final standings =
        results is List
            ? results
                .whereType<Map>()
                .map(
                  (item) => HomeLeagueStanding.fromJson(
                    Map<String, dynamic>.from(item),
                  ),
                )
                .toList(growable: false)
            : <HomeLeagueStanding>[];
    final lastUpdated = json['last_updated_data'];

    return HomeLeaguePage(
      page: page,
      standings: List.unmodifiable(standings),
      hasNext: standingsMap['has_next'] == true,
      lastUpdated:
          lastUpdated is String && lastUpdated.trim().isNotEmpty
              ? lastUpdated.trim()
              : null,
    );
  }
}
