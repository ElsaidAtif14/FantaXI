import 'package:cached_network_image/cached_network_image.dart';
import 'package:fantasy/features/bootstrap/data/models/bootstrap_model.dart';
import 'package:fantasy/features/bootstrap/data/models/player_model.dart';
import 'package:fantasy/features/bootstrap/data/models/team_model.dart';
import 'package:fantasy/features/home/domain/models/effective_captain.dart';
import 'package:fantasy/features/home/presentation/cubit/home_state.dart';
import 'package:fantasy/features/home/presentation/theme/home_theme.dart';
import 'package:fantasy/features/home/presentation/widgets/home_section_panels.dart';
import 'package:fantasy/features/home/presentation/widgets/home_ui_helpers.dart';
import 'package:fantasy/features/matches/data/models/fixture_model.dart';
import 'package:flutter/material.dart';

/// Captain Spotlight built strictly from `HomeState.captain` (the effective
/// armband resolved by the domain layer, including vice-captain fallback and
/// FPL multipliers) plus real bootstrap/fixture/chip data.
class HomeCaptainSpotlightSection extends StatelessWidget {
  const HomeCaptainSpotlightSection({
    super.key,
    required this.state,
    this.onRetryPicks,
    this.onRetryStats,
    this.onRetryBootstrap,
    this.onRetryManager,
  });

  final HomeState state;
  final VoidCallback? onRetryPicks;
  final VoidCallback? onRetryStats;
  final VoidCallback? onRetryBootstrap;
  final VoidCallback? onRetryManager;

