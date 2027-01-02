import 'package:fantasy/features/bootstrap/data/models/player_model.dart';
import 'package:fantasy/features/history/data/models/event_history.dart';
import 'package:fantasy/features/home/domain/calculators/gameweek_progress_calculator.dart';
import 'package:fantasy/features/home/domain/models/gameweek_progress.dart';
import 'package:fantasy/features/matches/data/models/fixture_model.dart';
import 'package:fantasy/features/picks/data/models/gameweek_picks_model.dart';
import 'package:fantasy/features/picks/data/models/player_event_stats.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('fixture state', () {
    test('derives state strictly from fixture flags', () {
      expect(
        GameweekProgressCalculator.fixtureState(null),
        FixtureState.unknown,
      );
      expect(
        GameweekProgressCalculator.fixtureState(
          _fixture(started: false, finished: false, finishedProvisional: false),
        ),
        FixtureState.notStarted,
      );
      expect(
        GameweekProgressCalculator.fixtureState(
          _fixture(started: true, finished: false, finishedProvisional: false),
        ),
        FixtureState.live,
      );
      expect(
        GameweekProgressCalculator.fixtureState(
          _fixture(started: true, finished: true, finishedProvisional: false),
        ),
        FixtureState.finished,
      );
      expect(
        GameweekProgressCalculator.fixtureState(
          _fixture(started: true, finished: false, finishedProvisional: true),
        ),
        FixtureState.finished,
      );
      expect(
        GameweekProgressCalculator.fixtureState(
          _fixture(started: null, finished: false, finishedProvisional: false),
        ),
        FixtureState.unknown,
      );
    });

    test('finished flag wins over inconsistent started/provisional flags', () {
      expect(
        GameweekProgressCalculator.fixtureState(
          _fixture(started: false, finished: true, finishedProvisional: false),
        ),
        FixtureState.finished,
      );
      final finishedAndProvisional = _fixture(
        started: true,
        finished: true,
        finishedProvisional: true,
      );
      expect(
        GameweekProgressCalculator.fixtureState(finishedAndProvisional),
        FixtureState.finished,
      );
      expect(
        GameweekProgressCalculator.isProvisionalFixture(finishedAndProvisional),
        isFalse,
      );
    });
  });

  group('effective picks and participation', () {
    test('uses FPL effective positions and never reapplies automatic subs', () {
      final picks = _picks(
        picks: [..._starters(), _pick(12, 12, type: 2)],
        autoSubs: [AutoSub(elementIn: 12, elementOut: 3, event: 18)],
      );
      // Element 3 is still in position 3 here (the FPL payload would already
      // have swapped positions); the contract must not swap it again.
      final progress = GameweekProgressCalculator.calculate(
        picks: picks,
        stats: _allStats(),
        fixtures: const [],
        players: _allPlayers(),
      );

      expect(progress.effectiveStartingXI.map((p) => p.element), [
        1,
        2,
        3,
        4,
        5,
        6,
        7,
        8,
        9,
        10,
        11,
      ]);
      expect(progress.effectiveStartingXI.any((p) => p.element == 12), isFalse);
      expect(progress.hasAutomaticSubs, isTrue);
      expect(progress.automaticSubs.single.elementIn, 12);
      expect(progress.automaticSubs.single.elementOut, 3);
    });

    test(
      'uses already-swapped effective picks without applying subs again',
      () {
        final updated =
            _starters()
                .map(
                  (pick) =>
                      pick.element == 3
                          ? _pick(3, 12, type: pick.elementType)
                          : pick,
                )
                .toList();
        updated.add(_pick(12, 3, type: 2));
        final stats = _allStats(minutes: 0);
        stats[12] = _stats(12, minutes: 90, points: 6);

        final progress = GameweekProgressCalculator.calculate(
          picks: _picks(
            picks: updated,
            autoSubs: [AutoSub(elementIn: 12, elementOut: 3, event: 18)],
          ),
          stats: stats,
          fixtures: const [],
          players: _allPlayers(),
        );

        expect(
          progress.effectiveStartingXI.map((p) => p.element),
          contains(12),
        );
        expect(
          progress.effectiveStartingXI.map((p) => p.element),
          isNot(contains(3)),
        );
        expect(
          progress.effectiveStartingXI
              .firstWhere((p) => p.element == 12)
              .position,
          3,
        );
        expect(
          progress.participationByElement[12],
          PlayerParticipationStatus.played,
        );
        expect(progress.playedCount, 1);
        expect(progress.automaticSubs.single.elementIn, 12);
        expect(progress.automaticSubs.single.elementOut, 3);
      },
    );

    test('null fixture team ids never associate a player with a fixture', () {
      final progress = GameweekProgressCalculator.calculate(
        picks: _picks(picks: _starters()),
        stats: _allStats(minutes: 0),
        fixtures: [
          _fixture(
            homeTeamId: null,
            awayTeamId: null,
            started: true,
            finished: true,
            finishedProvisional: false,
          ),
        ],
        players: _allPlayers(),
      );

      expect(
        progress.participationByElement[1],
        PlayerParticipationStatus.unknown,
      );
    });

    test('an unknown fixture state makes participation unknown', () {
      final progress = GameweekProgressCalculator.calculate(
        picks: _picks(picks: _starters()),
        stats: _allStats(minutes: 0),
        fixtures: [
          _fixture(
            homeTeamId: 1,
            started: true,
            finished: true,
            finishedProvisional: false,
          ),
          _fixture(
            id: 2,
            homeTeamId: 1,
            started: null,
            finished: null,
            finishedProvisional: false,
          ),
        ],
        players: _allPlayers(),
      );

      expect(
        progress.participationByElement[1],
        PlayerParticipationStatus.unknown,
      );
    });

    test('stats from a different event are treated as unavailable', () {
      final picksList =
          _starters()..[0] = _pick(1, 1, type: 1, captain: true, multiplier: 2);
      final stats = {
        for (var i = 1; i <= 12; i++)
          i: _stats(i, event: 17, minutes: 90, points: 10),
      };

      final progress = GameweekProgressCalculator.calculate(
        picks: _picks(picks: picksList),
        stats: stats,
        fixtures: [
          _fixture(
            homeTeamId: 1,
            started: true,
            finished: true,
            finishedProvisional: false,
          ),
        ],
        players: _allPlayers(),
      );

      expect(
        progress.participationByElement[1],
        PlayerParticipationStatus.unknown,
      );
      expect(progress.hasUnknownPlayerStats, isTrue);
      expect(progress.effectiveCaptain?.elementId, 1);
      expect(progress.effectiveCaptain?.basePoints, isNull);
      expect(progress.effectiveCaptain?.adjustedPoints, isNull);
    });

    test('treats minutes > 0 as played regardless of fixture state', () {
      final picks = _picks(picks: _starters());
      final stats = _allStats(minutes: 0);
      stats[1] = _stats(1, minutes: 1);

      final progress = GameweekProgressCalculator.calculate(
        picks: picks,
        stats: stats,
        fixtures: [
          _fixture(started: false, finished: false, finishedProvisional: false),
        ],
        players: _allPlayers(),
      );

      expect(
        progress.participationByElement[1],
        PlayerParticipationStatus.played,
      );
      expect(progress.playedCount, 1);
    });

    test('zero minutes with a finished fixture is didNotPlay', () {
      final progress = _calculateForTeam(
        team: 1,
        fixture: _fixture(
          started: true,
          finished: true,
          finishedProvisional: false,
        ),
      );

      expect(
        progress.participationByElement[1],
        PlayerParticipationStatus.didNotPlay,
      );
    });

    test('zero minutes with a provisional finished fixture is didNotPlay', () {
      final progress = _calculateForTeam(
        team: 1,
        fixture: _fixture(
          started: true,
          finished: false,
          finishedProvisional: true,
        ),
      );

      expect(
        progress.participationByElement[1],
        PlayerParticipationStatus.didNotPlay,
      );
      expect(progress.hasProvisionalFixtures, isTrue);
      expect(progress.isProvisional, isTrue);
    });

    test('zero minutes before kickoff is yetToPlay', () {
      final progress = _calculateForTeam(
        team: 1,
        fixture: _fixture(
          started: false,
          finished: false,
          finishedProvisional: false,
        ),
      );

      expect(
        progress.participationByElement[1],
        PlayerParticipationStatus.yetToPlay,
      );
      expect(progress.isProvisional, isFalse);
    });

    test('zero minutes during a live fixture remains unknown', () {
      final progress = _calculateForTeam(
        team: 1,
        fixture: _fixture(
          started: true,
          finished: false,
          finishedProvisional: false,
        ),
      );

      expect(
        progress.participationByElement[1],
        PlayerParticipationStatus.unknown,
      );
      expect(progress.hasLiveFixtures, isTrue);
    });

    test('missing player stats remain unknown even with finished fixture', () {
      final picks = _picks(picks: _starters());
      final stats = _allStats(minutes: 0);
      stats.remove(2);

      final progress = GameweekProgressCalculator.calculate(
        picks: picks,
        stats: stats,
        fixtures: [
          _fixture(
            homeTeamId: 2,
            awayTeamId: 99,
            started: true,
            finished: true,
            finishedProvisional: false,
          ),
        ],
        players: _allPlayers(),
      );

      expect(
        progress.participationByElement[2],
        PlayerParticipationStatus.unknown,
      );
      expect(progress.hasUnknownPlayerStats, isTrue);
      // Other players have no fixture and still have stats with 0 minutes.
      expect(
        progress.participationByElement[1],
        PlayerParticipationStatus.unknown,
      );
    });

    test('player with unknown team or no fixture is unknown', () {
      final picks = _picks(picks: _starters());
      final players = _allPlayers()..remove(1);

      final progress = GameweekProgressCalculator.calculate(
        picks: picks,
        stats: _allStats(minutes: 0),
        fixtures: const [],
        players: players,
      );

      expect(
        progress.participationByElement[1],
        PlayerParticipationStatus.unknown,
      );
      expect(
        progress.participationByElement[2],
        PlayerParticipationStatus.unknown,
      );
    });

    test('double gameweek with one finished and one upcoming fixture is '
        'yetToPlay', () {
      final progress = GameweekProgressCalculator.calculate(
        picks: _picks(picks: _starters()),
        stats: _allStats(minutes: 0),
        fixtures: [
          _fixture(
            homeTeamId: 1,
            started: true,
            finished: true,
            finishedProvisional: false,
          ),
          _fixture(
            id: 2,
            homeTeamId: 1,
            started: false,
            finished: false,
            finishedProvisional: false,
          ),
        ],
        players: _allPlayers(),
      );

      expect(
        progress.participationByElement[1],
        PlayerParticipationStatus.yetToPlay,
      );
    });

    test(
      'double gameweek with one finished and one live fixture is unknown',
      () {
        final progress = GameweekProgressCalculator.calculate(
          picks: _picks(picks: _starters()),
          stats: _allStats(minutes: 0),
          fixtures: [
            _fixture(
              homeTeamId: 1,
              started: true,
              finished: true,
              finishedProvisional: false,
            ),
            _fixture(
              id: 2,
              homeTeamId: 1,
              started: true,
              finished: false,
              finishedProvisional: false,
            ),
          ],
          players: _allPlayers(),
        );

        expect(
          progress.participationByElement[1],
          PlayerParticipationStatus.unknown,
        );
      },
    );

    test('counts are internally consistent and cover only effective XI', () {
      final picks = _picks(picks: [..._starters(), _pick(12, 12, type: 2)]);
      final stats = _allStats(minutes: 0);
      // Element 1 played.
      stats[1] = _stats(1, minutes: 90, points: 6);
      // Element 2 did not play (finished fixture below).
      // Element 3 yetToPlay (not started fixture below).
      // Elements 4..11 have no fixture => unknown.
      // Bench player 12 is unknown but must not be counted.
      stats.remove(12);

      final progress = GameweekProgressCalculator.calculate(
        picks: picks,
        stats: stats,
        fixtures: [
          _fixture(
            homeTeamId: 2,
            awayTeamId: 99,
            started: true,
            finished: true,
            finishedProvisional: false,
          ),
          _fixture(
            id: 2,
            homeTeamId: 3,
            awayTeamId: 99,
            started: false,
            finished: false,
            finishedProvisional: false,
          ),
        ],
        players: _allPlayers(),
      );

      expect(progress.effectiveStartingXI, hasLength(11));
      expect(progress.totalCount, 11);
      expect(progress.playedCount, 1);
      expect(progress.didNotPlayCount, 1);
      expect(progress.yetToPlayCount, 1);
      expect(progress.unknownCount, 8);
      expect(
        progress.playedCount +
            progress.didNotPlayCount +
            progress.yetToPlayCount +
            progress.unknownCount,
        progress.effectiveStartingXI.length,
      );
      expect(progress.hasUnknownParticipation, isTrue);
    });

    test('captures effective captain identity and provisional flag', () {
      final picks = _picks(
        picks: [
          _pick(1, 1, type: 1),
          _pick(2, 2, type: 2, captain: true, multiplier: 2),
          _pick(3, 3, type: 2),
          _pick(4, 4, type: 2),
          _pick(5, 5, type: 3),
          _pick(6, 6, type: 3),
          _pick(7, 7, type: 3),
          _pick(8, 8, type: 3),
          _pick(9, 9, type: 4),
          _pick(10, 10, type: 4),
          _pick(11, 11, type: 4),
        ],
      );
      final stats = _allStats();
      stats[2] = _stats(2, minutes: 90, points: 10);

      final progress = GameweekProgressCalculator.calculate(
        picks: picks,
        stats: stats,
        fixtures: [
          _fixture(started: true, finished: false, finishedProvisional: true),
        ],
        players: _allPlayers(),
      );

      expect(progress.effectiveCaptain?.elementId, 2);
      expect(progress.captainElementId, 2);
      expect(progress.effectiveCaptain?.adjustedPoints, 20);
      expect(progress.isProvisional, isTrue);
    });
  });
}

