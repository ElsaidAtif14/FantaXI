import 'package:dartz/dartz.dart';
import 'package:fantasy/core/error/failure.dart';
import 'package:fantasy/features/bootstrap/data/models/gameweek_model.dart';
import 'package:fantasy/features/bootstrap/data/models/player_model.dart';
import 'package:fantasy/features/bootstrap/data/models/team_model.dart';
import 'package:fantasy/features/bootstrap/domain/repositories/bootstrap_repository.dart';
import 'package:fantasy/features/history/data/models/event_history.dart';
import 'package:fantasy/features/home/data/models/home_league_page.dart';
import 'package:fantasy/features/home/data/models/home_league_standing.dart';
import 'package:fantasy/features/home/domain/repositories/home_repository.dart';
import 'package:fantasy/features/manager/data/models/fantasy_manager_model.dart';
import 'package:fantasy/features/manager/data/models/league_model.dart';
import 'package:fantasy/features/manager/domain/repositories/manager_repository.dart';
import 'package:fantasy/features/matches/data/models/fixture_model.dart';
import 'package:fantasy/features/picks/data/models/gameweek_picks_model.dart';
import 'package:fantasy/features/picks/data/models/player_event_stats.dart';
import 'package:fantasy/features/picks/domain/models/player_stats_batch.dart';
import 'package:fantasy/features/picks/domain/repositories/picks_repository.dart';
import 'package:fantasy/features/picks/domain/repositories/player_event_history_repository.dart';

class FakeManagerRepository implements ManagerRepository {
  FakeManagerRepository(this.manager);

  FantasyManagerModel manager;
  FantasyManagerModel Function(int entryId)? managerResolver;
  Failure? failure;
  Future<void>? gate;
  final List<({int entryId, bool refresh})> calls = [];

  @override
  Future<Either<Failure, FantasyManagerModel>> getManager(
    int entryId, {
    bool refresh = false,
  }) async {
    calls.add((entryId: entryId, refresh: refresh));
    await _awaitGate();
    final error = failure;
    if (error != null) return Left(error);
    return Right(managerResolver?.call(entryId) ?? manager);
  }

  Future<void> _awaitGate() async {
    final pending = gate;
    if (pending == null) return;
    gate = null;
    await pending;
  }
}

class FakeBootstrapRepository implements BootstrapRepository {
  FakeBootstrapRepository(this.model);

  BootstrapModel model;
  Failure? failure;
  final List<bool> refreshCalls = [];

  @override
  Future<Either<Failure, BootstrapModel>> getBootstrap({
    bool refresh = false,
  }) async {
    refreshCalls.add(refresh);
    final error = failure;
    if (error != null) return Left(error);
    return Right(model);
  }
}

class FakePicksRepository implements PicksRepository {
  FakePicksRepository(this.picks);

  GameWeekPicksModel picks;
  Failure? failure;
  Future<void>? gate;
  final List<({int entryId, int gw, bool refresh})> calls = [];

  @override
  Future<Either<Failure, GameWeekPicksModel>> getPicks(
    int entryId,
    int gw, {
    bool refresh = false,
  }) async {
    calls.add((entryId: entryId, gw: gw, refresh: refresh));
    final pending = gate;
    if (pending != null) {
      gate = null;
      await pending;
    }
    final error = failure;
    if (error != null) return Left(error);
    return Right(picks);
  }
}

