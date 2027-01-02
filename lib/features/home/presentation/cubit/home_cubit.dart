import 'dart:async';

import 'package:fantasy/features/bootstrap/domain/repositories/bootstrap_repository.dart';
import 'package:fantasy/features/home/data/models/home_league_metadata.dart';
import 'package:fantasy/features/home/data/models/home_league_page.dart';
import 'package:fantasy/features/home/domain/calculators/effective_captain_calculator.dart';
import 'package:fantasy/features/home/domain/calculators/gameweek_progress_calculator.dart';
import 'package:fantasy/features/home/domain/calculators/private_league_coverage_calculator.dart';
import 'package:fantasy/features/home/domain/models/home_league_collection.dart';
import 'package:fantasy/features/home/domain/repositories/home_repository.dart';
import 'package:fantasy/features/home/presentation/cubit/home_state.dart';
import 'package:fantasy/features/manager/data/models/fantasy_manager_model.dart';
import 'package:fantasy/features/manager/domain/repositories/manager_repository.dart';
import 'package:fantasy/features/matches/data/models/fixture_model.dart';
import 'package:fantasy/features/picks/data/models/gameweek_picks_model.dart';
import 'package:fantasy/features/picks/data/models/player_event_stats.dart';
import 'package:fantasy/features/picks/domain/models/player_stats_batch.dart';
import 'package:fantasy/features/picks/domain/repositories/picks_repository.dart';
import 'package:fantasy/features/picks/domain/repositories/player_event_history_repository.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

class HomeCubit extends Cubit<HomeState> {
  HomeCubit({
    required ManagerRepository managerRepository,
    required BootstrapRepository bootstrapRepository,
    required PicksRepository picksRepository,
    required PlayerEventHistoryRepository playerEventHistoryRepository,
    required HomeRepository homeRepository,
    this.liveRefreshInterval = const Duration(seconds: 60),
    this.picksSafetyRefreshInterval = const Duration(minutes: 5),
    DateTime Function()? clock,
  }) : _managerRepository = managerRepository,
       _bootstrapRepository = bootstrapRepository,
       _picksRepository = picksRepository,
       _playerEventHistoryRepository = playerEventHistoryRepository,
       _homeRepository = homeRepository,
       _clock = clock ?? DateTime.now,
       super(const HomeState());

  final ManagerRepository _managerRepository;
  final BootstrapRepository _bootstrapRepository;
  final PicksRepository _picksRepository;
  final PlayerEventHistoryRepository _playerEventHistoryRepository;
  final HomeRepository _homeRepository;
  final Duration liveRefreshInterval;
  final Duration picksSafetyRefreshInterval;
  final DateTime Function() _clock;

  int _generation = 0;
  int? _entryId;
  bool _appActive = true;
  bool _routeActive = true;
  Timer? _liveTimer;
  bool _pollInFlight = false;
  bool _quietPicksInFlight = false;
  Future<void>? _loadFuture;
  Future<void>? _refreshFuture;
  Future<void>? _resumeFuture;
  DateTime? _lastPicksRefreshAt;
  final Map<(int, int), HomeLeaguePage> _leaguePages = {};
  final Set<(int, int)> _failedLeaguePages = {};
  String? _leagueMetadataSignature;

  @override
  Future<void> close() {
    _liveTimer?.cancel();
    _liveTimer = null;
    return super.close();
  }

  bool _stale(int generation) => isClosed || generation != _generation;

  Future<void> load(int entryId) {
    late final Future<void> future;
    future = _performLoad(entryId).whenComplete(() {
      if (identical(_loadFuture, future)) _loadFuture = null;
    });
    _loadFuture = future;
    return future;
  }

  Future<void> _performLoad(int entryId) async {
    final generation = ++_generation;
    _liveTimer?.cancel();
    _liveTimer = null;
    _entryId = entryId > 0 ? entryId : null;
    _refreshFuture = null;
    _lastPicksRefreshAt = null;
    _leaguePages.clear();
    _failedLeaguePages.clear();
    _leagueMetadataSignature = null;

    if (entryId <= 0) {
      _emitState(
        HomeState(
          entryId: entryId,
          manager: const HomeSection<FantasyManagerModel>.error(
            'Invalid manager ID.',
          ),
        ),
      );
      return;
    }

    _emitState(
      HomeState(
        entryId: entryId,
        manager: const HomeSection<FantasyManagerModel>.loading(),
        bootstrap: const HomeSection<BootstrapModel>.loading(),
      ),
    );

    final managerFuture = _loadManagerSection(
      generation,
      entryId,
      refresh: false,
    );
    final bootstrapFuture = _loadBootstrapSection(generation, refresh: false);
    await Future.wait([managerFuture, bootstrapFuture]);
    if (_stale(generation)) return;

    final gameweek = _resolveGameweek(state);
    _emitState(state.copyWith(gameweek: gameweek));
    if (_stale(generation)) return;

    if (gameweek == null) {
      _markGameweekUnavailable();
      await _loadLeaguePages(generation, entryId, refresh: false);
      if (_stale(generation)) return;
      await _rebuildLeagues(generation, entryId);
      return;
    }

    await _loadGameweekData(
      generation,
      entryId,
      gameweek,
      refresh: false,
      includeLeaguePages: true,
    );
    if (_stale(generation)) return;
    await _rebuildLeagues(generation, entryId);
  }