GameweekProgress _calculateForTeam({
  required int team,
  required FixtureModel fixture,
}) {
  return GameweekProgressCalculator.calculate(
    picks: _picks(picks: _starters()),
    stats: _allStats(minutes: 0),
    fixtures: [fixture],
    players: _allPlayers(),
  );
}

GameWeekPicksModel _picks({
  required List<TeamPick> picks,
  List<AutoSub> autoSubs = const [],
}) {
  return GameWeekPicksModel(
    autoSubs: autoSubs,
    picks: picks,
    stats: EventHistory(
      event: 18,
      points: 50,
      totalPoints: 1000,
      rank: 1,
      overallRank: 1,
      percentileRank: 1,
      bank: 0,
      teamValue: 100,
      transfers: 0,
      transfersCost: 0,
      pointsOnBench: 0,
    ),
  );
}

List<TeamPick> _starters() {
  return List.generate(
    11,
    (index) => _pick(index + 1, index + 1, type: index < 1 ? 1 : 3),
  );
}

TeamPick _pick(
  int element,
  int position, {
  int type = 3,
  int multiplier = 1,
  bool captain = false,
  bool vice = false,
}) {
  return TeamPick(
    element: element,
    position: position,
    multiplier: multiplier,
    isCaptain: captain,
    isViceCaptain: vice,
    elementType: type,
  );
}