class FakePlayerEventHistoryRepository
    implements PlayerEventHistoryRepository {
  FakePlayerEventHistoryRepository();

  Map<int, PlayerEventStats> stats = {};
  Set<int> failedIds = {};
  Set<int> missingIds = {};
  bool failAll = false;
  bool ignoreEventMismatch = false;
  Future<void>? gate;
  final List<({List<int> ids, int event, bool refresh})> calls = [];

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
    final requested = playerIds.toSet().toList();
    calls.add((ids: requested, event: event, refresh: refresh));
    final pending = gate;
    if (pending != null) {
      gate = null;
      await pending;
    }
    if (failAll) {
      return PlayerStatsBatch(
        event: event,
        requestedIds: requested,
        stats: const {},
        failedIds: requested.toSet(),
        missingIds: const {},
      );
    }
    final loaded = <int, PlayerEventStats>{};
    final missing = <int>{...missingIds};
    final failed = <int>{...failedIds};
    for (final id in requested) {
      if (failed.contains(id)) continue;
      final stat = stats[id];
      if (stat != null && (ignoreEventMismatch || stat.event == event)) {
        loaded[id] = stat;
      } else if (!missing.contains(id)) {
        missing.add(id);
      }
    }
    return PlayerStatsBatch(
      event: event,
      requestedIds: requested,
      stats: loaded,
      failedIds: failed.where(requested.contains).toSet(),
      missingIds: missing.where(requested.contains).toSet(),
    );
  }
}

class FakeHomeRepository implements HomeRepository {
  FakeHomeRepository();

  final Map<int, List<FixtureModel>> fixturesByGameweek = {};
  Failure? fixturesFailure;
  Future<void>? fixturesGate;
  final List<({int gameweek, bool refresh})> fixtureCalls = [];

  final Map<(int, int), HomeLeaguePage> leaguePages = {};
  final Set<(int, int)> failingLeaguePages = {};
  final List<({int leagueId, int page, bool refresh})> leaguePageCalls = [];

  @override
  Future<Either<Failure, List<FixtureModel>>> getFixtures(
    int gameweek, {
    bool refresh = false,
  }) async {
    fixtureCalls.add((gameweek: gameweek, refresh: refresh));
    final pending = fixturesGate;
    if (pending != null) {
      fixturesGate = null;
      await pending;
    }
    final error = fixturesFailure;
    if (error != null) return Left(error);
    return Right(fixturesByGameweek[gameweek] ?? const []);
  }

  @override
  Future<Either<Failure, HomeLeaguePage>> getLeagueStandingsPage(
    int leagueId,
    int page, {
    bool refresh = false,
  }) async {
    leaguePageCalls.add((leagueId: leagueId, page: page, refresh: refresh));
    final key = (leagueId, page);
    if (failingLeaguePages.contains(key)) {
      return Left(Failure(errMessage: 'League page $page failed.'));
    }
    return Right(
      leaguePages[key] ??
          HomeLeaguePage(
            page: page,
            standings: const [],
            hasNext: false,
          ),
    );
  }
}

FantasyManagerModel testManager({
  int id = 123,
  int currentEvent = 7,
  int totalPoints = 500,
  List<LeagueModel>? leagues,
}) {
  final all = leagues ?? [privateLeague(1, entryRank: 3)];
  return FantasyManagerModel(
    id: id,
    teamName: 'Test FC',
    playerFirstName: 'Test',
    playerLastName: 'Manager',
    totalPoints: totalPoints,
    overallRank: 10000,
    eventPoints: 50,
    currentEvent: currentEvent,
    enteredEvents: [for (var i = 1; i <= currentEvent; i++) i],
    bank: 1.5,
    teamValue: 100.5,
    classicLeagues: all.where((league) => league.leagueType == 'x').toList(),
    globalLeagues: all.where((league) => league.leagueType == 's').toList(),
    allClassicLeagues: all,
    cupMatches: const [],
  );
}

LeagueModel privateLeague(
  int id, {
  String? name,
  int? entryRank,
  int? entryLastRank,
  int? rawMemberCount,
  int? rawPercentileRank,
}) {
  return LeagueModel(
    id: id,
    name: name ?? 'Private $id',
    rank: entryRank,
    lastRank: entryLastRank,
    percentile: rawPercentileRank ?? 0,
    leagueType: 'x',
    rawMemberCount: rawMemberCount,
    rawPercentileRank: rawPercentileRank,
  );
}

