/// Verified gap between the user and the actual standings row one place above.
class GapToNext {
  const GapToNext({
    required this.nextHigherRank,
    required this.nextHigherTeamName,
    required this.nextHigherPoints,
    required this.userPoints,
    required this.gapPoints,
  });

  final int nextHigherRank;
  final String nextHigherTeamName;
  final int nextHigherPoints;
  final int userPoints;
  final int gapPoints;
}

/// Actual first-place standings row.
class LeagueLeader {
  const LeagueLeader({
    required this.teamName,
    required this.managerName,
    required this.points,
  });

  final String teamName;
  final String managerName;
  final int points;
}

/// Enriched private-league presentation data. Every value is optional when the
/// corresponding standings evidence has not been loaded or verified.
class LeagueEnrichment {
  const LeagueEnrichment({
    required this.leagueId,
    this.leagueName,
    this.userEntryId,
    this.userRank,
    this.userTotalPoints,
    this.previousRank,
    this.nextHigherRank,
    this.nextHigherTeamName,
    this.nextHigherPoints,
    this.gapToNextPoints,
    this.leaderTeamName,
    this.leaderManagerName,
    this.leaderPoints,
    this.verifiedMemberCount,
    this.isPartial = false,
    this.isProvisional = false,
  });

  final int leagueId;
  final String? leagueName;
  final int? userEntryId;
  final int? userRank;
  final int? userTotalPoints;
  final int? previousRank;
  final int? nextHigherRank;
  final String? nextHigherTeamName;
  final int? nextHigherPoints;
  final int? gapToNextPoints;
  final String? leaderTeamName;
  final String? leaderManagerName;
  final int? leaderPoints;
  final int? verifiedMemberCount;
  final bool isPartial;
  final bool isProvisional;

  /// Rank movement where positive means moved up. `lastRank == 0` is a new /
  /// unranked marker, not synthetic upward movement, so it resolves to null.
  int? get movement {
    final previous = previousRank;
    final current = userRank;
    if (previous == null || previous <= 0 || current == null || current <= 0) {
      return null;
    }
    return previous - current;
  }
}