  Future<void> refreshAll() {
    final pending = _refreshFuture;
    if (pending != null) return pending;
    final loading = _loadFuture;
    if (loading != null) {
      return loading.then((_) => refreshAll());
    }

    late final Future<void> future;
    future = _performRefreshAll().whenComplete(() {
      if (identical(_refreshFuture, future)) _refreshFuture = null;
    });
    _refreshFuture = future;
    return future;
  }

  Future<void> _performRefreshAll() async {
    final generation = _generation;
    final entryId = _entryId ?? state.entryId;
    if (entryId == null || entryId <= 0) return;

    _beginRefreshAll();
    if (_stale(generation)) return;

    final managerFuture = _loadManagerSection(
      generation,
      entryId,
      refresh: true,
    );
    final bootstrapFuture = _loadBootstrapSection(generation, refresh: true);
    await Future.wait([managerFuture, bootstrapFuture]);
    if (_stale(generation)) return;

    final gameweek = _resolveGameweek(state);
    if (gameweek != state.gameweek) {
      _clearGameweekSections(gameweek);
      if (_stale(generation)) return;
    }

    if (gameweek == null) {
      _markGameweekUnavailable();
      await _loadLeaguePages(generation, entryId, refresh: true);
      if (_stale(generation)) return;
      await _rebuildLeagues(generation, entryId);
      _finishRefreshing(generation);
      return;
    }

    final picksFuture = _loadPicksSection(
      generation,
      entryId,
      gameweek,
      refresh: true,
    );
    final fixturesFuture = _loadFixturesSection(
      generation,
      gameweek,
      refresh: true,
    );
    final pagesFuture = _loadLeaguePages(generation, entryId, refresh: true);

    await picksFuture;
    if (_stale(generation)) return;

    Future<PlayerStatsBatch?>? statsFuture;
    final currentPicks = _currentValidPicks(gameweek);
    if (currentPicks != null) {
      statsFuture = _loadStatsSection(
        generation,
        gameweek,
        refresh: true,
        playerIds: currentPicks.picks.map((pick) => pick.element).toList(),
      );
    }

    await Future.wait<void>([
      fixturesFuture.then((_) {}),
      pagesFuture,
      if (statsFuture != null) statsFuture.then((_) {}),
    ]);
    if (_stale(generation)) return;

    await _rebuildLeagues(generation, entryId);
    _finishRefreshing(generation);
  }

  Future<void> retry(HomeSectionKind section) async {
    switch (section) {
      case HomeSectionKind.manager:
        await _retryManager();
      case HomeSectionKind.bootstrap:
        await _retryBootstrap();
      case HomeSectionKind.picks:
        await _retryPicks();
      case HomeSectionKind.stats:
        await _retryStats();
      case HomeSectionKind.fixtures:
        await _retryFixtures();
      case HomeSectionKind.leagues:
        await _retryLeagues();
    }
  }

  Future<void> _retryManager() async {
    final entryId = _entryId;
    if (entryId == null || entryId <= 0) return;
    final generation = _generation;
    final manager = await _loadManagerSection(
      generation,
      entryId,
      refresh: true,
    );
    if (_stale(generation)) return;

    final gameweek = _resolveGameweek(state);
    if (gameweek != state.gameweek) {
      _clearGameweekSections(gameweek);
      if (_stale(generation)) return;
      if (gameweek == null) {
        _markGameweekUnavailable();
        await _loadLeaguePages(generation, entryId, refresh: true);
        if (_stale(generation)) return;
        await _rebuildLeagues(generation, entryId);
        return;
      }
      await _loadGameweekData(
        generation,
        entryId,
        gameweek,
        refresh: false,
        includeLeaguePages: true,
      );
      if (_stale(generation)) return;
      await _rebuildLeagues(generation, entryId);
      return;
    }

    if (manager != null) {
      await _loadLeaguePages(generation, entryId, refresh: true);
      if (_stale(generation)) return;
      await _rebuildLeagues(generation, entryId);
    }
  }

  Future<void> _retryBootstrap() async {
    final entryId = _entryId;
    if (entryId == null || entryId <= 0) return;
    final generation = _generation;
    await _loadBootstrapSection(generation, refresh: true);
    if (_stale(generation)) return;

    final gameweek = _resolveGameweek(state);
    if (gameweek != state.gameweek) {
      _clearGameweekSections(gameweek);
      if (_stale(generation)) return;
      if (gameweek == null) {
        _markGameweekUnavailable();
        await _rebuildLeagues(generation, entryId);
        return;
      }
      await _loadGameweekData(
        generation,
        entryId,
        gameweek,
        refresh: false,
        includeLeaguePages: false,
      );
      if (_stale(generation)) return;
      await _rebuildLeagues(generation, entryId);
    }
  }

