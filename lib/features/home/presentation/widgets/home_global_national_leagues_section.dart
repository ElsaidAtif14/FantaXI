import 'package:fantasy/features/home/data/models/home_league_metadata.dart';
import 'package:fantasy/features/home/domain/calculators/private_league_calculator.dart';
import 'package:fantasy/features/home/domain/models/home_league_collection.dart';
import 'package:fantasy/features/home/domain/models/league_classification.dart';
import 'package:fantasy/features/home/presentation/cubit/home_state.dart';
import 'package:fantasy/features/home/presentation/theme/home_theme.dart';
import 'package:fantasy/features/home/presentation/widgets/home_section_panels.dart';
import 'package:fantasy/features/home/presentation/widgets/home_ui_helpers.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

/// Global (Worldwide) and National official leagues built exclusively from
/// classified official metadata in `HomeState.leagues`.
class HomeGlobalNationalLeaguesSection extends StatelessWidget {
  const HomeGlobalNationalLeaguesSection({
    super.key,
    required this.state,
    this.managerPoints,
    this.onRetryLeagues,
  });

  final HomeState state;
  final int? managerPoints;
  final VoidCallback? onRetryLeagues;

  @override
  Widget build(BuildContext context) {
    final palette = HomeTheme.paletteOf(context);
    final section = state.leagues;
    final collection = section.data;
    final totalOfficial =
        collection == null
            ? null
            : collection.worldwide.length +
                collection.national.length +
                collection.unclassified.length;

    return Column(
      key: const Key('home_global_national_leagues'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                'GLOBAL & NATIONAL LEAGUES',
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
            if (totalOfficial != null) ...[
              const SizedBox(width: 8),
              Text(
                '$totalOfficial ${totalOfficial == 1 ? 'League' : 'Leagues'}',
                key: const Key('home_global_leagues_count'),
                style: HomeTypography.body(
                  fontSize: 10,
                  fontWeight: FontWeight.w600,
                  color: palette.brightEmerald,
                ),
              ),
            ],
          ],
        ),
        const SizedBox(height: 10),
        if (collection == null)
          _buildUnavailable(context, section)
        else
          _buildCollection(context, section, collection),
      ],
    );
  }

  Widget _buildUnavailable(
    BuildContext context,
    HomeSection<HomeLeagueCollection> section,
  ) {
    if (section.status == HomeSectionStatus.idle ||
        section.status == HomeSectionStatus.loading) {
      return const HomeStatusPanel(
        key: Key('home_global_leagues_loading'),
        isLoading: true,
        message: 'Loading global & national leagues…',
      );
    }
    if (section.status == HomeSectionStatus.empty) {
      return const HomeStatusPanel(
        key: Key('home_global_leagues_empty'),
        icon: Icons.public_off_rounded,
        message: 'No global or national leagues are available.',
      );
    }
    return HomeStatusPanel(
      key: const Key('home_global_leagues_error'),
      icon: Icons.cloud_off_rounded,
      message: section.error ?? 'Global and national leagues are unavailable.',
      onAction: onRetryLeagues,
    );
  }

  Widget _buildCollection(
    BuildContext context,
    HomeSection<HomeLeagueCollection> section,
    HomeLeagueCollection collection,
  ) {
    final palette = HomeTheme.paletteOf(context);
    final worldwide = collection.worldwide;
    final national = collection.national;
    final unclassified = collection.unclassified;
    final allEmpty =
        worldwide.isEmpty && national.isEmpty && unclassified.isEmpty;
    final hasWarning =
        section.refreshError != null ||
        section.isStale ||
        collection.failedPages.isNotEmpty;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (hasWarning) ...[
          HomeInlineNotice(
            key: const Key('home_global_leagues_notice'),
            message:
                collection.failedPages.isNotEmpty
                    ? 'Some league standings could not be loaded.'
                    : section.refreshError ?? 'League data may be out of date.',
            icon: Icons.cloud_off_rounded,
            color: palette.amber,
            actionLabel: onRetryLeagues == null ? null : 'Retry',
            onAction: onRetryLeagues,
          ),
          const SizedBox(height: 10),
        ],
        if (allEmpty)
          const HomeStatusPanel(
            key: Key('home_global_leagues_empty'),
            icon: Icons.public_off_rounded,
            message: 'No global or national leagues are available.',
          )
        else ...[
          _groupHeader(
            context,
            label: 'WORLDWIDE',
            count: worldwide.length,
            accent: palette.worldwideRank,
          ),
          const SizedBox(height: 8),
          if (worldwide.isEmpty)
            const _GroupEmpty(
              key: Key('home_worldwide_leagues_empty'),
              message: 'No worldwide leagues in your profile.',
            )
          else
            _groupList(
              key: const Key('home_worldwide_leagues'),
              leagues: worldwide,
              classification: LeagueClassification.worldwide,
            ),
          const SizedBox(height: 14),
          _groupHeader(
            context,
            label: 'NATIONAL',
            count: national.length,
            accent: palette.nationalRank,
          ),
          const SizedBox(height: 8),
          if (national.isEmpty)
            const _GroupEmpty(
              key: Key('home_national_leagues_empty'),
              message: 'No national leagues in your profile.',
            )
          else
            _groupList(
              key: const Key('home_national_leagues'),
              leagues: national,
              classification: LeagueClassification.national,
            ),
          if (unclassified.isNotEmpty) const SizedBox(height: 14),
          if (unclassified.isNotEmpty) ...[
            _groupHeader(
              context,
              label: 'OTHER OFFICIAL LEAGUES',
              count: unclassified.length,
              accent: palette.textMuted,
            ),
            const SizedBox(height: 6),
            Text(
              'Official classification metadata is unavailable for these '
              'leagues, so they are not labeled worldwide or national.',
              key: const Key('home_unclassified_leagues_note'),
              style: HomeTypography.body(
                fontSize: 9.5,
                color: palette.textMuted,
                height: 1.35,
              ),
            ),
            const SizedBox(height: 8),
            _groupList(
              key: const Key('home_unclassified_leagues'),
              leagues: unclassified,
              classification: LeagueClassification.officialUnclassified,
            ),
          ],
        ],
      ],
    );
  }

  Widget _groupHeader(
    BuildContext context, {
    required String label,
    required int count,
    required Color accent,
  }) {
    final palette = HomeTheme.paletteOf(context);
    return Row(
      children: [
        Container(
          width: 5,
          height: 5,
          decoration: BoxDecoration(color: accent, shape: BoxShape.circle),
        ),
        const SizedBox(width: 6),
        Expanded(
          child: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: HomeTypography.body(
              fontSize: 9.5,
              fontWeight: FontWeight.w800,
              letterSpacing: 1.0,
              color: accent,
            ),
          ),
        ),
        Text(
          '$count',
          style: HomeTypography.numeric(
            fontSize: 12,
            fontWeight: FontWeight.w700,
            color: palette.textMuted,
            height: 1,
          ),
        ),
      ],
    );
  }

  Widget _groupList({
    Key? key,
    required List<HomeLeagueMetadata> leagues,
    required LeagueClassification classification,
  }) {
    return Column(
      key: key,
      children: [
        for (var i = 0; i < leagues.length; i++) ...[
          if (i > 0) const SizedBox(height: 10),
          _GlobalLeagueCard(
            league: leagues[i],
            classification: classification,
            managerPoints: managerPoints,
          ),
        ],
      ],
    );
  }
}

