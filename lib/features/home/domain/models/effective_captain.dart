enum EffectiveCaptainRole { captain, viceCaptainFallback }

/// The armbanded player whose FPL multiplier is currently effective.
///
/// Points are nullable because player stats may not be loaded or may have
/// failed; a missing value is never represented as zero.
class EffectiveCaptain {
  const EffectiveCaptain({
    required this.elementId,
    required this.role,
    required this.multiplier,
    required this.basePoints,
    required this.adjustedPoints,
    required this.isProvisional,
  });

  final int elementId;
  final EffectiveCaptainRole role;
  final int multiplier;
  final int? basePoints;
  final int? adjustedPoints;
  final bool isProvisional;

  bool get isPointsKnown => adjustedPoints != null;
  bool get isViceCaptainFallback =>
      role == EffectiveCaptainRole.viceCaptainFallback;
}