LeagueModel systemLeague(
  int id, {
  required String shortName,
  String? name,
  int? entryRank,
}) {
  return LeagueModel(
    id: id,
    name: name ?? shortName,
    rank: entryRank,
    lastRank: entryRank,
    percentile: 0,
    leagueType: 's',
    shortName: shortName,
  );
}

BootstrapModel testBootstrap({
  int? currentEvent = 7,
  List<GameweekModel>? gameweeks,
  List<PlayerModel>? players,
}) {
  final teams = [
    TeamModel(id: 1, name: 'Arsenal', shortName: 'ARS', code: '3'),
    TeamModel(id: 2, name: 'Chelsea', shortName: 'CHE', code: '4'),
  ];
  final gameweekList =
      gameweeks ??
      [
        if (currentEvent != null)
          GameweekModel(id: currentEvent, isCurrent: true, isNext: false),
      ];
  final playerList = players ?? const <PlayerModel>[];
  return BootstrapModel(
    players: playerList,
    playersMap: {for (final player in playerList) player.id: player},
    teams: teams,
    teamsMap: {for (final team in teams) team.id: team},
    gameweeks: gameweekList,
  );
}

GameWeekPicksModel testPicks({
  int event = 7,
  List<TeamPick>? picks,
  int totalPoints = 500,
  List<AutoSub> autoSubs = const [],
}) {
  final pickList =
      picks ??
      [
        TeamPick(
          element: 101,
          position: 1,
          multiplier: 2,
          isCaptain: true,
          isViceCaptain: false,
          elementType: 4,
        ),
        for (var i = 2; i <= 11; i++)
          TeamPick(
            element: 100 + i,
            position: i,
            multiplier: 1,
            isCaptain: false,
            isViceCaptain: i == 2,
            elementType: 3,
          ),
      ];
  return GameWeekPicksModel(
    activeChip: null,
    autoSubs: autoSubs,
    picks: pickList,
    stats: EventHistory(
      event: event,
      points: 50,
      totalPoints: totalPoints,
      rank: 10000,
      overallRank: 10000,
      percentileRank: 50,
      bank: 1.5,
      teamValue: 100.5,
      transfers: 0,
      transfersCost: 0,
      pointsOnBench: 0,
    ),
  );
}

PlayerEventStats testStats({
  required int event,
  int minutes = 90,
  int points = 8,
}) {
  return PlayerEventStats(
    event: event,
    minutes: minutes,
    totalPoints: points,
    goalsScored: 1,
    assists: 0,
    cleanSheets: 0,
    bonus: 0,
  );
}

FixtureModel testFixture({
  int id = 1,
  int gameweek = 7,
  int homeTeamId = 1,
  int awayTeamId = 2,
  bool? started = true,
  bool? finished = false,
  bool? finishedProvisional = false,
}) {
  return FixtureModel(
    id: id,
    gameweek: gameweek,
    kickoffTime: DateTime.utc(2026, 10, 20),
    homeTeamId: homeTeamId,
    awayTeamId: awayTeamId,
    homeScore: null,
    awayScore: null,
    started: started,
    finished: finished,
    finishedProvisional: finishedProvisional,
    minutes: started == true ? 60 : 0,
  );
}

HomeLeagueStanding standing({
  required int entryId,
  required int rank,
  int? totalPoints,
  String? teamName,
  String? playerName,
  int lastRank = 0,
}) {
  return HomeLeagueStanding(
    id: entryId,
    entryId: entryId,
    playerName: playerName ?? 'Manager $entryId',
    teamName: teamName ?? 'Team $entryId',
    rank: rank,
    lastRank: lastRank,
    eventTotal: 50,
    totalPoints: totalPoints,
  );
}

HomeLeaguePage testLeaguePage({
  required int page,
  required List<HomeLeagueStanding> standings,
  bool hasNext = false,
}) {
  return HomeLeaguePage(
    page: page,
    standings: standings,
    hasNext: hasNext,
    lastUpdated: '2026-10-20T12:00:00Z',
  );
}