  Future<void> _retryPicks() async {
    final entryId = _entryId;
    final gameweek = state.gameweek;
    if (entryId == null || entryId <= 0 || gameweek == null) return;
    final generation = _generation;
    final picks = await _loadPicksSection(
      generation,
      entryId,
      gameweek,
      refresh: true,
    );
    if (_stale(generation)) return;
    if (picks != null) {
      await _loadStatsSection(generation, gameweek, refresh: false);
      if (_stale(generation)) return;
    }
    await _rebuildLeagues(generation, entryId);
  }

  Future<void> _retryStats() async {
    final gameweek = state.gameweek;
    if (gameweek == null) return;
    final picks = _currentValidPicks(gameweek);
    if (picks == null) return;
    final generation = _generation;
    final currentIds = picks.picks.map((pick) => pick.element).toSet().toList();
    final currentStats = state.stats.data;
    List<int> ids;
    if (currentStats == null || currentStats.event != gameweek) {
      ids = currentIds;
    } else {
      final failed = currentStats.failedIds;
      final missing = currentStats.missingIds;
      final loaded = currentStats.stats.keys.toSet();
      ids =
          currentIds
              .where(
                (id) =>
                    failed.contains(id) ||
                    (!loaded.contains(id) && !missing.contains(id)),
              )
              .toList();
    }
    if (ids.isEmpty) return;
    await _loadStatsSection(
      generation,
      gameweek,
      refresh: true,
      playerIds: ids,
    );
  }

  Future<void> _retryFixtures() async {
    final gameweek = state.gameweek;
    if (gameweek == null) return;
    await _loadFixturesSection(_generation, gameweek, refresh: true);
  }

  Future<void> _retryLeagues() async {
    final entryId = _entryId;
    if (entryId == null || entryId <= 0) return;
    final generation = _generation;
    await _loadLeaguePages(generation, entryId, refresh: true);
    if (_stale(generation)) return;
    await _rebuildLeagues(generation, entryId);
  }

  void setAppActive(bool active) {
    if (_appActive == active) return;
    _appActive = active;
    if (!active) {
      _cancelLiveTimer();
      return;
    }
    if (_routeActive) {
      _scheduleResume();
    }
    _syncLivePolling();
  }

  void setRouteActive(bool active) {
    if (_routeActive == active) return;
    _routeActive = active;
    if (!active) {
      _cancelLiveTimer();
      return;
    }
    if (_appActive) {
      _scheduleResume();
    }
    _syncLivePolling();
  }

  void _scheduleResume() {
    if (isClosed || !_appActive || !_routeActive) return;
    if (_resumeFuture != null ||
        _refreshFuture != null ||
        _loadFuture != null) {
      return;
    }
    late final Future<void> future;
    future = _handleResume().whenComplete(() {
      if (identical(_resumeFuture, future)) _resumeFuture = null;
    });
    _resumeFuture = future;
  }

  Future<void> _handleResume() async {
    final entryId = _entryId;
    if (entryId == null || entryId <= 0 || _refreshFuture != null) return;
    final generation = _generation;
    final oldFixtures = state.fixtures.data ?? const <FixtureModel>[];

    final managerFuture = _loadManagerSection(
      generation,
      entryId,
      refresh: false,
      quiet: true,
    );
    final bootstrapFuture = _loadBootstrapSection(
      generation,
      refresh: false,
      quiet: true,
    );
    await Future.wait([managerFuture, bootstrapFuture]);
    if (_stale(generation)) return;

    final gameweek = _resolveGameweek(state);
    if (gameweek != state.gameweek) {
      _clearGameweekSections(gameweek);
      if (_stale(generation)) return;
      final metadataChanged = _leagueMetadataChanged();
      if (gameweek == null) {
        _markGameweekUnavailable();
        if (metadataChanged) {
          await _loadLeaguePages(
            generation,
            entryId,
            refresh: false,
            quiet: true,
          );
          if (_stale(generation)) return;
        }
        await _rebuildLeagues(generation, entryId);
        return;
      }
      await _loadGameweekData(
        generation,
        entryId,
        gameweek,
        refresh: false,
        includeLeaguePages: false,
        quiet: true,
      );
      if (_stale(generation)) return;
      if (metadataChanged) {
        await _loadLeaguePages(
          generation,
          entryId,
          refresh: false,
          quiet: true,
        );
        if (_stale(generation)) return;
      }
      await _rebuildLeagues(generation, entryId);
      return;
    }

    if (gameweek != null) {
      final wasLive = oldFixtures.any((fixture) => fixture.isLive);
      await _loadFixturesSection(
        generation,
        gameweek,
        refresh: wasLive,
        quiet: true,
      );
      if (_stale(generation)) return;
      final transition = _hasFixtureFinishedTransition(
        oldFixtures,
        state.fixtures.data ?? const <FixtureModel>[],
      );
      await _loadPicksSection(
        generation,
        entryId,
        gameweek,
        refresh: transition,
        quiet: true,
      );
      if (_stale(generation)) return;
    }

    final metadataChanged = _leagueMetadataChanged();
    if (metadataChanged) {
      await _loadLeaguePages(generation, entryId, refresh: false, quiet: true);
      if (_stale(generation)) return;
    }
    await _rebuildLeagues(generation, entryId);
  }

