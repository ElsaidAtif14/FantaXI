import 'package:fantasy/features/bootstrap/data/models/bootstrap_model.dart';
import 'package:fantasy/features/home/domain/models/gameweek_progress.dart';
import 'package:fantasy/features/home/presentation/cubit/home_state.dart';
import 'package:fantasy/features/home/presentation/theme/home_theme.dart';
import 'package:fantasy/features/home/presentation/widgets/home_section_panels.dart';
import 'package:fantasy/features/home/presentation/widgets/home_ui_helpers.dart';
import 'package:fantasy/features/picks/data/models/gameweek_picks_model.dart';
import 'package:fantasy/features/picks/data/models/player_event_stats.dart';
import 'package:flutter/material.dart';

/// Gameweek progress pitch/radar built strictly from `HomeState.progress`.
///
/// The effective starting XI, multipliers, and participation come from the
/// domain model; automatic substitutions are never re-applied here.
class HomeGameweekProgressSection extends StatefulWidget {
  const HomeGameweekProgressSection({
    super.key,
    required this.state,
    this.onRetryPicks,
    this.onRetryStats,
    this.onRetryFixtures,
    this.onRetryBootstrap,
    this.onRetryManager,
  });

  final HomeState state;
  final VoidCallback? onRetryPicks;
  final VoidCallback? onRetryStats;
  final VoidCallback? onRetryFixtures;
  final VoidCallback? onRetryBootstrap;
  final VoidCallback? onRetryManager;

  @override
  State<HomeGameweekProgressSection> createState() =>
      _HomeGameweekProgressSectionState();
}