Map<int, PlayerEventStats> _allStats({int minutes = 90}) {
  return {
    for (var i = 1; i <= 12; i++) i: _stats(i, minutes: minutes, points: i),
  };
}

PlayerEventStats _stats(
  int element, {
  int event = 18,
  int minutes = 0,
  int points = 0,
}) {
  return PlayerEventStats(
    event: event,
    minutes: minutes,
    totalPoints: points,
    goalsScored: 0,
    assists: 0,
    cleanSheets: 0,
    bonus: 0,
  );
}

Map<int, PlayerModel> _allPlayers() {
  return {for (var i = 1; i <= 12; i++) i: _player(i, i)};
}

PlayerModel _player(int id, int team) {
  return PlayerModel(
    id: id,
    firstName: 'Test',
    secondName: 'Player $id',
    webName: 'Player $id',
    team: team,
    elementType: 3,
    nowCost: 50,
    photo: '1',
    form: 0,
    totalPoints: 0,
    status: 'a',
    news: '',
    eventPoints: 0,
    selectedByPercent: '0',
    minutes: 0,
    goalsScored: 0,
    assists: 0,
    cleanSheets: 0,
    bonus: 0,
  );
}

FixtureModel _fixture({
  int id = 1,
  int? homeTeamId = 1,
  int? awayTeamId = 2,
  bool? started = false,
  bool? finished = false,
  bool? finishedProvisional = false,
}) {
  return FixtureModel(
    id: id,
    gameweek: 18,
    kickoffTime: DateTime.utc(2026, 1, 1, 15),
    homeTeamId: homeTeamId,
    awayTeamId: awayTeamId,
    homeScore: null,
    awayScore: null,
    started: started,
    finished: finished,
    finishedProvisional: finishedProvisional,
    minutes: null,
  );
}