  Future<void> _loadGameweekData(
    int generation,
    int entryId,
    int gameweek, {
    required bool refresh,
    required bool includeLeaguePages,
    bool quiet = false,
  }) async {
    final picksFuture = _loadPicksSection(
      generation,
      entryId,
      gameweek,
      refresh: refresh,
      quiet: quiet,
    );
    final fixturesFuture = _loadFixturesSection(
      generation,
      gameweek,
      refresh: refresh,
      quiet: quiet,
    );
    final pagesFuture =
        includeLeaguePages
            ? _loadLeaguePages(
              generation,
              entryId,
              refresh: refresh,
              quiet: quiet,
            )
            : Future<void>.value();

    final picks = await picksFuture;
    if (_stale(generation)) return;

    Future<PlayerStatsBatch?>? statsFuture;
    if (picks != null) {
      statsFuture = _loadStatsSection(
        generation,
        gameweek,
        refresh: refresh,
        quiet: quiet,
      );
    }

    await Future.wait<void>([
      fixturesFuture.then((_) {}),
      pagesFuture,
      if (statsFuture != null) statsFuture.then((_) {}),
    ]);
  }

  Future<FantasyManagerModel?> _loadManagerSection(
    int generation,
    int entryId, {
    required bool refresh,
    bool quiet = false,
  }) async {
    if (!quiet) {
      final current = state.manager;
      if (current.data == null && !current.isRefreshing) {
        _emitState(
          state.copyWith(
            manager: const HomeSection<FantasyManagerModel>.loading(),
          ),
        );
      } else if (current.data != null && !current.isRefreshing) {
        _emitState(
          state.copyWith(
            manager: current.copyWith(isRefreshing: true, refreshError: null),
          ),
        );
      }
    }

    final result = await _managerRepository.getManager(
      entryId,
      refresh: refresh,
    );
    if (_stale(generation)) return null;
    return result.fold(
      (failure) {
        _applyManagerFailure(failure.errMessage, quiet: quiet);
        return null;
      },
      (manager) {
        _applyManagerSuccess(manager);
        return manager;
      },
    );
  }

  void _applyManagerSuccess(FantasyManagerModel manager) {
    _emitState(
      state.copyWith(
        manager: HomeSection<FantasyManagerModel>.loaded(
          manager,
          lastUpdated: _clock(),
        ),
      ),
    );
  }

  void _applyManagerFailure(String message, {bool quiet = false}) {
    final current = state.manager;
    final next =
        current.data != null
            ? current.copyWith(
              status:
                  current.status == HomeSectionStatus.empty
                      ? HomeSectionStatus.empty
                      : HomeSectionStatus.loaded,
              isRefreshing: false,
              isStale: true,
              refreshError: quiet ? null : message,
            )
            : HomeSection<FantasyManagerModel>.error(message);
    _emitState(state.copyWith(manager: next));
  }

  Future<BootstrapModel?> _loadBootstrapSection(
    int generation, {
    required bool refresh,
    bool quiet = false,
  }) async {
    if (!quiet) {
      final current = state.bootstrap;
      if (current.data == null && !current.isRefreshing) {
        _emitState(
          state.copyWith(
            bootstrap: const HomeSection<BootstrapModel>.loading(),
          ),
        );
      } else if (current.data != null && !current.isRefreshing) {
        _emitState(
          state.copyWith(
            bootstrap: current.copyWith(isRefreshing: true, refreshError: null),
          ),
        );
      }
    }

    final result = await _bootstrapRepository.getBootstrap(refresh: refresh);
    if (_stale(generation)) return null;
    return result.fold(
      (failure) {
        _applyBootstrapFailure(failure.errMessage, quiet: quiet);
        return null;
      },
      (bootstrap) {
        _applyBootstrapSuccess(bootstrap);
        return bootstrap;
      },
    );
  }

  void _applyBootstrapSuccess(BootstrapModel bootstrap) {
    _emitState(
      state.copyWith(
        bootstrap: HomeSection<BootstrapModel>.loaded(
          bootstrap,
          lastUpdated: _clock(),
        ),
      ),
    );
  }

