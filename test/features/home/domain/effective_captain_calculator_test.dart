import 'package:fantasy/features/history/data/models/event_history.dart';
import 'package:fantasy/features/home/domain/calculators/effective_captain_calculator.dart';
import 'package:fantasy/features/home/domain/models/effective_captain.dart';
import 'package:fantasy/features/picks/data/models/gameweek_picks_model.dart';
import 'package:fantasy/features/picks/data/models/player_event_stats.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('EffectiveCaptainCalculator', () {
    test('resolves normal captain with multiplier 2', () {
      final result = EffectiveCaptainCalculator.resolve(
        picks: _picks(
          captainMultiplier: 2,
          viceMultiplier: 1,
          autoSubs: const [],
        ),
        stats: _stats({1: 8}),
      );

      expect(result, isNotNull);
      expect(result!.elementId, 1);
      expect(result.role, EffectiveCaptainRole.captain);
      expect(result.multiplier, 2);
      expect(result.basePoints, 8);
      expect(result.adjustedPoints, 16);
      expect(result.isProvisional, isFalse);
      expect(result.isPointsKnown, isTrue);
    });

    test('supports Triple Captain multiplier 3', () {
      final result = EffectiveCaptainCalculator.resolve(
        picks: _picks(captainMultiplier: 3, viceMultiplier: 1),
        stats: _stats({1: 12}),
        isProvisional: true,
      );

      expect(result?.multiplier, 3);
      expect(result?.adjustedPoints, 36);
      expect(result?.isProvisional, isTrue);
    });

    test(
      'supports vice-captain fallback when FPL activates its multiplier',
      () {
        final result = EffectiveCaptainCalculator.resolve(
          picks: _picks(captainMultiplier: 1, viceMultiplier: 2),
          stats: _stats({1: 10, 2: 7}),
        );

        expect(result, isNotNull);
        expect(result!.elementId, 2);
        expect(result.role, EffectiveCaptainRole.viceCaptainFallback);
        expect(result.isViceCaptainFallback, isTrue);
        expect(result.multiplier, 2);
        expect(result.basePoints, 7);
        expect(result.adjustedPoints, 14);
      },
    );

    test('does not infer vice fallback from captain flags alone', () {
      final result = EffectiveCaptainCalculator.resolve(
        picks: _picks(captainMultiplier: 1, viceMultiplier: 1),
        stats: _stats({1: 10, 2: 7}),
      );

      expect(result, isNull);
    });

    test('does not infer fallback when both multipliers are inactive', () {
      final result = EffectiveCaptainCalculator.resolve(
        picks: _picks(captainMultiplier: 0, viceMultiplier: 0),
        stats: _stats({1: 10, 2: 7}),
      );

      expect(result, isNull);
    });

    test(
      'captain multiplier 0 with vice multiplier 2 resolves vice fallback',
      () {
        final result = EffectiveCaptainCalculator.resolve(
          picks: _picks(captainMultiplier: 0, viceMultiplier: 2),
          stats: _stats({1: 10, 2: 7}),
        );

        expect(result?.elementId, 2);
        expect(result?.role, EffectiveCaptainRole.viceCaptainFallback);
        expect(result?.multiplier, 2);
        expect(result?.adjustedPoints, 14);
      },
    );

    test('multiple effective armbands are ambiguous and return null', () {
      final result = EffectiveCaptainCalculator.resolve(
        picks: _picks(captainMultiplier: 2, viceMultiplier: 2),
        stats: _stats({1: 10, 2: 5}),
      );

      expect(result, isNull);
    });

    test('impossible multiple armband multipliers never pick a captain', () {
      final result = EffectiveCaptainCalculator.resolve(
        picks: _picks(captainMultiplier: 2, viceMultiplier: 3),
        stats: _stats({1: 10, 2: 5}),
      );

      expect(result, isNull);
    });

    test('contradictory captain and vice flags return null', () {
      final picks = GameWeekPicksModel(
        autoSubs: const [],
        picks: [
          TeamPick(
            element: 1,
            position: 1,
            multiplier: 2,
            isCaptain: true,
            isViceCaptain: true,
            elementType: 4,
          ),
        ],
        stats: _eventHistory(),
      );

      final result = EffectiveCaptainCalculator.resolve(
        picks: picks,
        stats: _stats({1: 10}),
      );

      expect(result, isNull);
    });

    test('missing stats on active vice fallback produce unknown points', () {
      final result = EffectiveCaptainCalculator.resolve(
        picks: _picks(captainMultiplier: 0, viceMultiplier: 2),
        stats: const {},
      );

      expect(result, isNotNull);
      expect(result!.elementId, 2);
      expect(result.role, EffectiveCaptainRole.viceCaptainFallback);
      expect(result.basePoints, isNull);
      expect(result.adjustedPoints, isNull);
      expect(result.isPointsKnown, isFalse);
    });

    test('stats from a different event are treated as unavailable', () {
      final result = EffectiveCaptainCalculator.resolve(
        picks: _picks(captainMultiplier: 2, viceMultiplier: 1),
        stats: _stats({1: 10}, event: 17),
      );

      expect(result, isNotNull);
      expect(result!.elementId, 1);
      expect(result.basePoints, isNull);
      expect(result.adjustedPoints, isNull);
      expect(result.isPointsKnown, isFalse);
    });

    test('missing player stats produce unknown points, not zero', () {
      final result = EffectiveCaptainCalculator.resolve(
        picks: _picks(captainMultiplier: 2, viceMultiplier: 1),
        stats: const {},
      );

      expect(result, isNotNull);
      expect(result!.elementId, 1);
      expect(result.basePoints, isNull);
      expect(result.adjustedPoints, isNull);
      expect(result.isPointsKnown, isFalse);
    });

    test('known zero points remain zero rather than unknown', () {
      final result = EffectiveCaptainCalculator.resolve(
        picks: _picks(captainMultiplier: 2, viceMultiplier: 1),
        stats: _stats({1: 0}),
      );

      expect(result?.basePoints, 0);
      expect(result?.adjustedPoints, 0);
      expect(result?.isPointsKnown, isTrue);
    });

    test('never reapplies automatic substitutions', () {
      final result = EffectiveCaptainCalculator.resolve(
        picks: _picks(
          captainMultiplier: 2,
          viceMultiplier: 1,
          autoSubs: [AutoSub(elementIn: 2, elementOut: 1, event: 18)],
        ),
        stats: _stats({1: 3, 2: 9}),
      );

      expect(result?.elementId, 1);
      expect(result?.adjustedPoints, 6);
    });

    test('does not fall back to highest scorer heuristic', () {
      final result = EffectiveCaptainCalculator.resolve(
        picks: _picks(captainMultiplier: 2, viceMultiplier: 1),
        stats: _stats({1: 2, 2: 15, 3: 12}),
      );

      expect(result?.elementId, 1);
      expect(result?.adjustedPoints, 4);
    });
  });
}

