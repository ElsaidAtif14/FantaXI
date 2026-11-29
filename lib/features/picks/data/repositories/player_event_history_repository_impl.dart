import 'package:fantasy/core/constants/app_constants.dart';
import 'package:fantasy/core/network/data_cache_policy.dart';
import 'package:fantasy/core/network/dio_client.dart';
import 'package:fantasy/core/network/successful_request_cache.dart';
import 'package:fantasy/features/picks/data/models/player_event_stats.dart';
import 'package:fantasy/features/picks/domain/repositories/player_event_history_repository.dart';

class PlayerEventHistoryRepositoryImpl implements PlayerEventHistoryRepository {
  PlayerEventHistoryRepositoryImpl(this._dioClient)
    : _cache = SuccessfulRequestCache<(int, int), PlayerEventStats?>(
        ttl: DataCachePolicy.playerEventStatsTtl,
      );

  final DioClient _dioClient;
  final SuccessfulRequestCache<(int, int), PlayerEventStats?> _cache;

  @override
  Future<Map<int, PlayerEventStats>> getPlayersEventStats(
    List<int> playerIds,
    int event,
  ) async {
    final results = await Future.wait(
      playerIds.toSet().map((playerId) async {
        try {
          final stats = await _cache.get((playerId, event), () async {
            final summary = await _dioClient.get(
              AppConstants.playerSummary(playerId),
            );
            return PlayerEventStats.fromSummary(summary, event);
          });
          return MapEntry(playerId, stats);
        } catch (_) {
          return MapEntry<int, PlayerEventStats?>(playerId, null);
        }
      }),
    );

    return {
      for (final result in results)
        if (result.value != null) result.key: result.value!,
    };
  }
}