  void _applyBootstrapFailure(String message, {bool quiet = false}) {
    final current = state.bootstrap;
    final next =
        current.data != null
            ? current.copyWith(
              status:
                  current.status == HomeSectionStatus.empty
                      ? HomeSectionStatus.empty
                      : HomeSectionStatus.loaded,
              isRefreshing: false,
              isStale: true,
              refreshError: quiet ? null : message,
            )
            : HomeSection<BootstrapModel>.error(message);
    _emitState(state.copyWith(bootstrap: next));
  }

  Future<GameWeekPicksModel?> _loadPicksSection(
    int generation,
    int entryId,
    int gameweek, {
    required bool refresh,
    bool quiet = false,
  }) async {
    final current = state.picks;
    if (!quiet) {
      if (current.data == null && current.status != HomeSectionStatus.loading) {
        _emitState(
          state.copyWith(
            picks: const HomeSection<GameWeekPicksModel>.loading(),
          ),
        );
      } else if (current.data != null && !current.isRefreshing) {
        _emitState(
          state.copyWith(
            picks: current.copyWith(isRefreshing: true, refreshError: null),
          ),
        );
      }
    } else if (current.data != null && !current.isRefreshing) {
      _emitState(
        state.copyWith(
          picks: current.copyWith(isRefreshing: true, refreshError: null),
        ),
      );
    }

    final result = await _picksRepository.getPicks(
      entryId,
      gameweek,
      refresh: refresh,
    );
    if (_stale(generation)) return null;
    return result.fold(
      (failure) {
        _applyPicksFailure(failure.errMessage, gameweek);
        return null;
      },
      (picks) {
        if (picks.stats.event != gameweek) {
          _applyPicksFailure(
            'Picks data does not match gameweek $gameweek.',
            gameweek,
          );
          return null;
        }
        _applyPicksSuccess(picks, gameweek);
        return picks;
      },
    );
  }

  void _applyPicksSuccess(GameWeekPicksModel picks, int gameweek) {
    final now = _clock();
    final section =
        picks.picks.isEmpty
            ? HomeSection<GameWeekPicksModel>.empty(
              value: picks,
              lastUpdated: now,
            )
            : HomeSection<GameWeekPicksModel>.loaded(picks, lastUpdated: now);
    _lastPicksRefreshAt = now;
    _emitState(state.copyWith(picks: section));
  }

  void _applyPicksFailure(String message, int gameweek) {
    final current = state.picks;
    final existing = current.data;
    final retain = existing != null && existing.stats.event == gameweek;
    final next =
        retain
            ? current.copyWith(
              status:
                  existing.picks.isEmpty
                      ? HomeSectionStatus.empty
                      : HomeSectionStatus.loaded,
              isRefreshing: false,
              isStale: true,
              refreshError: message,
            )
            : HomeSection<GameWeekPicksModel>.error(message);
    _emitState(state.copyWith(picks: next));
  }

  Future<List<FixtureModel>?> _loadFixturesSection(
    int generation,
    int gameweek, {
    required bool refresh,
    bool quiet = false,
  }) async {
    if (!quiet) {
      final current = state.fixtures;
      if (current.data == null && current.status != HomeSectionStatus.loading) {
        _emitState(
          state.copyWith(
            fixtures: const HomeSection<List<FixtureModel>>.loading(),
          ),
        );
      } else if (current.data != null && !current.isRefreshing) {
        _emitState(
          state.copyWith(
            fixtures: current.copyWith(isRefreshing: true, refreshError: null),
          ),
        );
      }
    }

    final result = await _homeRepository.getFixtures(
      gameweek,
      refresh: refresh,
    );
    if (_stale(generation)) return null;
    return result.fold(
      (failure) {
        _applyFixturesFailure(failure.errMessage, quiet: quiet);
        return null;
      },
      (fixtures) {
        _applyFixturesSuccess(fixtures);
        return fixtures;
      },
    );
  }

  void _applyFixturesSuccess(List<FixtureModel> fixtures) {
    final now = _clock();
    final section =
        fixtures.isEmpty
            ? HomeSection<List<FixtureModel>>.empty(
              value: fixtures,
              lastUpdated: now,
            )
            : HomeSection<List<FixtureModel>>.loaded(
              fixtures,
              lastUpdated: now,
            );
    _emitState(state.copyWith(fixtures: section));
  }

  void _applyFixturesFailure(String message, {bool quiet = false}) {
    final current = state.fixtures;
    final next =
        current.data != null
            ? current.copyWith(
              status:
                  current.status == HomeSectionStatus.empty
                      ? HomeSectionStatus.empty
                      : HomeSectionStatus.loaded,
              isRefreshing: false,
              isStale: true,
              refreshError: quiet ? null : message,
            )
            : HomeSection<List<FixtureModel>>.error(message);
    _emitState(state.copyWith(fixtures: next));
  }