GameWeekPicksModel _picks({
  required int captainMultiplier,
  required int viceMultiplier,
  List<AutoSub> autoSubs = const [],
}) {
  return GameWeekPicksModel(
    autoSubs: autoSubs,
    picks: [
      TeamPick(
        element: 1,
        position: 1,
        multiplier: captainMultiplier,
        isCaptain: true,
        isViceCaptain: false,
        elementType: 4,
      ),
      TeamPick(
        element: 2,
        position: 2,
        multiplier: viceMultiplier,
        isCaptain: false,
        isViceCaptain: true,
        elementType: 3,
      ),
      // Highest-scoring player but not armbanded.
      TeamPick(
        element: 3,
        position: 3,
        multiplier: 1,
        isCaptain: false,
        isViceCaptain: false,
        elementType: 3,
      ),
    ],
    stats: _eventHistory(),
  );
}

EventHistory _eventHistory() {
  return EventHistory(
    event: 18,
    points: 0,
    totalPoints: 0,
    rank: 0,
    overallRank: 0,
    percentileRank: 0,
    bank: 0,
    teamValue: 0,
    transfers: 0,
    transfersCost: 0,
    pointsOnBench: 0,
  );
}

Map<int, PlayerEventStats> _stats(
  Map<int, int> pointsByElement, {
  int event = 18,
}) {
  return {
    for (final entry in pointsByElement.entries)
      entry.key: PlayerEventStats(
        event: event,
        minutes: 90,
        totalPoints: entry.value,
        goalsScored: 0,
        assists: 0,
        cleanSheets: 0,
        bonus: 0,
      ),
  };
}
