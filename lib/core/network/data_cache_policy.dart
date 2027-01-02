/// Initial in-memory freshness policy for FPL API resources.
class DataCachePolicy {
  DataCachePolicy._();

  static const bootstrapTtl = Duration(minutes: 5);
  static const managerTtl = Duration(seconds: 30);
  static const picksTtl = Duration(seconds: 20);
  static const playerEventStatsTtl = Duration(minutes: 10);
  static const fixturesTtl = Duration(seconds: 30);
  static const leagueStandingsPageTtl = Duration(minutes: 2);
}