  Future<PlayerStatsBatch?> _loadStatsSection(
    int generation,
    int gameweek, {
    required bool refresh,
    List<int>? playerIds,
    bool quiet = false,
  }) async {
    final picks = _currentValidPicks(gameweek);
    if (picks == null) return null;
    final ids =
        (playerIds ?? picks.picks.map((pick) => pick.element).toList())
            .toSet()
            .toList();

    if (!quiet) {
      final current = state.stats;
      if (current.data == null && current.status != HomeSectionStatus.loading) {
        _emitState(
          state.copyWith(stats: const HomeSection<PlayerStatsBatch>.loading()),
        );
      } else if (current.data != null && !current.isRefreshing) {
        _emitState(
          state.copyWith(
            stats: current.copyWith(isRefreshing: true, refreshError: null),
          ),
        );
      }
    }

    if (ids.isEmpty) {
      final batch = PlayerStatsBatch(
        event: gameweek,
        requestedIds: const [],
        stats: const {},
        failedIds: const {},
        missingIds: const {},
      );
      if (_stale(generation)) return null;
      _applyStatsBatch(batch, gameweek);
      return batch;
    }

    final batch = await _playerEventHistoryRepository.getPlayersEventStatsBatch(
      ids,
      gameweek,
      refresh: refresh,
    );
    if (_stale(generation)) return null;
    _applyStatsBatch(batch, gameweek);
    return batch;
  }

  void _applyStatsBatch(PlayerStatsBatch batch, int gameweek) {
    final now = _clock();
    final previous = state.stats.data;
    final previousValid = previous != null && previous.event == gameweek;
    final previousStats =
        previousValid ? previous.stats : const <int, PlayerEventStats>{};
    final previousFailed = previousValid ? previous.failedIds : const <int>{};
    final previousMissing = previousValid ? previous.missingIds : const <int>{};

    final merged = <int, PlayerEventStats>{};
    for (final entry in previousStats.entries) {
      if (entry.value.event == gameweek) merged[entry.key] = entry.value;
    }
    final requestedSet = batch.requestedIds.toSet();
    final validIncoming = <int, PlayerEventStats>{
      for (final entry in batch.stats.entries)
        if (entry.value.event == gameweek) entry.key: entry.value,
    };
    for (final id in batch.requestedIds) {
      final incoming = validIncoming[id];
      if (incoming != null) {
        merged[id] = incoming;
      } else if (batch.failedIds.contains(id)) {
        if (!previousStats.containsKey(id)) merged.remove(id);
      } else {
        merged.remove(id);
      }
    }
    for (final entry in validIncoming.entries) {
      merged[entry.key] = entry.value;
    }

    final failedIds = <int>{
      ...previousFailed.where((id) => !requestedSet.contains(id)),
      ...batch.failedIds,
    };
    final missingIds = <int>{
      ...previousMissing.where((id) => !requestedSet.contains(id)),
      ...batch.missingIds,
      for (final id in batch.requestedIds)
        if (!validIncoming.containsKey(id) && !batch.failedIds.contains(id)) id,
    };
    final requestedIds =
        <int>{
          if (previousValid) ...previous.requestedIds,
          ...batch.requestedIds,
        }.toList();
    final mergedBatch = PlayerStatsBatch(
      event: gameweek,
      requestedIds: requestedIds,
      stats: merged,
      failedIds: failedIds,
      missingIds: missingIds,
    );

    final HomeSection<PlayerStatsBatch> section;
    if (failedIds.isEmpty) {
      section = HomeSection<PlayerStatsBatch>.loaded(
        mergedBatch,
        lastUpdated: now,
      );
    } else if (merged.isNotEmpty) {
      section = HomeSection<PlayerStatsBatch>.loaded(
        mergedBatch,
        lastUpdated: now,
      ).copyWith(
        isStale: true,
        refreshError: 'Some player stats could not be loaded.',
      );
    } else {
      section = const HomeSection<PlayerStatsBatch>.error(
        'Could not load player stats.',
      );
    }
    _emitState(state.copyWith(stats: section));
  }

  Future<void> _loadLeaguePages(
    int generation,
    int entryId, {
    required bool refresh,
    bool quiet = false,
  }) async {
    final manager = state.manager.data;
    if (manager == null) return;
    final metadata = manager.allClassicLeagues
        .map(HomeLeagueMetadata.fromLeagueModel)
        .toList(growable: false);
    final requiredKeys = PrivateLeagueCoverageCalculator.requiredPageKeys(
      metadata,
    );

    if (!quiet) {
      final current = state.leagues;
      if (current.data == null && current.status != HomeSectionStatus.loading) {
        _emitState(
          state.copyWith(
            leagues: const HomeSection<HomeLeagueCollection>.loading(),
          ),
        );
      } else if (current.data != null && !current.isRefreshing) {
        _emitState(
          state.copyWith(
            leagues: current.copyWith(isRefreshing: true, refreshError: null),
          ),
        );
      }
    }

    if (requiredKeys.isEmpty) return;
    await Future.wait(
      requiredKeys.map((key) async {
        final (leagueId, page) = key;
        final result = await _homeRepository.getLeagueStandingsPage(
          leagueId,
          page,
          refresh: refresh,
        );
        if (_stale(generation)) return;
        result.fold(
          (failure) {
            _failedLeaguePages.add(key);
          },
          (pageData) {
            _leaguePages[key] = pageData;
            _failedLeaguePages.remove(key);
          },
        );
      }),
    );
  }