class _GroupEmpty extends StatelessWidget {
  const _GroupEmpty({super.key, required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    final palette = HomeTheme.paletteOf(context);
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
      decoration: BoxDecoration(
        color: palette.glassSurface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: palette.hairline),
      ),
      child: Text(
        message,
        style: HomeTypography.body(fontSize: 11, color: palette.textMuted),
      ),
    );
  }
}

class _GlobalLeagueCard extends StatelessWidget {
  const _GlobalLeagueCard({
    required this.league,
    required this.classification,
    required this.managerPoints,
  });

  final HomeLeagueMetadata league;
  final LeagueClassification classification;
  final int? managerPoints;

  @override
  Widget build(BuildContext context) {
    final palette = HomeTheme.paletteOf(context);
    final isWorldwide = classification == LeagueClassification.worldwide;
    final isNational = classification == LeagueClassification.national;
    final name =
        league.name.trim().isEmpty ? 'League #${league.id}' : league.name;
    final isArabic = homeContainsArabic(name);
    final typeLabel =
        isWorldwide
            ? 'WORLDWIDE'
            : isNational
            ? 'NATIONAL'
            : 'OFFICIAL';
    final typeColor =
        isWorldwide
            ? palette.worldwideRank
            : isNational
            ? palette.brightEmerald
            : palette.textMuted;
    final accentColor =
        isWorldwide
            ? palette.worldwideRank
            : isNational
            ? palette.nationalRank
            : palette.textMuted;
    final rank = league.entryRank;
    final hasRank = rank != null && rank > 0;
    final rankText = hasRank ? homeFormatCompactNumber(rank) : '—';
    final percentile = league.entryPercentileRank;
    final percentileText =
        percentile != null && percentile > 0
            ? 'Top $percentile% Percentile'
            : 'Percentile unavailable';
    final movement = PrivateLeagueCalculator.movement(
      previousRank: league.entryLastRank,
      currentRank: rank,
    );
    final pointsText =
        managerPoints != null
            ? '${homeFormatPoints(managerPoints!)} pts'
            : 'Points unavailable';
    final gradient =
        isWorldwide
            ? palette.worldwideCardGradient
            : isNational
            ? palette.nationalCardGradient
            : palette.rankCardGradient;
    final borderColor =
        isWorldwide
            ? palette.primaryPurple.withValues(alpha: .38)
            : palette.border;
    final rankColor =
        isWorldwide
            ? palette.worldwideRank
            : isNational
            ? palette.nationalRank
            : palette.textPrimary;

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: league.id > 0 ? () => context.push('/league/${league.id}') : null,
      child: Container(
        key: Key('home_global_league_card_${league.id}'),
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(19),
          gradient: gradient,
          border: Border.all(color: borderColor),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(
                alpha:
                    Theme.of(context).brightness == Brightness.dark ? .14 : .07,
              ),
              blurRadius: 20,
              offset: const Offset(0, 8),
            ),
          ],
        ),
        child: Stack(
          children: [
            Positioned(
              right: 48,
              top: -62,
              child: IgnorePointer(
                child: Container(
                  width: 130,
                  height: 130,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: accentColor.withValues(alpha: .10),
                  ),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(13),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Container(
                    key: Key('home_global_league_mascot_${league.id}'),
                    width: 44,
                    height: 44,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(14),
                      gradient: LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: [
                          accentColor.withValues(alpha: .22),
                          palette.primaryPurple.withValues(alpha: .16),
                        ],
                      ),
                      border: Border.all(
                        color: accentColor.withValues(alpha: .30),
                      ),
                    ),
                    child: Icon(
                      isWorldwide
                          ? Icons.public_rounded
                          : isNational
                          ? Icons.flag_rounded
                          : Icons.workspace_premium_rounded,
                      size: 22,
                      color: accentColor,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Wrap(
                          spacing: 6,
                          runSpacing: 4,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            Text(
                              name,
                              key: Key('home_global_league_name_${league.id}'),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              textDirection:
                                  isArabic
                                      ? TextDirection.rtl
                                      : TextDirection.ltr,
                              style:
                                  isArabic
                                      ? HomeTypography.arabic(
                                        fontSize: 13,
                                        fontWeight: FontWeight.w700,
                                        color: palette.textPrimary,
                                        height: 1.25,
                                      )
                                      : HomeTypography.body(
                                        fontSize: 13,
                                        fontWeight: FontWeight.w800,
                                        color: palette.textPrimary,
                                        height: 1.25,
                                      ),
                            ),
                            Container(
                              key: Key('home_global_league_type_${league.id}'),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 6,
                                vertical: 3,
                              ),
                              decoration: BoxDecoration(
                                color: typeColor.withValues(alpha: .12),
                                borderRadius: BorderRadius.circular(6),
                                border: Border.all(
                                  color: typeColor.withValues(alpha: .32),
                                ),
                              ),
                              child: Text(
                                typeLabel,
                                maxLines: 1,
                                style: HomeTypography.body(
                                  fontSize: 8,
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: .6,
                                  color: typeColor,
                                  height: 1,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 5),
                        Text(
                          'YOUR RANK ${hasRank ? rankText : '—'} • '
                          '$percentileText',
                          key: Key('home_global_league_meta_${league.id}'),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: HomeTypography.body(
                            fontSize: 9,
                            fontWeight: FontWeight.w600,
                            color: palette.globalMetaText,
                            height: 1.3,
                          ),
                        ),
                        const SizedBox(height: 5),
                        Wrap(
                          spacing: 9,
                          runSpacing: 3,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            Text(
                              pointsText,
                              key: Key(
                                'home_global_league_points_${league.id}',
                              ),
                              style: HomeTypography.body(
                                fontSize: 10,
                                fontWeight: FontWeight.w700,
                                color: palette.globalPointsText,
                              ),
                            ),
                            if (movement != null)
                              Text(
                                homeFormatMovement(movement),
                                key: Key(
                                  'home_global_league_movement_${league.id}',
                                ),
                                style: HomeTypography.body(
                                  fontSize: 10,
                                  fontWeight: FontWeight.w700,
                                  color:
                                      movement > 0
                                          ? palette.brightEmerald
                                          : movement < 0
                                          ? palette.trendDown
                                          : palette.textMuted,
                                ),
                              ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  SizedBox(
                    width: 64,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          isWorldwide
                              ? 'WORLD RANK'
                              : isNational
                              ? 'NATIONAL RANK'
                              : 'YOUR RANK',
                          maxLines: 1,
                          style: HomeTypography.body(
                            fontSize: 7,
                            fontWeight: FontWeight.w800,
                            letterSpacing: .5,
                            color: palette.textMuted,
                          ),
                        ),
                        const SizedBox(height: 3),
                        FittedBox(
                          fit: BoxFit.scaleDown,
                          alignment: Alignment.centerRight,
                          child: Text(
                            rankText,
                            key: Key('home_global_league_rank_${league.id}'),
                            style: HomeTypography.numeric(
                              fontSize: 23,
                              fontWeight: FontWeight.w800,
                              color:
                                  hasRank
                                      ? rankColor
                                      : palette.textMuted.withValues(alpha: .7),
                              height: 1,
                            ),
                          ),
                        ),
                        const SizedBox(height: 5),
                        Transform.rotate(
                          angle: -0.12,
                          child: Container(
                            key: Key('home_global_league_emblem_${league.id}'),
                            width: 24,
                            height: 24,
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              borderRadius: const BorderRadius.only(
                                topLeft: Radius.circular(8),
                                topRight: Radius.circular(8),
                                bottomLeft: Radius.circular(8),
                                bottomRight: Radius.circular(3),
                              ),
                              color: accentColor.withValues(
                                alpha: hasRank ? .18 : .08,
                              ),
                              border: Border.all(
                                color: accentColor.withValues(
                                  alpha: hasRank ? .36 : .16,
                                ),
                              ),
                            ),
                            child: Icon(
                              isWorldwide
                                  ? Icons.emoji_events_rounded
                                  : Icons.military_tech_rounded,
                              size: 13,
                              color: accentColor.withValues(
                                alpha: hasRank ? 1 : .45,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
