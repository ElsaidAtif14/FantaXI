import 'package:fantasy/features/home/presentation/theme/home_theme.dart';
import 'package:fantasy/features/home/presentation/widgets/home_section_panels.dart';
import 'package:fantasy/features/home/presentation/widgets/home_ui_helpers.dart';
import 'package:fantasy/features/manager/data/models/fantasy_manager_model.dart';
import 'package:flutter/material.dart';

/// Redesigned Home hero: team identity, manager, gameweek/live status,
/// season total, current gameweek points/average, overall rank, and finances.
class HomeHeroSection extends StatelessWidget {
  const HomeHeroSection({
    super.key,
    required this.manager,
    this.gameweek,
    this.eventPoints,
    this.isLive = false,
    this.isLiveKnown = true,
    this.isRefreshing = false,
    this.isStale = false,
    this.refreshError,
    this.onRefresh,
    this.onManagerTap,
  });

  final FantasyManagerModel manager;
  final int? gameweek;
  final int? eventPoints;
  final bool isLive;
  final bool isLiveKnown;
  final bool isRefreshing;
  final bool isStale;
  final String? refreshError;
  final VoidCallback? onRefresh;
  final VoidCallback? onManagerTap;

  int get _resolvedGameweek {
    final candidate = gameweek ?? manager.currentEvent;
    if (candidate > 0) return candidate;
    return manager.activeGW;
  }

  int get _resolvedEventPoints => eventPoints ?? manager.eventPoints;

