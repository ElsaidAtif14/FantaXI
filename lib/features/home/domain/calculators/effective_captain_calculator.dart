import 'package:fantasy/features/home/domain/calculators/event_stats_filter.dart';
import 'package:fantasy/features/home/domain/models/effective_captain.dart';
import 'package:fantasy/features/picks/data/models/gameweek_picks_model.dart';
import 'package:fantasy/features/picks/data/models/player_event_stats.dart';

class EffectiveCaptainCalculator {
  const EffectiveCaptainCalculator();

  /// Resolves the effective captain strictly from FPL's returned multipliers.
  ///
  /// A captain normally has multiplier 2 (3 for Triple Captain). When FPL
  /// activates the vice-captain, its returned multiplier is >= 2 and the
  /// nominal captain's is below 2. Exactly one armbanded pick with multiplier
  /// >= 2 must exist; zero or multiple effective armbands are treated as
  /// unknown rather than silently resolved. Automatic substitutions are never
  /// re-applied here.
  static EffectiveCaptain? resolve({
    required GameWeekPicksModel picks,
    required Map<int, PlayerEventStats> stats,
    bool isProvisional = false,
  }) {
    final currentStats = filterStatsForEvent(
      event: picks.stats.event,
      stats: stats,
    );
    final armbanded = picks.picks
        .where((pick) => pick.isCaptain || pick.isViceCaptain)
        .where((pick) => pick.multiplier >= 2)
        .toList(growable: false);

    if (armbanded.length != 1) return null;

    final effectivePick = armbanded.single;
    if (effectivePick.isCaptain && effectivePick.isViceCaptain) return null;

    final role =
        effectivePick.isCaptain
            ? EffectiveCaptainRole.captain
            : EffectiveCaptainRole.viceCaptainFallback;

    final playerStats = currentStats[effectivePick.element];
    final basePoints = playerStats?.totalPoints;
    final adjustedPoints =
        playerStats == null
            ? null
            : playerStats.totalPoints * effectivePick.multiplier;

    return EffectiveCaptain(
      elementId: effectivePick.element,
      role: role,
      multiplier: effectivePick.multiplier,
      basePoints: basePoints,
      adjustedPoints: adjustedPoints,
      isProvisional: isProvisional,
    );
  }
}
