class LeagueModel {
  final int id;
  final String name;
  final int? rank;
  final int? lastRank;
  final int percentile;
  final String? leagueType;
  final String? shortName;
  final int? rawMemberCount;
  final int? rawPercentileRank;

  LeagueModel({
    required this.id,
    required this.name,
    this.rank,
    this.lastRank,
    required this.percentile,
    this.leagueType,
    this.shortName,
    this.rawMemberCount,
    this.rawPercentileRank,
  });

  factory LeagueModel.fromJson(Map<String, dynamic> json) {
    final rawPercentile = _intOrNull(json['entry_percentile_rank']);
    final rawRankCount = _intOrNull(json['rank_count']);
    final rawLeagueType = json['league_type'];
    final rawShortName = json['short_name'];

    return LeagueModel(
      id: json['id'],
      name: json['name'],
      rank: json['entry_rank'],
      lastRank: json['entry_last_rank'],
      percentile: json['entry_percentile_rank'] ?? 0,
      leagueType:
          rawLeagueType is String && rawLeagueType.trim().isNotEmpty
              ? rawLeagueType.trim()
              : null,
      shortName:
          rawShortName is String && rawShortName.trim().isNotEmpty
              ? rawShortName.trim()
              : null,
      rawMemberCount:
          rawRankCount != null && rawRankCount >= 0 ? rawRankCount : null,
      rawPercentileRank:
          rawPercentile != null && rawPercentile >= 0 ? rawPercentile : null,
    );
  }

  factory LeagueModel.dummy() {
    return LeagueModel(
      id: 0,
      name: 'Loading League...',
      rank: 1000,
      lastRank: 1000,
      percentile: 50,
    );
  }

  int get rankMovement => (lastRank ?? 0) - (rank ?? 0);

  static int? _intOrNull(dynamic value) {
    if (value is num) return value.toInt();
    if (value is String) return int.tryParse(value.trim());
    return null;
  }
}
