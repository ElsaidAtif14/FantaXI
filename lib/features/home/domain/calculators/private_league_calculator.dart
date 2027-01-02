import 'package:fantasy/features/home/data/models/home_league_standing.dart';
import 'package:fantasy/features/home/domain/models/league_enrichment.dart';

class PrivateLeagueCalculator {
  const PrivateLeagueCalculator();

  static int? movement({int? previousRank, int? currentRank}) {
    if (previousRank == null ||
        previousRank <= 0 ||
        currentRank == null ||
        currentRank <= 0) {
      return null;
    }
    return previousRank - currentRank;
  }

  static HomeLeagueStanding? nextHigherStanding({
    required int? userRank,
    required Iterable<HomeLeagueStanding> standings,
  }) {
    if (userRank == null || userRank <= 1) return null;
    final expectedRank = userRank - 1;
    for (final row in standings) {
      if (row.rank == expectedRank) return row;
    }
    return null;
  }

  static GapToNext? gapToNext({
    required int? userRank,
    required int? userTotalPoints,
    required Iterable<HomeLeagueStanding> standings,
  }) {
    if (userRank == null || userRank <= 1 || userTotalPoints == null) {
      return null;
    }
    final next = nextHigherStanding(userRank: userRank, standings: standings);
    if (next == null) return null;

    final nextTeamName = next.teamName?.trim();
    final nextPoints = next.totalPoints;
    final nextRank = next.rank;
    if (nextTeamName == null ||
        nextTeamName.isEmpty ||
        nextPoints == null ||
        nextRank == null) {
      return null;
    }

    final gap = nextPoints - userTotalPoints;
    if (gap < 0) return null;

    return GapToNext(
      nextHigherRank: nextRank,
      nextHigherTeamName: nextTeamName,
      nextHigherPoints: nextPoints,
      userPoints: userTotalPoints,
      gapPoints: gap,
    );
  }

  static LeagueLeader? leader(Iterable<HomeLeagueStanding> standings) {
    for (final row in standings) {
      if (row.rank != 1) continue;
      final teamName = row.teamName?.trim();
      final managerName = row.playerName?.trim();
      final points = row.totalPoints;
      if (teamName == null ||
          teamName.isEmpty ||
          managerName == null ||
          managerName.isEmpty ||
          points == null) {
        return null;
      }
      return LeagueLeader(
        teamName: teamName,
        managerName: managerName,
        points: points,
      );
    }
    return null;
  }

  static LeagueEnrichment enrich({
    required int leagueId,
    String? leagueName,
    int? userEntryId,
    int? userRank,
    int? userTotalPoints,
    int? previousRank,
    required Iterable<HomeLeagueStanding> standings,
    int? verifiedMemberCount,
    bool isPartial = false,
    bool isProvisional = false,
  }) {
    final rows = standings.toList(growable: false);
    HomeLeagueStanding? userRow;
    if (userEntryId != null) {
      for (final row in rows) {
        if (row.entryId == userEntryId) {
          userRow = row;
          break;
        }
      }
    }

    final resolvedRank = userRank ?? userRow?.rank;
    final resolvedPoints = userTotalPoints ?? userRow?.totalPoints;
    final resolvedPrevious = previousRank ?? userRow?.lastRank;
    final gap = gapToNext(
      userRank: resolvedRank,
      userTotalPoints: resolvedPoints,
      standings: rows,
    );
    final firstPlace = leader(rows);

    return LeagueEnrichment(
      leagueId: leagueId,
      leagueName: leagueName,
      userEntryId: userEntryId,
      userRank: resolvedRank,
      userTotalPoints: resolvedPoints,
      previousRank: resolvedPrevious,
      nextHigherRank: gap?.nextHigherRank,
      nextHigherTeamName: gap?.nextHigherTeamName,
      nextHigherPoints: gap?.nextHigherPoints,
      gapToNextPoints: gap?.gapPoints,
      leaderTeamName: firstPlace?.teamName,
      leaderManagerName: firstPlace?.managerName,
      leaderPoints: firstPlace?.points,
      verifiedMemberCount: verifiedMemberCount,
      isPartial: isPartial,
      isProvisional: isProvisional,
    );
  }

  /// Selects the eligible league with the smallest verified non-negative gap
  /// to the next higher-ranked team. Ties resolve by ascending league ID.
  ///
  /// Partial leagues are excluded. Provisional leagues remain eligible when
  /// their adjacent-row gap is otherwise internally consistent.
  static LeagueEnrichment? selectFeaturedPrivateLeague(
    Iterable<LeagueEnrichment> leagues,
  ) {
    final eligible =
        leagues.where((league) {
          if (league.isPartial) return false;
          final rank = league.userRank;
          final points = league.userTotalPoints;
          final nextRank = league.nextHigherRank;
          final nextPoints = league.nextHigherPoints;
          final gap = league.gapToNextPoints;
          final nextTeam = league.nextHigherTeamName;
          if (rank == null || rank <= 1) return false;
          if (points == null || nextPoints == null || gap == null || gap < 0) {
            return false;
          }
          if (nextRank != rank - 1) return false;
          if (nextTeam == null || nextTeam.trim().isEmpty) return false;
          return gap == nextPoints - points;
        }).toList();

    if (eligible.isEmpty) return null;

    eligible.sort((a, b) {
      final gap = a.gapToNextPoints!.compareTo(b.gapToNextPoints!);
      if (gap != 0) return gap;
      return a.leagueId.compareTo(b.leagueId);
    });
    return eligible.first;
  }
}
