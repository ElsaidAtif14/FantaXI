import 'package:fantasy/features/picks/data/models/player_event_stats.dart';

/// Result of loading player event stats for one gameweek.
///
/// [failedIds] are requests that failed and may be retried. [missingIds] are
/// successful requests that contained no row for the requested event; those
/// players remain unknown rather than zero.
class PlayerStatsBatch {
  PlayerStatsBatch({
    required this.event,
    required List<int> requestedIds,
    required Map<int, PlayerEventStats> stats,
    required Set<int> failedIds,
    required Set<int> missingIds,
  }) : requestedIds = List.unmodifiable(requestedIds),
       stats = Map.unmodifiable(stats),
       failedIds = Set.unmodifiable(failedIds),
       missingIds = Set.unmodifiable(missingIds);

  final int event;
  final List<int> requestedIds;
  final Map<int, PlayerEventStats> stats;
  final Set<int> failedIds;
  final Set<int> missingIds;

  bool get hasFailures => failedIds.isNotEmpty;
  bool get isComplete => failedIds.isEmpty;
}