class _HomeGameweekProgressSectionState
    extends State<HomeGameweekProgressSection> {
  int? _selectedElementId;

  @override
  void initState() {
    super.initState();
    _selectedElementId = _defaultSelection(widget.state.progress);
  }

  @override
  void didUpdateWidget(covariant HomeGameweekProgressSection oldWidget) {
    super.didUpdateWidget(oldWidget);
    final picks = _sortedPicks(widget.state.progress);
    final selected = _selectedElementId;
    if (selected == null || !picks.any((pick) => pick.element == selected)) {
      _selectedElementId = _defaultSelection(widget.state.progress);
    }
  }

  int? _defaultSelection(GameweekProgress? progress) {
    if (progress == null) return null;
    final captainId = progress.effectiveCaptain?.elementId;
    if (captainId != null &&
        progress.effectiveStartingXI.any((pick) => pick.element == captainId)) {
      return captainId;
    }
    final picks = _sortedPicks(progress);
    return picks.isEmpty ? null : picks.first.element;
  }

  List<TeamPick> _sortedPicks(GameweekProgress? progress) {
    if (progress == null) return const [];
    final picks = progress.effectiveStartingXI.toList(growable: false)
      ..sort((a, b) => a.position.compareTo(b.position));
    return picks;
  }

  @override
  Widget build(BuildContext context) {
    final palette = HomeTheme.paletteOf(context);
    final state = widget.state;
    final progress = state.progress;

    return Container(
      key: const Key('home_gameweek_progress'),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: palette.glassSurface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: palette.hairline),
      ),
      child: Column(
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
                  'GAMEWEEK PROGRESS',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: HomeTypography.body(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 1.1,
                    color: palette.textPrimary,
                  ),
                ),
              ),
              if (progress != null) ...[
                const SizedBox(width: 8),
                Text(
                  '${progress.playedCount}/${progress.totalCount} PLAYED',
                  key: const Key('home_progress_played_count'),
                  style: HomeTypography.body(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: palette.brightEmerald,
                  ),
                ),
              ],
            ],
          ),
          const SizedBox(height: 12),
          if (progress == null)
            _buildUnavailable(context, state)
          else
            _buildProgress(context, state, progress),
        ],
      ),
    );
  }

  Widget _buildUnavailable(BuildContext context, HomeState state) {
    final picks = state.picks;
    final picksPending =
        picks.data == null &&
        (picks.status == HomeSectionStatus.idle ||
            picks.status == HomeSectionStatus.loading);
    final gameweekPending =
        state.gameweek == null &&
        (state.bootstrap.data == null &&
            (state.bootstrap.status == HomeSectionStatus.idle ||
                state.bootstrap.status == HomeSectionStatus.loading));

    if (picksPending || gameweekPending) {
      return const HomeStatusPanel(
        key: Key('home_progress_loading'),
        isLoading: true,
        message: 'Loading gameweek progress…',
      );
    }

    if (picks.status == HomeSectionStatus.error) {
      return HomeStatusPanel(
        key: const Key('home_progress_error'),
        icon: Icons.cloud_off_rounded,
        message: picks.error ?? 'Gameweek picks are unavailable.',
        onAction: widget.onRetryPicks,
      );
    }

    if (picks.data != null && picks.data!.picks.isEmpty) {
      return HomeStatusPanel(
        key: const Key('home_progress_empty'),
        icon: Icons.groups_2_outlined,
        message: 'Your starting XI is not available for this gameweek.',
        onAction: widget.onRetryPicks,
      );
    }

    if (state.gameweek == null) {
      final action =
          state.bootstrap.status == HomeSectionStatus.error
              ? widget.onRetryBootstrap
              : state.manager.status == HomeSectionStatus.error
              ? widget.onRetryManager
              : widget.onRetryPicks;
      return HomeStatusPanel(
        key: const Key('home_progress_error'),
        icon: Icons.calendar_month_outlined,
        message:
            state.bootstrap.error ??
            state.manager.error ??
            'Gameweek data is not available yet.',
        onAction: action,
      );
    }

    return HomeStatusPanel(
      key: const Key('home_progress_error'),
      icon: Icons.radar_rounded,
      message: 'Gameweek progress is currently unavailable.',
      onAction: widget.onRetryPicks,
      isWarning: true,
    );
  }

  Widget _buildProgress(
    BuildContext context,
    HomeState state,
    GameweekProgress progress,
  ) {
    final palette = HomeTheme.paletteOf(context);
    final picks = _sortedPicks(progress);
    if (picks.isEmpty) {
      return HomeStatusPanel(
        key: const Key('home_progress_empty'),
        icon: Icons.groups_2_outlined,
        message: 'No starting players are available for this gameweek.',
        onAction: widget.onRetryPicks,
      );
    }

    final selectedId = _selectedElementId ?? picks.first.element;
    final selectedPick = picks.firstWhere(
      (pick) => pick.element == selectedId,
      orElse: () => picks.first,
    );
    final statsBatch = state.stats.data;
    final stats =
        statsBatch != null && statsBatch.event == state.gameweek
            ? statsBatch.stats
            : const <int, PlayerEventStats>{};
    final statsLoading =
        state.stats.data == null &&
        (state.stats.status == HomeSectionStatus.idle ||
            state.stats.status == HomeSectionStatus.loading);
    final bootstrap = state.bootstrap.data;

    final info = _playerInfo(
      state: state,
      progress: progress,
      pick: selectedPick,
      stats: stats,
      statsLoading: statsLoading,
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        LayoutBuilder(
          builder: (context, constraints) {
            final available = constraints.maxWidth.clamp(0.0, 360.0);
            final gap = available < 300 ? 3.0 : 4.0;
            final dotSize = ((available - gap * (picks.length - 1)) /
                    picks.length)
                .clamp(18.0, 28.0);
            return Center(
              child: SizedBox(
                width: available,
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    for (var i = 0; i < picks.length; i++) ...[
                      _PlayerDot(
                        pick: picks[i],
                        size: dotSize,
                        state: state,
                        progress: progress,
                        isSelected: picks[i].element == selectedId,
                        onTap: () {
                          setState(() => _selectedElementId = picks[i].element);
                        },
                      ),
                    ],
                  ],
                ),
              ),
            );
          },
        ),
        const SizedBox(height: 12),
        Container(
          key: const Key('gw_progress_info_bar'),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
          decoration: BoxDecoration(
            color: palette.canvas.withValues(alpha: .82),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: palette.hairline),
          ),
          child: Row(
            children: [
              Container(
                width: 7,
                height: 7,
                decoration: BoxDecoration(
                  color: info.dotColor,
                  shape: BoxShape.circle,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  info.text,
                  key: const Key('gw_progress_info_text'),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: HomeTypography.body(
                    fontSize: 11,
                    fontWeight: FontWeight.w500,
                    color: palette.textPrimary,
                    height: 1.3,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Text(
                'Tap dot',
                style: HomeTypography.body(
                  fontSize: 9,
                  color: palette.textMuted,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 10),
        _ProgressSummary(
          progress: progress,
          captainName: _captainName(progress, bootstrap),
        ),
        if (progress.isProvisional || progress.hasUnknownPlayerStats) ...[
          const SizedBox(height: 10),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              if (progress.isProvisional)
                _StatusChip(
                  key: const Key('home_progress_provisional_chip'),
                  label: 'Provisional',
                  color: palette.amber,
                  icon: Icons.schedule_rounded,
                ),
              if (progress.hasUnknownPlayerStats || progress.unknownCount > 0)
                _StatusChip(
                  key: const Key('home_progress_unknown_chip'),
                  label: 'Unknown stats',
                  color: palette.amber,
                  icon: Icons.help_outline_rounded,
                ),
            ],
          ),
        ],
        if (state.stats.status == HomeSectionStatus.error ||
            (statsBatch?.hasFailures ?? false)) ...[
          const SizedBox(height: 10),
          HomeInlineNotice(
            key: const Key('home_progress_stats_notice'),
            message: 'Some player points are unavailable.',
            icon: Icons.cloud_off_rounded,
            actionLabel: 'Retry',
            onAction: widget.onRetryStats,
          ),
        ],
        if (state.fixtures.status == HomeSectionStatus.error) ...[
          const SizedBox(height: 10),
          HomeInlineNotice(
            key: const Key('home_progress_fixtures_notice'),
            message:
                'Fixture status is unavailable; participation may be unknown.',
            icon: Icons.sports_soccer_rounded,
            actionLabel: 'Retry',
            onAction: widget.onRetryFixtures,
          ),
        ],
        if (progress.hasProvisionalFixtures) ...[
          const SizedBox(height: 10),
          HomeInlineNotice(
            key: const Key('home_progress_provisional_notice'),
            message:
                'Provisional fixtures: points and participation may still change.',
            icon: Icons.schedule_rounded,
          ),
        ],
        if (progress.hasAutomaticSubs) ...[
          const SizedBox(height: 10),
          HomeInlineNotice(
            key: const Key('home_progress_autosub_notice'),
            message:
                '${progress.automaticSubs.length} automatic substitution'
                '${progress.automaticSubs.length == 1 ? '' : 's'} '
                'already reflected by FPL.',
            icon: Icons.swap_horiz_rounded,
            color: palette.brightEmerald,
          ),
        ],
      ],
    );
  }

  String _captainName(GameweekProgress progress, BootstrapModel? bootstrap) {
    final captain = progress.effectiveCaptain;
    if (captain == null) return 'unavailable';
    final player = bootstrap?.getPlayer(captain.elementId);
    final name = player?.webName ?? 'Player #${captain.elementId}';
    return captain.isViceCaptainFallback ? '$name (V)' : '$name (C)';
  }

  _PlayerInfo _playerInfo({
    required HomeState state,
    required GameweekProgress progress,
    required TeamPick pick,
    required Map<int, PlayerEventStats> stats,
    required bool statsLoading,
  }) {
    final palette = HomeTheme.paletteOf(context);
    final player = state.bootstrap.data?.getPlayer(pick.element);
    final name = player?.webName ?? 'Player #${pick.element}';
    final effective = progress.effectiveCaptain;
    final isEffectiveCaptain = effective?.elementId == pick.element;
    final captainSuffix =
        isEffectiveCaptain
            ? effective!.isViceCaptainFallback
                ? ' (V)'
                : ' (C)'
            : '';
    final status =
        progress.participationByElement[pick.element] ??
        PlayerParticipationStatus.unknown;
    final statusLabel = switch (status) {
      PlayerParticipationStatus.played => 'Played',
      PlayerParticipationStatus.didNotPlay => 'Did not play',
      PlayerParticipationStatus.yetToPlay => 'Yet to play',
      PlayerParticipationStatus.unknown => 'Status unknown',
    };

    final playerStats = stats[pick.element];
    final String pointsSuffix;
    if (playerStats != null) {
      final points = playerStats.totalPoints * pick.multiplier;
      pointsSuffix =
          ' • $points pts${pick.multiplier > 1 ? ' (×${pick.multiplier})' : ''}';
    } else if (statsLoading) {
      pointsSuffix = ' • points loading';
    } else {
      pointsSuffix = ' • points unavailable';
    }

    final Color dotColor;
    if (isEffectiveCaptain) {
      dotColor = palette.primaryPurple;
    } else {
      dotColor = switch (status) {
        PlayerParticipationStatus.played => palette.emerald,
        PlayerParticipationStatus.didNotPlay => palette.red,
        PlayerParticipationStatus.yetToPlay => palette.textMuted,
        PlayerParticipationStatus.unknown => palette.amber,
      };
    }

    return _PlayerInfo(
      text: '$name$captainSuffix • $statusLabel$pointsSuffix',
      dotColor: dotColor,
    );
  }
}

