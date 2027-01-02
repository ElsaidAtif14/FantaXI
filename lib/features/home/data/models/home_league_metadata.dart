import 'package:fantasy/features/manager/data/models/league_model.dart';

/// Home-local representation of an FPL classic league entry.
///
/// Retains official classification metadata that [LeagueModel] preserves.
/// `rank_count` is exposed as [rawMemberCount] only; it is not treated as a
/// verified member count.
class HomeLeagueMetadata {
  const HomeLeagueMetadata({
    required this.id,
    required this.name,
    required this.leagueType,
    required this.shortName,
    required this.entryRank,
    required this.entryLastRank,
    required this.entryPercentileRank,
    required this.rawMemberCount,
    this.memberCountVerified = false,
  });

  final int id;
  final String name;
  final String? leagueType;
  final String? shortName;
  final int? entryRank;
  final int? entryLastRank;
  final int? entryPercentileRank;
  final int? rawMemberCount;
  final bool memberCountVerified;

  /// The member count only when its provenance has been explicitly verified.
  int? get verifiedMemberCount => memberCountVerified ? rawMemberCount : null;

  factory HomeLeagueMetadata.fromJson(Map<String, dynamic> json) {
    final rawLeagueType = json['league_type'];
    final rawShortName = json['short_name'];
    final rawRankCount = _intOrNull(json['rank_count']);

    return HomeLeagueMetadata(
      id: _intOrNull(json['id']) ?? 0,
      name: json['name'] is String ? json['name'] as String : '',
      leagueType:
          rawLeagueType is String && rawLeagueType.trim().isNotEmpty
              ? rawLeagueType.trim()
              : null,
      shortName:
          rawShortName is String && rawShortName.trim().isNotEmpty
              ? rawShortName.trim()
              : null,
      entryRank: _nonNegativeIntOrNull(json['entry_rank']),
      entryLastRank: _nonNegativeIntOrNull(json['entry_last_rank']),
      entryPercentileRank: _nonNegativeIntOrNull(json['entry_percentile_rank']),
      rawMemberCount:
          rawRankCount != null && rawRankCount >= 0 ? rawRankCount : null,
      memberCountVerified: false,
    );
  }

  factory HomeLeagueMetadata.fromLeagueModel(LeagueModel league) {
    return HomeLeagueMetadata(
      id: league.id,
      name: league.name,
      leagueType: league.leagueType,
      shortName: league.shortName,
      entryRank:
          league.rank != null && league.rank! >= 0 ? league.rank : null,
      entryLastRank:
          league.lastRank != null && league.lastRank! >= 0
              ? league.lastRank
              : null,
      entryPercentileRank: league.rawPercentileRank,
      rawMemberCount: league.rawMemberCount,
      memberCountVerified: false,
    );
  }

  static int? _intOrNull(dynamic value) {
    if (value is num) return value.toInt();
    if (value is String) return int.tryParse(value.trim());
    return null;
  }

  static int? _nonNegativeIntOrNull(dynamic value) {
    final parsed = _intOrNull(value);
    return parsed != null && parsed >= 0 ? parsed : null;
  }
}
