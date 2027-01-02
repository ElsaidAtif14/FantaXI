import 'package:fantasy/features/home/domain/models/effective_captain.dart';
import 'package:fantasy/features/picks/data/models/gameweek_picks_model.dart';

enum FixtureState { notStarted, live, finished, unknown }

enum PlayerParticipationStatus { played, didNotPlay, yetToPlay, unknown }

/// Gameweek progress derived from effective FPL picks, player stats, and
/// fixture state.
///
/// Participation counts are computed from [participationByElement] for the
/// effective starting XI so they always sum to the XI size.
class GameweekProgress {
  const GameweekProgress({
    required this.effectiveStartingXI,
    required this.participationByElement,
    required this.effectiveCaptain,
    required this.hasProvisionalFixtures,
    required this.hasLiveFixtures,
    required this.hasUnknownPlayerStats,
    required this.automaticSubs,
  });

  /// Effective starting XI in FPL position order (`position <= 11`).
  final List<TeamPick> effectiveStartingXI;
  final Map<int, PlayerParticipationStatus> participationByElement;
  final EffectiveCaptain? effectiveCaptain;
  final bool hasProvisionalFixtures;
  final bool hasLiveFixtures;
  final bool hasUnknownPlayerStats;

  /// Explanatory only; never re-applied to effective positions.
  final List<AutoSub> automaticSubs;

  int get totalCount => effectiveStartingXI.length;
  bool get hasAutomaticSubs => automaticSubs.isNotEmpty;
  int? get captainElementId => effectiveCaptain?.elementId;

  int get playedCount => _count(PlayerParticipationStatus.played);
  int get didNotPlayCount => _count(PlayerParticipationStatus.didNotPlay);
  int get yetToPlayCount => _count(PlayerParticipationStatus.yetToPlay);
  int get unknownCount => _count(PlayerParticipationStatus.unknown);

  bool get hasUnknownParticipation => unknownCount > 0;
  bool get isProvisional =>
      hasProvisionalFixtures || (effectiveCaptain?.isProvisional ?? false);

  int _count(PlayerParticipationStatus status) {
    var count = 0;
    for (final pick in effectiveStartingXI) {
      if (participationByElement[pick.element] == status) count++;
    }
    return count;
  }
}