class _PlayerInfo {
  const _PlayerInfo({required this.text, required this.dotColor});

  final String text;
  final Color dotColor;
}

class _PlayerDot extends StatelessWidget {
  const _PlayerDot({
    required this.pick,
    required this.size,
    required this.state,
    required this.progress,
    required this.isSelected,
    required this.onTap,
  });

  final TeamPick pick;
  final double size;
  final HomeState state;
  final GameweekProgress progress;
  final bool isSelected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = HomeTheme.paletteOf(context);
    final effective = progress.effectiveCaptain;
    final isEffectiveCaptain = effective?.elementId == pick.element;
    final status =
        progress.participationByElement[pick.element] ??
        PlayerParticipationStatus.unknown;
    final player = state.bootstrap.data?.getPlayer(pick.element);
    final playerName = player?.webName ?? 'Player #${pick.element}';

    final Color background;
    final Color borderColor;
    Color foreground;
    Widget content;

    if (isEffectiveCaptain) {
      background = palette.primaryPurple;
      borderColor = palette.brightEmerald.withValues(alpha: .55);
      foreground = palette.onImageText;
      content = Text(
        effective!.isViceCaptainFallback ? 'V' : 'C',
        style: HomeTypography.numeric(
          fontSize: size * .46,
          fontWeight: FontWeight.w800,
          color: foreground,
          height: 1,
        ),
      );
    } else {
      switch (status) {
        case PlayerParticipationStatus.played:
          background = palette.emerald;
          borderColor = palette.emerald;
          foreground = homeForegroundOn(background, palette);
          content = Icon(
            Icons.check_rounded,
            size: size * .5,
            color: foreground,
          );
        case PlayerParticipationStatus.didNotPlay:
          background = palette.red.withValues(alpha: .18);
          borderColor = palette.red.withValues(alpha: .55);
          foreground = palette.red;
          content = Icon(
            Icons.close_rounded,
            size: size * .44,
            color: foreground,
          );
        case PlayerParticipationStatus.yetToPlay:
          background = palette.deepSurface;
          borderColor = palette.textMuted.withValues(alpha: .4);
          foreground = palette.textMuted;
          content = Container(
            width: size * .18,
            height: size * .18,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: palette.textMuted.withValues(alpha: .38),
            ),
          );
        case PlayerParticipationStatus.unknown:
          background = palette.amber.withValues(alpha: .16);
          borderColor = palette.amber.withValues(alpha: .55);
          foreground = palette.amber;
          content = Text(
            '?',
            style: HomeTypography.numeric(
              fontSize: size * .46,
              fontWeight: FontWeight.w800,
              color: foreground,
              height: 1,
            ),
          );
      }
    }

    return Tooltip(
      message:
          '$playerName: ${switch (status) {
            PlayerParticipationStatus.played => 'Played',
            PlayerParticipationStatus.didNotPlay => 'Did not play',
            PlayerParticipationStatus.yetToPlay => 'Yet to play',
            PlayerParticipationStatus.unknown => 'Status unknown',
          }}',
      child: Semantics(
        button: true,
        selected: isSelected,
        label:
            '$playerName, ${isEffectiveCaptain ? 'effective captain, ' : ''}${switch (status) {
              PlayerParticipationStatus.played => 'played',
              PlayerParticipationStatus.didNotPlay => 'did not play',
              PlayerParticipationStatus.yetToPlay => 'yet to play',
              PlayerParticipationStatus.unknown => 'status unknown',
            }}',
        child: GestureDetector(
          key: Key('gw_progress_dot_${pick.element}'),
          behavior: HitTestBehavior.opaque,
          onTap: onTap,
          child: Container(
            width: size,
            height: size,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: background,
              border: Border.all(
                color: isSelected ? palette.textPrimary : borderColor,
                width: isSelected ? 2 : 1,
              ),
              boxShadow:
                  isSelected
                      ? [
                        BoxShadow(
                          color: borderColor.withValues(alpha: .38),
                          blurRadius: 8,
                        ),
                      ]
                      : null,
            ),
            child: content,
          ),
        ),
      ),
    );
  }
}

