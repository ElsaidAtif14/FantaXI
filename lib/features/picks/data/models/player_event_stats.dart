class PlayerEventStats {
  const PlayerEventStats({
    required this.event,
    required this.minutes,
    required this.totalPoints,
    required this.goalsScored,
    required this.assists,
    required this.cleanSheets,
    required this.bonus,
  });

  final int event;
  final int minutes;
  final int totalPoints;
  final int goalsScored;
  final int assists;
  final int cleanSheets;
  final int bonus;

  static PlayerEventStats? fromSummary(
    Map<String, dynamic> summary,
    int event,
  ) {
    final history = summary['history'];
    if (history is! List) return null;

    for (final row in history.whereType<Map>()) {
      final json = Map<String, dynamic>.from(row);
      if (_intValue(json['round']) != event) continue;
      return PlayerEventStats(
        event: event,
        minutes: _intValue(json['minutes']),
        totalPoints: _intValue(json['total_points']),
        goalsScored: _intValue(json['goals_scored']),
        assists: _intValue(json['assists']),
        cleanSheets: _intValue(json['clean_sheets']),
        bonus: _intValue(json['bonus']),
      );
    }
    return null;
  }

  static int _intValue(dynamic value) =>
      value is num ? value.toInt() : int.tryParse(value?.toString() ?? '') ?? 0;
}
