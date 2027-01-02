import 'package:fantasy/features/picks/data/models/player_event_stats.dart';
import 'package:fantasy/features/picks/domain/models/player_stats_batch.dart';

abstract class PlayerEventHistoryRepository {
  Future<Map<int, PlayerEventStats>> getPlayersEventStats(
    List<int> playerIds,
    int event,
  );

  Future<PlayerStatsBatch> getPlayersEventStatsBatch(
    List<int> playerIds,
    int event, {
    bool refresh = false,
  });
}