class _ProgressSummary extends StatelessWidget {
  const _ProgressSummary({required this.progress, required this.captainName});

  final GameweekProgress progress;
  final String captainName;

  @override
  Widget build(BuildContext context) {
    final palette = HomeTheme.paletteOf(context);
    final baseStyle = HomeTypography.body(
      fontSize: 10,
      color: palette.textMuted,
    );
    final separator = Text('•', style: baseStyle);

    return Wrap(
      alignment: WrapAlignment.center,
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: 6,
      runSpacing: 2,
      children: [
        Text('${progress.playedCount} Played', style: baseStyle),
        separator,
        Text('${progress.yetToPlayCount} Yet to play', style: baseStyle),
        if (progress.didNotPlayCount > 0) ...[
          separator,
          Text('${progress.didNotPlayCount} Did not play', style: baseStyle),
        ],
        if (progress.unknownCount > 0) ...[
          separator,
          Text('${progress.unknownCount} Unknown', style: baseStyle),
        ],
        separator,
        Text(
          'Captain: $captainName',
          key: const Key('home_progress_captain_summary'),
          style: baseStyle.copyWith(
            fontWeight: FontWeight.w700,
            color: palette.textPrimary,
          ),
        ),
      ],
    );
  }
}

class _StatusChip extends StatelessWidget {
  const _StatusChip({
    super.key,
    required this.label,
    required this.color,
    required this.icon,
  });

  final String label;
  final Color color;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: .12),
        borderRadius: BorderRadius.circular(99),
        border: Border.all(color: color.withValues(alpha: .35)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 11, color: color),
          const SizedBox(width: 4),
          Text(
            label,
            style: HomeTypography.body(
              fontSize: 9,
              fontWeight: FontWeight.w700,
              color: color,
            ),
          ),
        ],
      ),
    );
  }
}