  Future<void> _rebuildLeagues(int generation, int entryId) async {
    if (_stale(generation)) return;
    final manager = state.manager.data;
    if (manager == null) {
      final current = state.leagues;
      if (current.data == null) {
        _emitState(
          state.copyWith(
            leagues: const HomeSection<HomeLeagueCollection>.error(
              'Leagues are unavailable.',
            ),
          ),
        );
      } else {
        _emitState(
          state.copyWith(
            leagues: current.copyWith(
              isRefreshing: false,
              isStale: true,
              refreshError: 'Leagues are unavailable.',
            ),
          ),
        );
      }
      return;
    }

    final metadata = manager.allClassicLeagues
        .map(HomeLeagueMetadata.fromLeagueModel)
        .toList(growable: false);
    final picks = _currentValidPicks(state.gameweek);
    final userPoints =
        picks != null ? picks.stats.totalPoints : manager.totalPoints;
    final collection = PrivateLeagueCoverageCalculator.calculate(
      leagues: metadata,
      userEntryId: entryId,
      userTotalPoints: userPoints,
      pages: Map.unmodifiable(_leaguePages),
      failedPages: Set.unmodifiable(_failedLeaguePages),
      isProvisional: state.hasProvisionalFixtures,
    );
    final now = _clock();
    HomeSection<HomeLeagueCollection> section =
        collection.isEmpty
            ? HomeSection<HomeLeagueCollection>.empty(
              value: collection,
              lastUpdated: now,
            )
            : HomeSection<HomeLeagueCollection>.loaded(
              collection,
              lastUpdated: now,
            );
    if (collection.failedPages.isNotEmpty) {
      section = section.copyWith(
        isStale: true,
        refreshError: 'Some league standings could not be loaded.',
      );
    } else if (state.manager.isStale) {
      section = section.copyWith(
        isStale: true,
        refreshError:
            state.manager.refreshError ?? 'Leagues may be out of date.',
      );
    }
    _leagueMetadataSignature = _metadataSignature(manager);
    _emitState(state.copyWith(leagues: section));
  }

  void _beginRefreshAll() {
    final current = state;
    HomeSection<T> begin<T>(HomeSection<T> section) =>
        section.copyWith(isRefreshing: true, refreshError: null);
    _emitState(
      current.copyWith(
        manager: begin(current.manager),
        bootstrap: begin(current.bootstrap),
        picks: begin(current.picks),
        stats: begin(current.stats),
        fixtures: begin(current.fixtures),
        leagues: begin(current.leagues),
        isRefreshing: true,
        refreshError: null,
      ),
    );
  }

  void _finishRefreshing(int generation) {
    if (_stale(generation)) return;
    final current = state;
    HomeSection<T> done<T>(HomeSection<T> section) =>
        section.isRefreshing ? section.copyWith(isRefreshing: false) : section;
    _emitState(
      current.copyWith(
        manager: done(current.manager),
        bootstrap: done(current.bootstrap),
        picks: done(current.picks),
        stats: done(current.stats),
        fixtures: done(current.fixtures),
        leagues: done(current.leagues),
        isRefreshing: false,
      ),
    );
  }

  void _clearGameweekSections(int? gameweek) {
    _emitState(
      state.copyWith(
        gameweek: gameweek,
        picks: const HomeSection<GameWeekPicksModel>(),
        stats: const HomeSection<PlayerStatsBatch>(),
        fixtures: const HomeSection<List<FixtureModel>>(),
        captain: null,
        progress: null,
      ),
    );
  }

  void _markGameweekUnavailable() {
    _emitState(
      state.copyWith(
        picks: const HomeSection<GameWeekPicksModel>.error(
          'Current gameweek is unavailable.',
        ),
        fixtures: const HomeSection<List<FixtureModel>>.error(
          'Current gameweek is unavailable.',
        ),
        stats: const HomeSection<PlayerStatsBatch>(),
        captain: null,
        progress: null,
      ),
    );
  }

  int? _resolveGameweek(HomeState current) {
    final bootstrapGameweek = current.bootstrap.data?.currentEvent;
    if (bootstrapGameweek != null && bootstrapGameweek > 0) {
      return bootstrapGameweek;
    }
    final managerGameweek = current.manager.data?.currentEvent;
    if (managerGameweek != null && managerGameweek > 0) {
      return managerGameweek;
    }
    return null;
  }

  GameWeekPicksModel? _currentValidPicks(int? gameweek) {
    if (gameweek == null) return null;
    final picks = state.picks.data;
    if (picks == null || picks.stats.event != gameweek) return null;
    return picks;
  }