  @override
  Widget build(BuildContext context) {
    final palette = HomeTheme.paletteOf(context);
    final captain = state.captain;
    final picks = state.picks.data;
    final activeChip = picks?.activeChip;

    return Column(
      key: const Key('home_captain_spotlight'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Container(
              width: 6,
              height: 6,
              decoration: BoxDecoration(
                color: palette.primaryPurple,
                shape: BoxShape.circle,
              ),
            ),
            const SizedBox(width: 7),
            Expanded(
              child: Text(
                'CAPTAIN SPOTLIGHT',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: HomeTypography.body(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 1.1,
                  color: palette.textMuted,
                ),
              ),
            ),
            if (activeChip != null && activeChip.trim().isNotEmpty) ...[
              const SizedBox(width: 8),
              _ChipPill(
                key: const Key('home_captain_chip'),
                label: homeFormatChip(activeChip),
                palette: palette,
              ),
            ],
          ],
        ),
        const SizedBox(height: 8),
        if (captain == null)
          _buildUnavailable(context)
        else
          _buildCaptainCard(context, captain, activeChip),
      ],
    );
  }

  Widget _buildUnavailable(BuildContext context) {
    final picks = state.picks;
    final picksLoading =
        picks.data == null &&
        (picks.status == HomeSectionStatus.idle ||
            picks.status == HomeSectionStatus.loading);
    final gameweekLoading =
        state.gameweek == null &&
        (state.manager.status == HomeSectionStatus.idle ||
            state.manager.status == HomeSectionStatus.loading ||
            state.bootstrap.status == HomeSectionStatus.idle ||
            state.bootstrap.status == HomeSectionStatus.loading);

    if (picksLoading || gameweekLoading) {
      return const HomeStatusPanel(
        key: Key('home_captain_loading'),
        isLoading: true,
        message: 'Loading captain spotlight…',
      );
    }

    if (picks.status == HomeSectionStatus.error) {
      return HomeStatusPanel(
        key: const Key('home_captain_error'),
        icon: Icons.cloud_off_rounded,
        message: picks.error ?? 'Captain data is unavailable.',
        onAction: onRetryPicks,
      );
    }

    if (picks.data != null && picks.data!.picks.isEmpty) {
      return HomeStatusPanel(
        key: const Key('home_captain_empty'),
        icon: Icons.person_outline_rounded,
        message: 'No captain is available for this gameweek.',
        onAction: onRetryPicks,
      );
    }

    if (state.gameweek == null) {
      final message =
          state.bootstrap.error ??
          state.manager.error ??
          'Gameweek data is not available yet.';
      final action =
          state.bootstrap.status == HomeSectionStatus.error
              ? onRetryBootstrap
              : state.manager.status == HomeSectionStatus.error
              ? onRetryManager
              : onRetryPicks;
      return HomeStatusPanel(
        key: const Key('home_captain_error'),
        icon: Icons.calendar_month_outlined,
        message: message,
        onAction: action,
      );
    }

    // Picks may be present and valid while no armband resolves (for example,
    // both armbanded picks have a multiplier below 2). Never invent a captain.
    return HomeStatusPanel(
      key: const Key('home_captain_empty'),
      icon: Icons.person_search_rounded,
      message: 'No effective captain could be resolved for this gameweek.',
      onAction: onRetryPicks,
    );
  }

  Widget _buildCaptainCard(
    BuildContext context,
    EffectiveCaptain captain,
    String? activeChip,
  ) {
    final palette = HomeTheme.paletteOf(context);
    final bootstrap = state.bootstrap.data;
    final player = bootstrap?.getPlayer(captain.elementId);
    final team = player == null ? null : bootstrap?.getTeam(player.team);
    final fixtureStatus = _fixtureStatus(captain.elementId, bootstrap, team);
    final playerName = _playerName(player, captain);
    final initial = _initial(playerName);
    final roleLabel =
        captain.isViceCaptainFallback ? 'VICE CAPTAIN' : 'CAPTAIN';
    final pointsKnown = captain.isPointsKnown;
    final pointsText =
        pointsKnown ? '${homeFormatPoints(captain.adjustedPoints!)} pts' : '—';
    final breakdown =
        pointsKnown
            ? '${captain.basePoints ?? '—'} × ${captain.multiplier} '
                '${captain.isViceCaptainFallback ? 'vice captain' : 'captain'}'
            : state.stats.status == HomeSectionStatus.error
            ? 'Points unavailable'
            : 'Points pending';
    final statsBatch = state.stats.data;
    final statsFailed =
        state.stats.status == HomeSectionStatus.error ||
        (statsBatch != null && statsBatch.hasFailures);
    final bootstrapFailed =
        state.bootstrap.status == HomeSectionStatus.error && bootstrap == null;
    final provisional =
        captain.isProvisional ||
        (state.progress?.isProvisional ?? false) ||
        state.hasProvisionalFixtures;
    final liveFixture = _isPlayerFixtureLive(captain.elementId, bootstrap);

    return Container(
      key: const Key('home_captain_card'),
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: palette.primaryPurple.withValues(alpha: .35)),
        gradient: palette.spotlightGradient,
        boxShadow: [
          BoxShadow(
            color: palette.primaryPurple.withValues(alpha: .12),
            blurRadius: 18,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                _CaptainAvatar(
                  player: player,
                  initial: initial,
                  isViceCaptain: captain.isViceCaptainFallback,
                  palette: palette,
                ),
                const SizedBox(width: 11),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '×${captain.multiplier} $roleLabel BONUS',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: HomeTypography.body(
                          fontSize: 8.5,
                          fontWeight: FontWeight.w700,
                          letterSpacing: .8,
                          color: palette.primaryPurple,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        playerName,
                        key: const Key('home_captain_name'),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: HomeTypography.body(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                          color: palette.textPrimary,
                          height: 1.2,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Row(
                        children: [
                          if (liveFixture) ...[
                            Container(
                              width: 6,
                              height: 6,
                              decoration: BoxDecoration(
                                color: palette.brightEmerald,
                                shape: BoxShape.circle,
                              ),
                            ),
                            const SizedBox(width: 4),
                          ],
                          Expanded(
                            child: Text(
                              fixtureStatus,
                              key: const Key('home_captain_fixture_status'),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: HomeTypography.body(
                                fontSize: 10,
                                fontWeight: FontWeight.w500,
                                color:
                                    liveFixture
                                        ? palette.brightEmerald
                                        : palette.textMuted,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                _CaptainPointsBadge(
                  pointsText: pointsText,
                  breakdown: breakdown,
                  pointsKnown: pointsKnown,
                  provisional: provisional,
                  palette: palette,
                ),
              ],
            ),
            if (activeChip != null && activeChip.trim().isNotEmpty) ...[
              const SizedBox(height: 8),
              Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  'Active chip: ${homeFormatChip(activeChip)}',
                  key: const Key('home_captain_chip_detail'),
                  style: HomeTypography.body(
                    fontSize: 9.5,
                    fontWeight: FontWeight.w600,
                    color: palette.textMuted,
                  ),
                ),
              ),
            ],
            if (provisional) ...[
              const SizedBox(height: 9),
              HomeInlineNotice(
                key: const Key('home_captain_provisional'),
                message:
                    'Provisional score: captain points may still change '
                    'after bonus is confirmed.',
                icon: Icons.schedule_rounded,
                color: palette.amber,
              ),
            ],
            if (!pointsKnown && statsFailed) ...[
              const SizedBox(height: 9),
              HomeInlineNotice(
                key: const Key('home_captain_stats_notice'),
                message: 'Captain points are temporarily unavailable.',
                icon: Icons.cloud_off_rounded,
                actionLabel: onRetryStats == null ? null : 'Retry',
                onAction: onRetryStats,
              ),
            ],
            if (bootstrapFailed) ...[
              const SizedBox(height: 9),
              HomeInlineNotice(
                key: const Key('home_captain_bootstrap_notice'),
                message: 'Player details are unavailable right now.',
                icon: Icons.person_outline_rounded,
                actionLabel: onRetryBootstrap == null ? null : 'Retry',
                onAction: onRetryBootstrap,
              ),
            ],
          ],
        ),
      ),
    );
  }

  String _playerName(PlayerModel? player, EffectiveCaptain captain) {
    final webName = player?.webName.trim() ?? '';
    if (webName.isNotEmpty) return webName;
    final firstName = player?.firstName.trim() ?? '';
    final secondName = player?.secondName.trim() ?? '';
    final fullName = '$firstName $secondName'.trim();
    if (fullName.isNotEmpty) return fullName;
    return 'Player #${captain.elementId}';
  }

  String _initial(String name) {
    final trimmed = name.trim();
    if (trimmed.isEmpty) return '?';
    return trimmed.substring(0, 1).toUpperCase();
  }

  String _fixtureStatus(
    int elementId,
    BootstrapModel? bootstrap,
    TeamModel? team,
  ) {
    final player = bootstrap?.getPlayer(elementId);
    if (player == null || bootstrap == null) {
      return 'Player details unavailable';
    }
    final fixtures = state.fixtures.data;
    if (fixtures == null) {
      return state.fixtures.status == HomeSectionStatus.error
          ? 'Fixture status unavailable'
          : 'Loading fixture…';
    }

    FixtureModel? fixture;
    for (final candidate in fixtures) {
      if (candidate.homeTeamId != player.team &&
          candidate.awayTeamId != player.team) {
        continue;
      }
      final sameGameweek =
          state.gameweek == null || candidate.gameweek == state.gameweek;
      if (sameGameweek) {
        fixture = candidate;
        break;
      }
      fixture ??= candidate;
    }
    if (fixture == null) {
      return team == null ? 'Fixture unavailable' : team.name;
    }

    final home = bootstrap.getTeam(fixture.homeTeamId ?? -1);
    final away = bootstrap.getTeam(fixture.awayTeamId ?? -1);
    final label =
        home == null || away == null
            ? (team?.name ?? 'Fixture unavailable')
            : '${home.shortName} vs ${away.shortName}';
    final minutes = fixture.minutes;
    if (fixture.isLive) {
      return minutes != null && minutes > 0
          ? "$label • $minutes' Live"
          : '$label • Live';
    }
    if (fixture.finished == true) {
      return '$label • Full time';
    }
    if (fixture.finishedProvisional == true) {
      return '$label • Provisional';
    }
    if (fixture.started == true) {
      return '$label • Live';
    }
    if (fixture.started == false) {
      return '$label • Not started';
    }
    return '$label • Fixture status unavailable';
  }

  bool _isPlayerFixtureLive(int elementId, BootstrapModel? bootstrap) {
    final player = bootstrap?.getPlayer(elementId);
    final fixtures = state.fixtures.data;
    if (player == null || fixtures == null) return false;
    for (final fixture in fixtures) {
      if (fixture.homeTeamId == player.team ||
          fixture.awayTeamId == player.team) {
        if (fixture.isLive) return true;
      }
    }
    return false;
  }
}