  @override
  Widget build(BuildContext context) {
    final palette = HomeTheme.paletteOf(context);
    final gw = _resolvedGameweek;
    final gwLabel = 'GW$gw';
    final gwPillForeground = homeForegroundOn(palette.amber, palette);
    final pointsPillColor = palette.brightEmerald;

    return Container(
      key: const Key('home_hero_section'),
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: palette.hairline),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            palette.cardSurface.withValues(alpha: .96),
            palette.deepSurface.withValues(alpha: .94),
          ],
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(
              alpha:
                  Theme.of(context).brightness == Brightness.dark ? .26 : .08,
            ),
            blurRadius: 24,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: Stack(
        children: [
          Positioned(
            right: 6,
            top: -4,
            child: IgnorePointer(
              child: ExcludeSemantics(
                child: Text(
                  gwLabel,
                  key: const Key('home_hero_gw_watermark'),
                  style: HomeTypography.numeric(
                    fontSize: 112,
                    fontWeight: FontWeight.w800,
                    color: palette.primaryPurple.withValues(alpha: .15),
                    height: .9,
                    letterSpacing: -3,
                  ),
                ),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 18, 18, 18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(12),
                        gradient: LinearGradient(
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                          colors: [palette.primaryPurple, palette.deepPurple],
                        ),
                        border: Border.all(
                          color: palette.onImageText.withValues(alpha: .16),
                        ),
                      ),
                      child: Icon(
                        Icons.shield_rounded,
                        size: 21,
                        color: palette.onImageText,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Flexible(
                                child: Text(
                                  manager.teamName,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: HomeTypography.body(
                                    fontSize: 15,
                                    fontWeight: FontWeight.w700,
                                    color: palette.textPrimary,
                                    height: 1.15,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Container(
                                key: const Key('home_hero_gw_pill'),
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 2,
                                ),
                                decoration: BoxDecoration(
                                  color: palette.amber,
                                  borderRadius: BorderRadius.circular(99),
                                  boxShadow: [
                                    BoxShadow(
                                      color: palette.amber.withValues(
                                        alpha: .35,
                                      ),
                                      blurRadius: 10,
                                    ),
                                  ],
                                ),
                                child: Text(
                                  gwLabel,
                                  style: HomeTypography.body(
                                    fontSize: 10,
                                    fontWeight: FontWeight.w800,
                                    color: gwPillForeground,
                                    height: 1.2,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 4),
                          Row(
                            children: [
                              Flexible(
                                child: Text(
                                  manager.fullName,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: HomeTypography.body(
                                    fontSize: 11,
                                    color: palette.textMuted,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 6),
                              Container(
                                width: 3,
                                height: 3,
                                decoration: BoxDecoration(
                                  color: palette.textMuted.withValues(
                                    alpha: .6,
                                  ),
                                  shape: BoxShape.circle,
                                ),
                              ),
                              const SizedBox(width: 6),
                              Container(
                                width: 6,
                                height: 6,
                                decoration: BoxDecoration(
                                  color:
                                      !isLiveKnown
                                          ? palette.textMuted
                                          : isLive
                                          ? palette.brightEmerald
                                          : palette.textMuted,
                                  shape: BoxShape.circle,
                                ),
                              ),
                              const SizedBox(width: 4),
                              Flexible(
                                child: Text(
                                  !isLiveKnown
                                      ? 'LIVE STATUS UNAVAILABLE'
                                      : isLive
                                      ? 'LIVE'
                                      : 'NO LIVE MATCHES',
                                  key: const Key('home_hero_live_indicator'),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: HomeTypography.body(
                                    fontSize: 8.5,
                                    fontWeight: FontWeight.w700,
                                    letterSpacing: .8,
                                    color:
                                        isLiveKnown && isLive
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
                    const SizedBox(width: 6),
                    _HeroActionButton(
                      key: const Key('home_hero_refresh'),
                      icon: Icons.refresh_rounded,
                      tooltip: 'Refresh manager',
                      onTap: onRefresh,
                    ),
                    const SizedBox(width: 6),
                    // _HeroActionButton(
                    //   key: const Key('home_hero_manager'),
                    //   icon: Icons.person_rounded,
                    //   tooltip: 'Manager profile',
                    //   onTap: onManagerTap,
                    // ),
                  ],
                ),
                const SizedBox(height: 18),
                LayoutBuilder(
                  builder: (context, constraints) {
                    final seasonTotal = Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'SEASON TOTAL',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: HomeTypography.body(
                            fontSize: 10,
                            fontWeight: FontWeight.w600,
                            letterSpacing: 1.2,
                            color: palette.textMuted,
                            height: 1.1,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.baseline,
                          textBaseline: TextBaseline.alphabetic,
                          children: [
                            Flexible(
                              child: FittedBox(
                                fit: BoxFit.scaleDown,
                                alignment: Alignment.centerLeft,
                                child: Text(
                                  homeFormatPoints(manager.totalPoints),
                                  key: const Key('home_hero_total_points'),
                                  style: HomeTypography.numeric(
                                    fontSize: 56,
                                    fontWeight: FontWeight.w800,
                                    color: palette.textPrimary,
                                    height: .95,
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(width: 5),
                            Text(
                              'pts',
                              style: HomeTypography.numeric(
                                fontSize: 20,
                                fontWeight: FontWeight.w700,
                                color: palette.primaryPurple,
                              ),
                            ),
                          ],
                        ),
                      ],
                    );
                    final gameweekStats = Column(
                      crossAxisAlignment:
                          constraints.maxWidth < 330
                              ? CrossAxisAlignment.start
                              : CrossAxisAlignment.end,
                      children: [
                        Container(
                          key: const Key('home_hero_gw_points'),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 9,
                            vertical: 5,
                          ),
                          decoration: BoxDecoration(
                            color: palette.emerald.withValues(alpha: .16),
                            borderRadius: BorderRadius.circular(99),
                            border: Border.all(
                              color: palette.emerald.withValues(alpha: .42),
                            ),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.trending_up_rounded,
                                size: 14,
                                color: pointsPillColor,
                              ),
                              const SizedBox(width: 4),
                              Flexible(
                                child: Text(
                                  '${homeFormatSignedPoints(_resolvedEventPoints)} pts (GW$gw)',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: HomeTypography.numeric(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w700,
                                    color: pointsPillColor,
                                    height: 1,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 5),
                        Text(
                          'Avg: ${homeFormatAverage(manager)} / GW',
                          key: const Key('home_hero_average'),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: HomeTypography.body(
                            fontSize: 10,
                            color: palette.textMuted,
                          ),
                        ),
                      ],
                    );

                    if (constraints.maxWidth < 330) {
                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          seasonTotal,
                          const SizedBox(height: 10),
                          gameweekStats,
                        ],
                      );
                    }
                    return Row(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Expanded(child: seasonTotal),
                        const SizedBox(width: 8),
                        Flexible(child: gameweekStats),
                      ],
                    );
                  },
                ),
                const SizedBox(height: 14),
                Divider(height: 1, color: palette.hairline),
                const SizedBox(height: 14),
                IntrinsicHeight(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Expanded(
                        flex: 112,
                        child: _OverallRankCard(
                          rankText: manager.rankFormatted,
                          palette: palette,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        flex: 88,
                        child: Column(
                          children: [
                            Expanded(
                              child: _FinanceCard(
                                key: const Key('home_hero_team_value'),
                                label: 'TEAM VALUE',
                                value: homeFormatMoney(manager.teamValue),
                                asset:
                                    'assets/images/home/team_value_mascot.png',
                                mascotKey: const Key(
                                  'home_hero_team_value_mascot',
                                ),
                                palette: palette,
                                valueColor: palette.brightEmerald,
                              ),
                            ),
                            const SizedBox(height: 10),
                            Expanded(
                              child: _FinanceCard(
                                key: const Key('home_hero_bank'),
                                label: 'IN THE BANK',
                                value: homeFormatMoney(manager.bank),
                                asset: 'assets/images/home/bank_mascot.png',
                                mascotKey: const Key('home_hero_bank_mascot'),
                                palette: palette,
                                valueColor: palette.brightEmerald,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                if (isStale ||
                    isRefreshing ||
                    (refreshError != null && refreshError!.isNotEmpty)) ...[
                  const SizedBox(height: 12),
                  HomeInlineNotice(
                    key: const Key('home_hero_notice'),
                    message:
                        isRefreshing
                            ? 'Updating your manager data…'
                            : isStale
                            ? (refreshError?.isNotEmpty == true
                                ? refreshError!
                                : 'Showing the last saved manager data.')
                            : refreshError!,
                    icon:
                        isRefreshing
                            ? Icons.sync_rounded
                            : Icons.info_outline_rounded,
                    color: isRefreshing ? palette.brightEmerald : palette.amber,
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _HeroActionButton extends StatelessWidget {
  const _HeroActionButton({
    super.key,
    required this.icon,
    required this.tooltip,
    this.onTap,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final palette = HomeTheme.paletteOf(context);
    final action = onTap;
    return Tooltip(
      message: tooltip,
      child: Semantics(
        button: true,
        label: tooltip,
        child: Material(
          color: palette.cardSurface.withValues(alpha: .62),
          shape: CircleBorder(side: BorderSide(color: palette.border)),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: action,
            child: SizedBox(
              width: 34,
              height: 34,
              child: Icon(
                icon,
                size: 17,
                color:
                    action == null
                        ? palette.textMuted.withValues(alpha: .5)
                        : palette.textMuted,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _OverallRankCard extends StatelessWidget {
  const _OverallRankCard({required this.rankText, required this.palette});

  final String rankText;
  final HomePalette palette;

  @override
  Widget build(BuildContext context) {
    return Container(
      key: const Key('home_hero_rank_card'),
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(14),
        gradient: palette.rankCardGradient,
        border: Border.all(color: palette.primaryPurple.withValues(alpha: .38)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: .14),
            blurRadius: 14,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Stack(
        children: [
          Positioned(
            right: -10,
            bottom: -16,
            width: 96,
            height: 96,
            child: Image.asset(
              'assets/images/home/rank_mascot.png',
              key: const Key('home_hero_rank_mascot'),
              fit: BoxFit.contain,
              excludeFromSemantics: true,
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 11, 26, 11),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  'OVERALL RANK',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: HomeTypography.body(
                    fontSize: 8,
                    fontWeight: FontWeight.w700,
                    letterSpacing: .6,
                    color: palette.textMuted,
                  ),
                ),
                const SizedBox(height: 3),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(
                    rankText,
                    key: const Key('home_hero_rank_value'),
                    style: HomeTypography.numeric(
                      fontSize: 30,
                      fontWeight: FontWeight.w800,
                      color: palette.textPrimary,
                      height: 1,
                    ),
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  'Season rank',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: HomeTypography.body(
                    fontSize: 8.5,
                    color: palette.textMuted,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _FinanceCard extends StatelessWidget {
  const _FinanceCard({
    super.key,
    required this.label,
    required this.value,
    required this.asset,
    required this.mascotKey,
    required this.palette,
    required this.valueColor,
  });

  final String label;
  final String value;
  final String asset;
  final Key mascotKey;
  final HomePalette palette;
  final Color valueColor;

  @override
  Widget build(BuildContext context) {
    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(14),
        color: palette.cardSurface.withValues(alpha: .72),
        border: Border.all(color: palette.border.withValues(alpha: .7)),
      ),
      child: Stack(
        children: [
          Positioned(
            right: -6,
            bottom: -9,
            width: 56,
            height: 56,
            child: Image.asset(
              asset,
              key: mascotKey,
              fit: BoxFit.contain,
              excludeFromSemantics: true,
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(10, 8, 22, 8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: HomeTypography.body(
                    fontSize: 7.5,
                    fontWeight: FontWeight.w700,
                    letterSpacing: .6,
                    color: palette.textMuted,
                  ),
                ),
                const SizedBox(height: 2),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(
                    value,
                    style: HomeTypography.numeric(
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                      color: valueColor,
                      height: 1.05,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
