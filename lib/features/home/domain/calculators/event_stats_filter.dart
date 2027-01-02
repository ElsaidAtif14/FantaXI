import 'package:fantasy/features/picks/data/models/player_event_stats.dart';

/// Keeps only player stats belonging to the active gameweek event.
///
/// Stats from a different event are treated as unavailable rather than as
/// genuine zero-minute or zero-point returns.
Map<int, PlayerEventStats> filterStatsForEvent({
  required int event,
  required Map<int, PlayerEventStats> stats,
}) {
  final filtered = <int, PlayerEventStats>{};
  for (final entry in stats.entries) {
    if (entry.value.event == event) {
      filtered[entry.key] = entry.value;
    }
  }
  return filtered;
}
