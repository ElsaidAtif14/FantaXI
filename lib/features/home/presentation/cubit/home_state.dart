import 'package:equatable/equatable.dart';
import 'package:fantasy/features/bootstrap/data/models/bootstrap_model.dart';
import 'package:fantasy/features/home/domain/models/effective_captain.dart';
import 'package:fantasy/features/home/domain/models/gameweek_progress.dart';
import 'package:fantasy/features/home/domain/models/home_league_collection.dart';
import 'package:fantasy/features/manager/data/models/fantasy_manager_model.dart';
import 'package:fantasy/features/matches/data/models/fixture_model.dart';
import 'package:fantasy/features/picks/data/models/gameweek_picks_model.dart';
import 'package:fantasy/features/picks/domain/models/player_stats_batch.dart';

enum HomeSectionStatus { idle, loading, loaded, empty, error }

enum HomeSectionKind { manager, bootstrap, picks, stats, fixtures, leagues }

class HomeSection<T> extends Equatable {
  const HomeSection({
    this.status = HomeSectionStatus.idle,
    this.data,
    this.error,
    this.refreshError,
    this.isRefreshing = false,
    this.isStale = false,
    this.lastUpdated,
  });

  const HomeSection.loading()
    : status = HomeSectionStatus.loading,
      data = null,
      error = null,
      refreshError = null,
      isRefreshing = false,
      isStale = false,
      lastUpdated = null;

  const HomeSection.loaded(T value, {this.lastUpdated})
    : status = HomeSectionStatus.loaded,
      data = value,
      error = null,
      refreshError = null,
      isRefreshing = false,
      isStale = false;

  const HomeSection.empty({T? value, this.lastUpdated})
    : status = HomeSectionStatus.empty,
      data = value,
      error = null,
      refreshError = null,
      isRefreshing = false,
      isStale = false;

  const HomeSection.error(String message, {T? value})
    : status = HomeSectionStatus.error,
      data = value,
      error = message,
      refreshError = null,
      isRefreshing = false,
      isStale = false,
      lastUpdated = null;

  final HomeSectionStatus status;
  final T? data;
  final String? error;
  final String? refreshError;
  final bool isRefreshing;
  final bool isStale;
  final DateTime? lastUpdated;

  bool get hasData => data != null;

  static const Object _unset = Object();

  HomeSection<T> copyWith({
    HomeSectionStatus? status,
    Object? data = _unset,
    Object? error = _unset,
    Object? refreshError = _unset,
    bool? isRefreshing,
    bool? isStale,
    Object? lastUpdated = _unset,
  }) {
    return HomeSection<T>(
      status: status ?? this.status,
      data: identical(data, _unset) ? this.data : data as T?,
      error: identical(error, _unset) ? this.error : error as String?,
      refreshError:
          identical(refreshError, _unset)
              ? this.refreshError
              : refreshError as String?,
      isRefreshing: isRefreshing ?? this.isRefreshing,
      isStale: isStale ?? this.isStale,
      lastUpdated:
          identical(lastUpdated, _unset)
              ? this.lastUpdated
              : lastUpdated as DateTime?,
    );
  }

  @override
  List<Object?> get props => [
    status,
    data,
    error,
    refreshError,
    isRefreshing,
    isStale,
    lastUpdated,
  ];
}

class HomeState extends Equatable {
  const HomeState({
    this.entryId,
    this.gameweek,
    this.manager = const HomeSection<FantasyManagerModel>(),
    this.bootstrap = const HomeSection<BootstrapModel>(),
    this.picks = const HomeSection<GameWeekPicksModel>(),
    this.stats = const HomeSection<PlayerStatsBatch>(),
    this.fixtures = const HomeSection<List<FixtureModel>>(),
    this.leagues = const HomeSection<HomeLeagueCollection>(),
    this.captain,
    this.progress,
    this.isRefreshing = false,
    this.refreshError,
  });

  final int? entryId;
  final int? gameweek;
  final HomeSection<FantasyManagerModel> manager;
  final HomeSection<BootstrapModel> bootstrap;
  final HomeSection<GameWeekPicksModel> picks;
  final HomeSection<PlayerStatsBatch> stats;
  final HomeSection<List<FixtureModel>> fixtures;
  final HomeSection<HomeLeagueCollection> leagues;
  final EffectiveCaptain? captain;
  final GameweekProgress? progress;
  final bool isRefreshing;
  final String? refreshError;

  bool get hasAnyData =>
      manager.hasData ||
      bootstrap.hasData ||
      picks.hasData ||
      stats.hasData ||
      fixtures.hasData ||
      leagues.hasData;

  bool get hasLiveFixtures =>
      fixtures.data?.any((fixture) => fixture.isLive) ?? false;

  bool get hasProvisionalFixtures =>
      fixtures.data?.any(
        (fixture) => fixture.finishedProvisional == true && fixture.finished != true,
      ) ??
      false;

  static const Object _unset = Object();

  HomeState copyWith({
    Object? entryId = _unset,
    Object? gameweek = _unset,
    HomeSection<FantasyManagerModel>? manager,
    HomeSection<BootstrapModel>? bootstrap,
    HomeSection<GameWeekPicksModel>? picks,
    HomeSection<PlayerStatsBatch>? stats,
    HomeSection<List<FixtureModel>>? fixtures,
    HomeSection<HomeLeagueCollection>? leagues,
    Object? captain = _unset,
    Object? progress = _unset,
    bool? isRefreshing,
    Object? refreshError = _unset,
  }) {
    return HomeState(
      entryId: identical(entryId, _unset) ? this.entryId : entryId as int?,
      gameweek: identical(gameweek, _unset) ? this.gameweek : gameweek as int?,
      manager: manager ?? this.manager,
      bootstrap: bootstrap ?? this.bootstrap,
      picks: picks ?? this.picks,
      stats: stats ?? this.stats,
      fixtures: fixtures ?? this.fixtures,
      leagues: leagues ?? this.leagues,
      captain: identical(captain, _unset) ? this.captain : captain as EffectiveCaptain?,
      progress: identical(progress, _unset) ? this.progress : progress as GameweekProgress?,
      isRefreshing: isRefreshing ?? this.isRefreshing,
      refreshError:
          identical(refreshError, _unset)
              ? this.refreshError
              : refreshError as String?,
    );
  }

  @override
  List<Object?> get props => [
    entryId,
    gameweek,
    manager,
    bootstrap,
    picks,
    stats,
    fixtures,
    leagues,
    captain,
    progress,
    isRefreshing,
    refreshError,
  ];
}
