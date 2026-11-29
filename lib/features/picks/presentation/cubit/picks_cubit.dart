import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:fantasy/features/picks/data/models/gameweek_picks_model.dart';
import 'package:fantasy/features/picks/data/models/player_event_stats.dart';
import 'package:fantasy/features/picks/domain/repositories/picks_repository.dart';
import 'package:fantasy/features/picks/domain/repositories/player_event_history_repository.dart';

part 'picks_state.dart';

class PicksCubit extends Cubit<PicksState> {
  final PicksRepository _repository;
  final PlayerEventHistoryRepository _playerEventHistoryRepository;
  PicksCubit(this._repository, this._playerEventHistoryRepository)
    : super(PicksInitial());
  int _generation = 0;

  Future<void> loadPicks(
    int entryId,
    int gw, {
    bool refresh = false,
    bool includePlayerStats = false,
  }) async {
    if (entryId <= 0 || gw <= 0) {
      emit(PicksError('Invalid manager ID or gameweek.'));
      return;
    }
    final generation = ++_generation;
    emit(PicksLoading());

    final picks = await _repository.getPicks(entryId, gw, refresh: refresh);
    if (isClosed || generation != _generation) return;
    final gameweekPicks = picks.fold<GameWeekPicksModel?>((failure) {
      emit(PicksError(failure.errMessage));
      return null;
    }, (data) => data);
    if (gameweekPicks == null) return;

    final playerStats =
        includePlayerStats
            ? await _playerEventHistoryRepository.getPlayersEventStats(
              gameweekPicks.picks.map((pick) => pick.element).toList(),
              gw,
            )
            : const <int, PlayerEventStats>{};
    if (isClosed || generation != _generation) return;
    emit(PicksLoaded(gameweekPicks, playerStats: playerStats));
  }
}
