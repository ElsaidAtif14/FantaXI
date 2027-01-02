import 'dart:async';
import 'dart:collection';

import 'package:fantasy/core/constants/app_constants.dart';
import 'package:fantasy/core/network/data_cache_policy.dart';
import 'package:fantasy/core/network/dio_client.dart';
import 'package:fantasy/core/network/successful_request_cache.dart';
import 'package:fantasy/features/picks/data/models/player_event_stats.dart';
import 'package:fantasy/features/picks/domain/models/player_stats_batch.dart';
import 'package:fantasy/features/picks/domain/repositories/player_event_history_repository.dart';

class PlayerEventHistoryRepositoryImpl
    implements PlayerEventHistoryRepository {
  PlayerEventHistoryRepositoryImpl(
    this._dioClient, {
    Duration ttl = DataCachePolicy.playerEventStatsTtl,
    this.maxConcurrentRequests = 3,
  }) : assert(maxConcurrentRequests > 0),
       _cache = SuccessfulRequestCache<(int, int), PlayerEventStats?>(
         ttl: ttl,
       );

  final DioClient _dioClient;
  final int maxConcurrentRequests;
  final SuccessfulRequestCache<(int, int), PlayerEventStats?> _cache;

  int _activeRequests = 0;
  final Queue<Completer<void>> _waiters = Queue<Completer<void>>();

  @override
  Future<Map<int, PlayerEventStats>> getPlayersEventStats(
    List<int> playerIds,
    int event,
  ) async {
    final batch = await getPlayersEventStatsBatch(playerIds, event);
    return batch.stats;
  }

  @override
  Future<PlayerStatsBatch> getPlayersEventStatsBatch(
    List<int> playerIds,
    int event, {
    bool refresh = false,
  }) async {
    final uniqueIds = <int>[];
    final seen = <int>{};
    for (final id in playerIds) {
      if (seen.add(id)) uniqueIds.add(id);
    }

    if (event <= 0) {
      return PlayerStatsBatch(
        event: event,
        requestedIds: uniqueIds,
        stats: const {},
        failedIds: uniqueIds.toSet(),
        missingIds: const {},
      );
    }

    final results = await Future.wait(
      uniqueIds.map((playerId) async {
        try {
          final stats = await _cache.get((playerId, event), () async {
            return _withRequestSlot(() async {
              final summary = await _dioClient.get(
                AppConstants.playerSummary(playerId),
              );
              return PlayerEventStats.fromSummary(summary, event);
            });
          }, refresh: refresh);
          return _PlayerRequestResult(
            playerId: playerId,
            stats: stats,
            failed: false,
          );
        } catch (_) {
          return _PlayerRequestResult(
            playerId: playerId,
            stats: null,
            failed: true,
          );
        }
      }),
    );

    final stats = <int, PlayerEventStats>{};
    final failedIds = <int>{};
    final missingIds = <int>{};
    for (final result in results) {
      if (result.failed) {
        failedIds.add(result.playerId);
      } else if (result.stats == null) {
        missingIds.add(result.playerId);
      } else {
        stats[result.playerId] = result.stats!;
      }
    }

    return PlayerStatsBatch(
      event: event,
      requestedIds: uniqueIds,
      stats: stats,
      failedIds: failedIds,
      missingIds: missingIds,
    );
  }

  Future<T> _withRequestSlot<T>(Future<T> Function() action) async {
    if (_activeRequests >= maxConcurrentRequests) {
      final waiter = Completer<void>();
      _waiters.add(waiter);
      await waiter.future;
    } else {
      _activeRequests++;
    }

    try {
      return await action();
    } finally {
      if (_waiters.isNotEmpty) {
        final next = _waiters.removeFirst();
        if (!next.isCompleted) next.complete();
      } else {
        _activeRequests--;
      }
    }
  }
}

class _PlayerRequestResult {
  const _PlayerRequestResult({
    required this.playerId,
    required this.stats,
    required this.failed,
  });

  final int playerId;
  final PlayerEventStats? stats;
  final bool failed;
}