class _CaptainAvatar extends StatelessWidget {
  const _CaptainAvatar({
    required this.player,
    required this.initial,
    required this.isViceCaptain,
    required this.palette,
  });

  final PlayerModel? player;
  final String initial;
  final bool isViceCaptain;
  final HomePalette palette;

  @override
  Widget build(BuildContext context) {
    final fallback = Container(
      width: 48,
      height: 48,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: palette.primaryPurple.withValues(alpha: .20),
        border: Border.all(color: palette.primaryPurple.withValues(alpha: .50)),
      ),
      child: Text(
        initial,
        key: const Key('home_captain_initial'),
        style: HomeTypography.numeric(
          fontSize: 20,
          fontWeight: FontWeight.w800,
          color: palette.textPrimary,
          height: 1,
        ),
      ),
    );
    final photo = player?.photo.trim() ?? '';

    return SizedBox(
      width: 48,
      height: 48,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          ClipOval(
            child:
                player != null && photo.isNotEmpty
                    ? CachedNetworkImage(
                      key: const Key('home_captain_player_image'),
                      imageUrl: player!.imageUrl,
                      width: 48,
                      height: 48,
                      fit: BoxFit.cover,
                      alignment: Alignment.topCenter,
                      placeholder: (_, _) => fallback,
                      errorWidget: (_, _, _) => fallback,
                    )
                    : fallback,
          ),
          Positioned(
            right: -3,
            bottom: -3,
            child: Container(
              key: const Key('home_captain_badge'),
              width: 18,
              height: 18,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: palette.primaryPurple,
                border: Border.all(color: palette.cardSurface, width: 2),
              ),
              child: Text(
                isViceCaptain ? 'V' : 'C',
                style: HomeTypography.body(
                  fontSize: 8,
                  fontWeight: FontWeight.w800,
                  color: palette.onImageText,
                  height: 1,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _CaptainPointsBadge extends StatelessWidget {
  const _CaptainPointsBadge({
    required this.pointsText,
    required this.breakdown,
    required this.pointsKnown,
    required this.provisional,
    required this.palette,
  });

  final String pointsText;
  final String breakdown;
  final bool pointsKnown;
  final bool provisional;
  final HomePalette palette;

  @override
  Widget build(BuildContext context) {
    return Container(
      constraints: const BoxConstraints(minWidth: 66, maxWidth: 86),
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 7),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(12),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors:
              pointsKnown
                  ? [palette.primaryPurple, palette.emerald]
                  : [
                    palette.cardSurface.withValues(alpha: .85),
                    palette.deepSurface.withValues(alpha: .85),
                  ],
        ),
        border: Border.all(
          color:
              pointsKnown
                  ? palette.onImageText.withValues(alpha: .12)
                  : palette.border,
        ),
        boxShadow: [
          if (pointsKnown)
            BoxShadow(
              color: palette.primaryPurple.withValues(alpha: .22),
              blurRadius: 12,
              offset: const Offset(0, 4),
            ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              pointsText,
              key: const Key('home_captain_points'),
              style: HomeTypography.numeric(
                fontSize: 19,
                fontWeight: FontWeight.w800,
                color: pointsKnown ? palette.onImageText : palette.textPrimary,
                height: 1,
              ),
            ),
          ),
          const SizedBox(height: 2),
          Text(
            breakdown,
            key: const Key('home_captain_breakdown'),
            textAlign: TextAlign.center,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: HomeTypography.body(
              fontSize: 7.5,
              fontWeight: FontWeight.w600,
              color:
                  pointsKnown
                      ? palette.onImageText.withValues(alpha: .86)
                      : palette.textMuted,
              height: 1.15,
            ),
          ),
          if (provisional) ...[
            const SizedBox(height: 2),
            Text(
              'PROVISIONAL',
              style: HomeTypography.body(
                fontSize: 6.5,
                fontWeight: FontWeight.w800,
                letterSpacing: .4,
                color: palette.onImageText.withValues(alpha: .86),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _ChipPill extends StatelessWidget {
  const _ChipPill({super.key, required this.label, required this.palette});

  final String label;
  final HomePalette palette;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: palette.amber.withValues(alpha: .14),
        borderRadius: BorderRadius.circular(99),
        border: Border.all(color: palette.amber.withValues(alpha: .35)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.auto_awesome_rounded, size: 11, color: palette.amber),
          const SizedBox(width: 4),
          Text(
            label,
            maxLines: 1,
            style: HomeTypography.body(
              fontSize: 9,
              fontWeight: FontWeight.w700,
              color: palette.amber,
            ),
          ),
        ],
      ),
    );
  }
}
