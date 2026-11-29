import 'package:fantasy/features/picks/data/models/player_event_stats.dart';

abstract class PlayerEventHistoryRepository {
  Future<Map<int, PlayerEventStats>> getPlayersEventStats(
    List<int> playerIds,
    int event,
  );
}