  bool _leagueMetadataChanged() {
    final manager = state.manager.data;
    if (manager == null) return false;
    return _metadataSignature(manager) != _leagueMetadataSignature;
  }

  String _metadataSignature(FantasyManagerModel manager) {
    return manager.allClassicLeagues
        .map(
          (league) =>
              '${league.id}:${league.leagueType}:${league.shortName}:'
              '${league.rank}:${league.lastRank}:${league.rawMemberCount}:'
              '${league.rawPercentileRank}:${league.name}',
        )
        .join('|');
  }

  bool _hasFixtureFinishedTransition(
    List<FixtureModel> previous,
    List<FixtureModel> next,
  ) {
    final previousById = {for (final fixture in previous) fixture.id: fixture};
    for (final fixture in next) {
      if (!fixture.isFinished) continue;
      final old = previousById[fixture.id];
      if (old == null || !old.isFinished) return true;
    }
    return false;
  }

  bool get _shouldPoll {
    if (isClosed || !_appActive || !_routeActive) return false;
    if (state.gameweek == null) return false;
    final fixtures = state.fixtures.data;
    return fixtures != null && fixtures.any((fixture) => fixture.isLive);
  }

  void _syncLivePolling() {
    if (isClosed) {
      _cancelLiveTimer();
      return;
    }
    if (_shouldPoll) {
      _liveTimer ??= Timer.periodic(liveRefreshInterval, (_) => _onPollTick());
    } else {
      _cancelLiveTimer();
    }
  }

  void _cancelLiveTimer() {
    _liveTimer?.cancel();
    _liveTimer = null;
  }

  Future<void> _onPollTick() async {
    if (isClosed ||
        _pollInFlight ||
        _refreshFuture != null ||
        _resumeFuture != null) {
      return;
    }
    if (!_shouldPoll) {
      _syncLivePolling();
      return;
    }
    final generation = _generation;
    final gameweek = state.gameweek;
    final entryId = _entryId;
    if (gameweek == null || entryId == null) return;

    _pollInFlight = true;
    try {
      final previous = state.fixtures.data ?? const <FixtureModel>[];
      final result = await _homeRepository.getFixtures(gameweek, refresh: true);
      if (_stale(generation)) return;
      result.fold(
        (failure) {
          // Keep the previous fixtures, mark them stale, and retry next tick.
          _applyFixturesFailure(failure.errMessage, quiet: true);
        },
        (fixtures) {
          _applyFixturesSuccess(fixtures);
          final transition = _hasFixtureFinishedTransition(previous, fixtures);
          final now = _clock();
          final safetyDue =
              _lastPicksRefreshAt == null ||
              now.difference(_lastPicksRefreshAt!) >=
                  picksSafetyRefreshInterval;
          if (transition || safetyDue) {
            unawaited(
              _quietRefreshPicks(
                generation,
                entryId,
                gameweek,
                markAttempt: true,
              ),
            );
          }
        },
      );
    } finally {
      _pollInFlight = false;
    }
  }

  Future<void> _quietRefreshPicks(
    int generation,
    int entryId,
    int gameweek, {
    required bool markAttempt,
  }) async {
    if (isClosed || _quietPicksInFlight) return;
    _quietPicksInFlight = true;
    if (markAttempt) _lastPicksRefreshAt = _clock();
    try {
      final picks = await _loadPicksSection(
        generation,
        entryId,
        gameweek,
        refresh: true,
        quiet: true,
      );
      if (_stale(generation)) return;
      if (picks != null) {
        await _rebuildLeagues(generation, entryId);
      }
    } finally {
      _quietPicksInFlight = false;
    }
  }

  void _emitState(HomeState next) {
    if (isClosed) return;
    emit(_withDerived(next));
    _syncLivePolling();
  }

  HomeState _withDerived(HomeState current) {
    final gameweek = current.gameweek;
    final picks = current.picks.data;
    if (gameweek == null ||
        picks == null ||
        picks.picks.isEmpty ||
        picks.stats.event != gameweek) {
      return current.copyWith(captain: null, progress: null);
    }
    final statsBatch = current.stats.data;
    final stats =
        statsBatch != null && statsBatch.event == gameweek
            ? statsBatch.stats
            : const <int, PlayerEventStats>{};
    final fixtures = current.fixtures.data ?? const <FixtureModel>[];
    final players = current.bootstrap.data?.playersMap ?? const {};
    final hasProvisional = fixtures.any(
      GameweekProgressCalculator.isProvisionalFixture,
    );
    final captain = EffectiveCaptainCalculator.resolve(
      picks: picks,
      stats: stats,
      isProvisional: hasProvisional,
    );
    final progress = GameweekProgressCalculator.calculate(
      picks: picks,
      stats: stats,
      fixtures: fixtures,
      players: players,
      isProvisional: hasProvisional,
    );
    return current.copyWith(captain: captain, progress: progress);
  }
}
