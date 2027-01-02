/// Home-local standings row parsed directly from an FPL classic-league
/// standings payload.
///
/// Unlike the shared `LeagueStanding`, missing fields remain `null` rather
/// than being replaced with sentinel defaults such as `'Unknown Team'`, `0`,
/// or `'Unknown'`. Legitimate zero values are preserved as known data.
class HomeLeagueStanding {
  const HomeLeagueStanding({
    required this.id,
    required this.entryId,
    required this.playerName,
    required this.teamName,
    required this.rank,
    required this.lastRank,
    required this.eventTotal,
    required this.totalPoints,
  });

  final int? id;
  final int? entryId;
  final String? playerName;
  final String? teamName;
  final int? rank;
  final int? lastRank;
  final int? eventTotal;
  final int? totalPoints;

  factory HomeLeagueStanding.fromJson(Map<String, dynamic> json) {
    return HomeLeagueStanding(
      id: _intOrNull(json['id'] ?? json['entry']),
      entryId: _intOrNull(json['entry']),
      playerName: _stringOrNull(json['player_name']),
      teamName: _stringOrNull(json['entry_name']),
      rank: _intOrNull(json['rank']),
      lastRank: _intOrNull(json['last_rank']),
      eventTotal: _intOrNull(json['event_total']),
      totalPoints: _intOrNull(json['total']),
    );
  }

  static int? _intOrNull(dynamic value) {
    if (value is num) return value.toInt();
    if (value is String) return int.tryParse(value.trim());
    return null;
  }

  static String? _stringOrNull(dynamic value) {
    return value is String ? value : null;
  }
}
