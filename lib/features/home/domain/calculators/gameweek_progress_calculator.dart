import 'package:fantasy/features/bootstrap/data/models/player_model.dart';
import 'package:fantasy/features/home/domain/calculators/effective_captain_calculator.dart';
import 'package:fantasy/features/home/domain/calculators/event_stats_filter.dart';
import 'package:fantasy/features/home/domain/models/gameweek_progress.dart';
import 'package:fantasy/features/matches/data/models/fixture_model.dart';
import 'package:fantasy/features/picks/data/models/gameweek_picks_model.dart';
import 'package:fantasy/features/picks/data/models/player_event_stats.dart';

class GameweekProgressCalculator {
  const GameweekProgressCalculator();

  static FixtureState fixtureState(FixtureModel? fixture) {
    if (fixture == null) return FixtureState.unknown;
    if (fixture.isFinished) return FixtureState.finished;
    if (fixture.started == true) return FixtureState.live;
    if (fixture.started == false) return FixtureState.notStarted;
    return FixtureState.unknown;
  }

  static bool isProvisionalFixture(FixtureModel fixture) {
    return fixture.finishedProvisional == true && fixture.finished != true;
  }

  static GameweekProgress calculate({
    required GameWeekPicksModel picks,
    required Map<int, PlayerEventStats> stats,
    required List<FixtureModel> fixtures,
    required Map<int, PlayerModel> players,
    bool isProvisional = false,
  }) {
    final currentStats = filterStatsForEvent(
      event: picks.stats.event,
      stats: stats,
    );
    final effectiveStartingXI = picks.picks
        .where((pick) => pick.isStarting)
        .toList(growable: false);

    final participation = <int, PlayerParticipationStatus>{};
    for (final pick in picks.picks) {
      final player = players[pick.element];
      participation[pick.element] = _participationFor(
        stats: currentStats[pick.element],
        playerTeamId: player?.team,
        fixtures: fixtures,
      );
    }

    final hasProvisionalFixtures = fixtures.any(isProvisionalFixture);
    final hasLiveFixtures = fixtures.any(
      (fixture) => fixtureState(fixture) == FixtureState.live,
    );
    final effectiveCaptain = EffectiveCaptainCalculator.resolve(
      picks: picks,
      stats: currentStats,
      isProvisional: isProvisional || hasProvisionalFixtures,
    );
    final hasUnknownPlayerStats = effectiveStartingXI.any(
      (pick) => !currentStats.containsKey(pick.element),
    );

    return GameweekProgress(
      effectiveStartingXI: List.unmodifiable(effectiveStartingXI),
      participationByElement: Map.unmodifiable(participation),
      effectiveCaptain: effectiveCaptain,
      hasProvisionalFixtures: hasProvisionalFixtures,
      hasLiveFixtures: hasLiveFixtures,
      hasUnknownPlayerStats: hasUnknownPlayerStats,
      automaticSubs: List.unmodifiable(picks.autoSubs),
    );
  }

  static PlayerParticipationStatus _participationFor({
    required PlayerEventStats? stats,
    required int? playerTeamId,
    required List<FixtureModel> fixtures,
  }) {
    if (stats == null) return PlayerParticipationStatus.unknown;

    if (stats.minutes > 0) return PlayerParticipationStatus.played;

    if (playerTeamId == null) return PlayerParticipationStatus.unknown;

    final teamFixtures = fixtures
        .where(
          (fixture) =>
              fixture.homeTeamId == playerTeamId ||
              fixture.awayTeamId == playerTeamId,
        )
        .toList(growable: false);
    if (teamFixtures.isEmpty) return PlayerParticipationStatus.unknown;

    final states = teamFixtures.map(fixtureState).toList(growable: false);

    // Zero minutes during a live fixture does not establish on-pitch or
    // bench status for a specific player.
    if (states.contains(FixtureState.live)) {
      return PlayerParticipationStatus.unknown;
    }
    if (states.contains(FixtureState.unknown)) {
      return PlayerParticipationStatus.unknown;
    }
    if (states.contains(FixtureState.notStarted)) {
      return PlayerParticipationStatus.yetToPlay;
    }
    if (states.every((state) => state == FixtureState.finished)) {
      return PlayerParticipationStatus.didNotPlay;
    }
    return PlayerParticipationStatus.unknown;
  }
}
