import 'package:fantasy/features/history/data/models/manager_history_model.dart';
import 'package:fantasy/features/picks/data/models/gameweek_picks_model.dart';
import 'package:fantasy/features/picks/data/models/player_event_stats.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('EventHistory.fromJson', () {
    test('parses numeric fields, string ranks, and scales money fields', () {
      final history = EventHistory.fromJson({
        'event': 7,
        'points': 55,
        'total_points': 510,
        'rank': '1234',
        'overall_rank': 5678,
        'percentile_rank': '87',
        'bank': 15,
        'value': 1005,
        'event_transfers': 2,
        'event_transfers_cost': 4,
        'points_on_bench': 9,
      });

      expect(history.event, 7);
      expect(history.points, 55);
      expect(history.totalPoints, 510);
      expect(history.rank, 1234);
      expect(history.overallRank, 5678);
      expect(history.percentileRank, 87);
      expect(history.bank, 1.5);
      expect(history.teamValue, 100.5);
      expect(history.transfers, 2);
      expect(history.transfersCost, 4);
      expect(history.pointsOnBench, 9);
    });

    test('defaults optional fields and treats invalid string ranks as zero', () {
      final history = EventHistory.fromJson({
        'event': 1,
        'points': 10,
        'total_points': 10,
        'rank': 'not-a-rank',
        'overall_rank': null,
        'percentile_rank': '  ',
      });

      expect(history.rank, 0);
      expect(history.overallRank, 0);
      expect(history.percentileRank, 0);
      expect(history.bank, 0.0);
      expect(history.teamValue, 0.0);
      expect(history.transfers, 0);
      expect(history.transfersCost, 0);
      expect(history.pointsOnBench, 0);
    });

    test('requires event and point fields and rejects malformed types', () {
      expect(
        () => EventHistory.fromJson({'points': 10, 'total_points': 10}),
        throwsA(isA<TypeError>()),
      );
      expect(
        () => EventHistory.fromJson({'event': 1, 'total_points': 10}),
        throwsA(isA<TypeError>()),
      );
      expect(
        () => EventHistory.fromJson({'event': 1, 'points': 10}),
        throwsA(isA<TypeError>()),
      );
      expect(
        () => EventHistory.fromJson({
          'event': '1',
          'points': 10,
          'total_points': 10,
        }),
        throwsA(isA<TypeError>()),
      );
      // Characterization: money fields are divided directly, so a JSON string
      // escapes as NoSuchMethodError rather than being parsed or defaulted.
      expect(
        () => EventHistory.fromJson({
          'event': 1,
          'points': 10,
          'total_points': 10,
          'bank': '15',
        }),
        throwsA(isA<NoSuchMethodError>()),
      );
      expect(
        () => EventHistory.fromJson({
          'event': 1,
          'points': 10,
          'total_points': 10,
          'event_transfers': '2',
        }),
        throwsA(isA<TypeError>()),
      );
    });
  });

  group('ChipUsage.fromJson', () {
    test('parses fields and exposes display names', () {
      final chip = ChipUsage.fromJson({
        'name': 'bboost',
        'time': '2026-10-20T12:00:00Z',
        'event': 7,
      });

      expect(chip.name, 'bboost');
      expect(chip.time, '2026-10-20T12:00:00Z');
      expect(chip.event, 7);
      expect(chip.displayName, 'Bench Boost 💺');
    });

    test('returns unknown chip names unchanged and rejects missing fields', () {
      final chip = ChipUsage.fromJson({
        'name': 'mystery',
        'time': 't',
        'event': 1,
      });
      expect(chip.displayName, 'mystery');

      expect(() => ChipUsage.fromJson({'time': 't', 'event': 1}), throwsA(isA<TypeError>()));
      expect(() => ChipUsage.fromJson({'name': '3xc', 'event': 1}), throwsA(isA<TypeError>()));
      expect(() => ChipUsage.fromJson({'name': '3xc', 'time': 't'}), throwsA(isA<TypeError>()));
    });
  });

  group('ManagerHistoryModel.fromJson', () {
    test('parses season history and chip usage', () {
      final model = ManagerHistoryModel.fromJson({
        'current': [
          {'event': 1, 'points': 50, 'total_points': 50},
          {'event': 2, 'points': 60, 'total_points': 110, 'event_transfers_cost': 4},
        ],
        'chips': [
          {'name': 'wildcard', 'time': 't', 'event': 2},
        ],
      });

      expect(model.currentSeason.map((e) => e.event), [1, 2]);
      expect(model.usedChips.single.name, 'wildcard');
      expect(model.highestPoints, 60);
      expect(model.totalTransfersCost, 4);
      expect(model.averagePoints, 55);
      expect(model.hasUsedChip('wildcard'), isTrue);
      expect(model.hasUsedChip('3xc'), isFalse);
    });

    test('throws when required collections are missing or wrong type', () {
      expect(
        () => ManagerHistoryModel.fromJson({'chips': []}),
        throwsA(isA<TypeError>()),
      );
      expect(
        () => ManagerHistoryModel.fromJson({'current': []}),
        throwsA(isA<TypeError>()),
      );
      expect(
        () => ManagerHistoryModel.fromJson({'current': 'bad', 'chips': []}),
        throwsA(isA<TypeError>()),
      );
    });
  });

  group('GameWeekPicksModel.fromJson', () {
    test('parses chip, automatic substitutions, picks, and entry history', () {
      final model = GameWeekPicksModel.fromJson({
        'active_chip': '3xc',
        'automatic_subs': [
          {'element_in': 1, 'element_out': 2, 'event': 7},
        ],
        'picks': [
          {
            'element': 101,
            'position': 1,
            'multiplier': 1,
            'is_captain': true,
            'is_vice_captain': false,
            'element_type': 1,
          },
          {
            'element': 102,
            'position': 12,
            'multiplier': 0,
            'is_captain': false,
            'is_vice_captain': true,
            'element_type': 4,
          },
        ],
        'entry_history': {'event': 7, 'points': 55, 'total_points': 510},
      });

      expect(model.activeChip, '3xc');
      expect(model.autoSubs.single.elementIn, 1);
      expect(model.autoSubs.single.elementOut, 2);
      expect(model.autoSubs.single.event, 7);
      expect(model.picks.map((p) => p.element), [101, 102]);
      expect(model.startingXI.single.element, 101);
      expect(model.bench.single.element, 102);
      expect(model.captain.element, 101);
      expect(model.hadSubs, isTrue);
      expect(model.stats.points, 55);
    });

    test('handles empty substitute list and missing active chip', () {
      final model = GameWeekPicksModel.fromJson({
        'automatic_subs': [],
        'picks': [],
        'entry_history': {'event': 1, 'points': 0, 'total_points': 0},
      });

      expect(model.activeChip, isNull);
      expect(model.autoSubs, isEmpty);
      expect(model.picks, isEmpty);
      expect(model.hadSubs, isFalse);
    });

    test('throws when required collections are missing or malformed', () {
      expect(
        () => GameWeekPicksModel.fromJson({
          'picks': [],
          'entry_history': {'event': 1, 'points': 0, 'total_points': 0},
        }),
        throwsA(isA<TypeError>()),
      );
      expect(
        () => GameWeekPicksModel.fromJson({
          'automatic_subs': [],
          'entry_history': {'event': 1, 'points': 0, 'total_points': 0},
        }),
        throwsA(isA<TypeError>()),
      );
      expect(
        () => GameWeekPicksModel.fromJson({
          'automatic_subs': [],
          'picks': [],
        }),
        throwsA(isA<TypeError>()),
      );
      expect(
        () => GameWeekPicksModel.fromJson({
          'automatic_subs': [1],
          'picks': [],
          'entry_history': {'event': 1, 'points': 0, 'total_points': 0},
        }),
        throwsA(isA<TypeError>()),
      );
      expect(
        () => GameWeekPicksModel.fromJson({
          'automatic_subs': [],
          'picks': [
            {'element': 1},
          ],
          'entry_history': {'event': 1, 'points': 0, 'total_points': 0},
        }),
        throwsA(isA<TypeError>()),
      );
    });
  });

  group('PlayerEventStats.fromSummary', () {
    test('returns null when history is absent or not a list', () {
      expect(PlayerEventStats.fromSummary({}, 7), isNull);
      expect(PlayerEventStats.fromSummary({'history': 'bad'}, 7), isNull);
      expect(PlayerEventStats.fromSummary({'history': []}, 7), isNull);
    });

    test('ignores non-map rows and finds the first matching round', () {
      final stats = PlayerEventStats.fromSummary({
        'history': [
          'not-a-map',
          {'round': 6, 'total_points': 100},
          {
            'round': '7',
            'minutes': '90',
            'total_points': '12',
            'goals_scored': 2,
            'assists': null,
            'clean_sheets': 'bad',
            'bonus': 3,
          },
          {'round': 7, 'total_points': 99},
        ],
      }, 7);

      expect(stats, isNotNull);
      expect(stats!.event, 7);
      expect(stats.minutes, 90);
      expect(stats.totalPoints, 12);
      expect(stats.goalsScored, 2);
      expect(stats.assists, 0);
      expect(stats.cleanSheets, 0);
      expect(stats.bonus, 3);
    });
  });
}
