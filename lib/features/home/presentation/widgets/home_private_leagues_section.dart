import 'package:fantasy/features/home/data/models/home_league_metadata.dart';
import 'package:fantasy/features/home/domain/models/home_league_collection.dart';
import 'package:fantasy/features/home/domain/models/league_enrichment.dart';
import 'package:fantasy/features/home/presentation/cubit/home_state.dart';
import 'package:fantasy/features/home/presentation/theme/home_theme.dart';
import 'package:fantasy/features/home/presentation/widgets/home_section_panels.dart';
import 'package:fantasy/features/home/presentation/widgets/home_ui_helpers.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

/// Private Leagues horizontal carousel built from `HomeState.leagues`.
///
/// Every private-league metric beyond official metadata is rendered only when
/// verified by `LeagueEnrichment`; missing coverage is shown honestly as `—`.
class HomePrivateLeaguesSection extends StatelessWidget {
  const HomePrivateLeaguesSection({
    super.key,
    required this.state,
    this.onRetryLeagues,
  });

  final HomeState state;
  final VoidCallback? onRetryLeagues;

  static const double _cardWidth = 286;
  static const double _cardHeight = 244;

  @override
  Widget build(BuildContext context) {
    final palette = HomeTheme.paletteOf(context);
    final section = state.leagues;
    final collection = section.data;

    return Column(
      key: const Key('home_private_leagues'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                'MY PRIVATE LEAGUES',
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
            if (collection != null) ...[
              const SizedBox(width: 8),
              Container(
                key: const Key('home_private_leagues_count'),
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                decoration: BoxDecoration(
                  color: palette.primaryPurple.withValues(alpha: .18),
                  borderRadius: BorderRadius.circular(7),
                  border: Border.all(
                    color: palette.primaryPurple.withValues(alpha: .35),
                  ),
                ),
                child: Text(
                  '${collection.privateLeagues.length}',
                  style: HomeTypography.numeric(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: palette.textPrimary,
                    height: 1,
                  ),
                ),
              ),
              if (collection.privateLeagues.length > 1) ...[
                const SizedBox(width: 8),
                Text(
                  'Swipe →',
                  style: HomeTypography.body(
                    fontSize: 10,
                    fontWeight: FontWeight.w500,
                    color: palette.textMuted,
                  ),
                ),
              ],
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
        key: Key('home_private_leagues_loading'),
        isLoading: true,
        message: 'Loading private leagues…',
      );
    }
    if (section.status == HomeSectionStatus.empty) {
      return const HomeStatusPanel(
        key: Key('home_private_leagues_empty'),
        icon: Icons.groups_2_outlined,
        message: 'No private leagues yet.',
      );
    }
    return HomeStatusPanel(
      key: const Key('home_private_leagues_error'),
      icon: Icons.cloud_off_rounded,
      message: section.error ?? 'Private leagues are unavailable.',
      onAction: onRetryLeagues,
    );
  }

  Widget _buildCollection(
    BuildContext context,
    HomeSection<HomeLeagueCollection> section,
    HomeLeagueCollection collection,
  ) {
    final leagues = collection.privateLeagues;
    if (leagues.isEmpty) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (_hasSectionWarning(section, collection)) ...[
            _buildSectionNotice(context, section, collection),
            const SizedBox(height: 10),
          ],
          const HomeStatusPanel(
            key: Key('home_private_leagues_empty'),
            icon: Icons.groups_2_outlined,
            message: 'No private leagues yet.',
          ),
        ],
      );
    }

    final featuredId =
        collection.featuredCoverageComplete
            ? collection.featuredPrivateLeague?.leagueId
            : null;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (_hasSectionWarning(section, collection)) ...[
          _buildSectionNotice(context, section, collection),
          const SizedBox(height: 10),
        ],
        LayoutBuilder(
          builder: (context, constraints) {
            final width =
                constraints.maxWidth < _cardWidth
                    ? constraints.maxWidth
                    : _cardWidth;
            return SizedBox(
              height: _cardHeight,
              child: ListView.separated(
                key: const Key('home_private_leagues_carousel'),
                scrollDirection: Axis.horizontal,
                clipBehavior: Clip.none,
                padding: const EdgeInsets.only(bottom: 4),
                itemCount: leagues.length,
                separatorBuilder: (_, _) => const SizedBox(width: 14),
                itemBuilder: (context, index) {
                  final league = leagues[index];
                  return SizedBox(
                    width: width,
                    child: _PrivateLeagueCard(
                      league: league,
                      enrichment: collection.enrichmentFor(league.id),
                      isFeatured: featuredId != null && featuredId == league.id,
                    ),
                  );
                },
              ),
            );
          },
        ),
      ],
    );
  }

  bool _hasSectionWarning(
    HomeSection<HomeLeagueCollection> section,
    HomeLeagueCollection collection,
  ) {
    return section.refreshError != null ||
        section.isStale ||
        collection.failedPages.isNotEmpty ||
        collection.stalePages.isNotEmpty ||
        collection.incompleteLeagueIds.isNotEmpty;
  }

  Widget _buildSectionNotice(
    BuildContext context,
    HomeSection<HomeLeagueCollection> section,
    HomeLeagueCollection collection,
  ) {
    final palette = HomeTheme.paletteOf(context);
    final hasRetryableFailure =
        collection.failedPages.isNotEmpty ||
        (section.isStale && section.refreshError != null);
    final message =
        collection.failedPages.isNotEmpty
            ? 'Some private league standings could not be loaded.'
            : collection.stalePages.isNotEmpty
            ? 'Showing previously verified standings for some leagues.'
            : collection.incompleteLeagueIds.isNotEmpty
            ? 'Some private league standings are incomplete.'
            : section.refreshError ?? 'Private league data may be out of date.';

    return HomeInlineNotice(
      key: const Key('home_private_leagues_notice'),
      message: message,
      icon:
          hasRetryableFailure
              ? Icons.cloud_off_rounded
              : Icons.info_outline_rounded,
      color: hasRetryableFailure ? palette.amber : palette.textMuted,
      actionLabel:
          hasRetryableFailure && onRetryLeagues != null ? 'Retry' : null,
      onAction: hasRetryableFailure ? onRetryLeagues : null,
    );
  }
}

class _PrivateLeagueCard extends StatelessWidget {
  const _PrivateLeagueCard({
    required this.league,
    required this.enrichment,
    required this.isFeatured,
  });

  final HomeLeagueMetadata league;
  final LeagueEnrichment? enrichment;
  final bool isFeatured;

  @override
  Widget build(BuildContext context) {
    // The card always sits on the approved dark scrim so legibility is stable
    // in both Light and Dark themes.
    final palette = homeOverlayPalette;
    final enrichment = this.enrichment;
    final name =
        league.name.trim().isEmpty ? 'League #${league.id}' : league.name;
    final isArabic = homeContainsArabic(name);
    final verifiedMembers =
        enrichment?.verifiedMemberCount ?? league.verifiedMemberCount;
    final userRank = enrichment?.userRank;
    final hasRank = userRank != null && userRank > 0;
    final userPoints = enrichment?.userTotalPoints;
    final movement = enrichment?.movement;
    final gap = enrichment?.gapToNextPoints;
    final nextRank = enrichment?.nextHigherRank;
    final leaderName =
        (enrichment?.leaderTeamName?.trim().isNotEmpty ?? false)
            ? enrichment!.leaderTeamName!.trim()
            : (enrichment?.leaderManagerName?.trim().isNotEmpty ?? false)
            ? enrichment!.leaderManagerName!.trim()
            : null;
    final leaderPoints = enrichment?.leaderPoints;
    final isPartial = enrichment?.isPartial ?? false;
    final isProvisional = enrichment?.isProvisional ?? false;

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: league.id > 0 ? () => context.push('/league/${league.id}') : null,
      child: Container(
        key: Key('home_private_league_card_${league.id}'),
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
            color:
                isFeatured
                    ? palette.primaryPurple.withValues(alpha: .75)
                    : palette.onImageText.withValues(alpha: .10),
            width: isFeatured ? 1.4 : 1,
          ),
          boxShadow: [
            BoxShadow(
              color:
                  isFeatured
                      ? palette.primaryPurple.withValues(alpha: .35)
                      : Colors.black.withValues(alpha: .42),
              blurRadius: isFeatured ? 24 : 18,
              offset: const Offset(0, 8),
            ),
          ],
        ),
        child: Stack(
          fit: StackFit.expand,
          children: [
            DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [
                    palette.primaryPurple.withValues(
                      alpha: isFeatured ? .95 : .75,
                    ),
                    palette.deepPurple.withValues(alpha: .85),
                    const Color(0xFF174451),
                    palette.deepSurface,
                  ],
                ),
              ),
            ),
            Positioned(
              right: -26,
              bottom: 30,
              child: Icon(
                Icons.groups_2_rounded,
                size: 148,
                color: palette.onImageText.withValues(alpha: .06),
              ),
            ),
            Positioned(
              left: -30,
              top: -34,
              child: Container(
                width: 120,
                height: 120,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: palette.primaryPurple.withValues(alpha: .22),
                ),
              ),
            ),
            DecoratedBox(
              decoration: BoxDecoration(gradient: palette.privateScrimGradient),
            ),
            Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Wrap(
                          spacing: 5,
                          runSpacing: 4,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 7,
                                vertical: 3,
                              ),
                              decoration: BoxDecoration(
                                color: palette.primaryPurple.withValues(
                                  alpha: .88,
                                ),
                                borderRadius: BorderRadius.circular(6),
                                border: Border.all(
                                  color: palette.onImageText.withValues(
                                    alpha: .20,
                                  ),
                                ),
                              ),
                              child: Text(
                                'PRIVATE LEAGUE',
                                maxLines: 1,
                                style: HomeTypography.body(
                                  fontSize: 8,
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: .6,
                                  color: palette.onImageText,
                                ),
                              ),
                            ),
                            if (isFeatured)
                              Container(
                                key: Key(
                                  'home_private_league_featured_${league.id}',
                                ),
                                width: 18,
                                height: 18,
                                alignment: Alignment.center,
                                decoration: BoxDecoration(
                                  color: palette.amber.withValues(alpha: .18),
                                  borderRadius: BorderRadius.circular(6),
                                  border: Border.all(
                                    color: palette.amber.withValues(alpha: .55),
                                  ),
                                ),
                                child: Icon(
                                  Icons.star_rounded,
                                  size: 12,
                                  color: palette.amber,
                                  semanticLabel: 'Featured league',
                                ),
                              ),
                            if (isPartial)
                              _CardFlag(
                                key: Key(
                                  'home_private_league_partial_${league.id}',
                                ),
                                label: 'PARTIAL',
                                color: palette.amber,
                              ),
                            if (isProvisional)
                              _CardFlag(
                                key: Key(
                                  'home_private_league_provisional_${league.id}',
                                ),
                                label: 'PROVISIONAL',
                                color: palette.amber,
                              ),
                          ],
                        ),
                      ),
                      if (verifiedMembers != null) ...[
                        const SizedBox(width: 6),
                        ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 96),
                          child: Text(
                            '$verifiedMembers teams',
                            key: Key(
                              'home_private_league_members_${league.id}',
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: HomeTypography.body(
                              fontSize: 9.5,
                              fontWeight: FontWeight.w600,
                              color: palette.onImageText.withValues(alpha: .86),
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(
                    name,
                    key: Key('home_private_league_name_${league.id}'),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    textDirection:
                        isArabic ? TextDirection.rtl : TextDirection.ltr,
                    textAlign: isArabic ? TextAlign.right : TextAlign.left,
                    style:
                        isArabic
                            ? HomeTypography.arabic(
                              fontSize: 15,
                              fontWeight: FontWeight.w700,
                              color: palette.onImageText,
                              height: 1.2,
                            )
                            : HomeTypography.body(
                              fontSize: 15,
                              fontWeight: FontWeight.w700,
                              color: palette.onImageText,
                              height: 1.2,
                            ),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'YOUR POSITION',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: HomeTypography.body(
                                fontSize: 8,
                                fontWeight: FontWeight.w700,
                                letterSpacing: .5,
                                color: palette.onImageText.withValues(
                                  alpha: .62,
                                ),
                              ),
                            ),
                            const SizedBox(height: 2),
                            FittedBox(
                              fit: BoxFit.scaleDown,
                              alignment: Alignment.centerLeft,
                              child: Text(
                                hasRank
                                    ? homeFormatCompactNumber(userRank)
                                    : '—',
                                key: Key(
                                  'home_private_league_rank_${league.id}',
                                ),
                                style: HomeTypography.numeric(
                                  fontSize: 30,
                                  fontWeight: FontWeight.w800,
                                  color:
                                      hasRank
                                          ? palette.onImageText
                                          : palette.onImageText.withValues(
                                            alpha: .55,
                                          ),
                                  height: 1,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            Text(
                              'YOUR POINTS',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: HomeTypography.body(
                                fontSize: 8,
                                fontWeight: FontWeight.w700,
                                letterSpacing: .5,
                                color: palette.onImageText.withValues(
                                  alpha: .62,
                                ),
                              ),
                            ),
                            const SizedBox(height: 2),
                            FittedBox(
                              fit: BoxFit.scaleDown,
                              alignment: Alignment.centerRight,
                              child: Text(
                                userPoints != null
                                    ? '${homeFormatPoints(userPoints)} pts'
                                    : '—',
                                key: Key(
                                  'home_private_league_points_${league.id}',
                                ),
                                style: HomeTypography.numeric(
                                  fontSize: 20,
                                  fontWeight: FontWeight.w700,
                                  color: palette.onImageText,
                                  height: 1,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 7,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.black.withValues(alpha: .28),
                      borderRadius: BorderRadius.circular(11),
                      border: Border.all(
                        color: palette.onImageText.withValues(alpha: .10),
                      ),
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'MOVEMENT',
                                maxLines: 1,
                                style: HomeTypography.body(
                                  fontSize: 7.5,
                                  fontWeight: FontWeight.w600,
                                  letterSpacing: .4,
                                  color: palette.onImageText.withValues(
                                    alpha: .58,
                                  ),
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                movement != null
                                    ? homeFormatMovement(movement)
                                    : '—',
                                key: Key(
                                  'home_private_league_movement_${league.id}',
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: HomeTypography.body(
                                  fontSize: 10,
                                  fontWeight: FontWeight.w700,
                                  color:
                                      movement == null
                                          ? palette.onImageText.withValues(
                                            alpha: .55,
                                          )
                                          : movement > 0
                                          ? palette.brightEmerald
                                          : movement < 0
                                          ? palette.trendDown
                                          : palette.textMuted,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              Text(
                                'GAP TO NEXT',
                                maxLines: 1,
                                style: HomeTypography.body(
                                  fontSize: 7.5,
                                  fontWeight: FontWeight.w600,
                                  letterSpacing: .4,
                                  color: palette.onImageText.withValues(
                                    alpha: .58,
                                  ),
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                gap != null
                                    ? '${homeFormatPoints(gap)} pts'
                                        '${nextRank != null ? ' to #${homeFormatCompactNumber(nextRank)}' : ''}'
                                    : (hasRank && userRank == 1
                                        ? 'Top spot'
                                        : '—'),
                                key: Key(
                                  'home_private_league_gap_${league.id}',
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                textAlign: TextAlign.right,
                                style: HomeTypography.body(
                                  fontSize: 10,
                                  fontWeight: FontWeight.w700,
                                  color:
                                      gap != null
                                          ? palette.amber
                                          : palette.onImageText.withValues(
                                            alpha: .62,
                                          ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  const Spacer(),
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          leaderName != null
                              ? 'Leader: $leaderName'
                              : 'Leader not verified',
                          key: Key('home_private_league_leader_${league.id}'),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: HomeTypography.body(
                            fontSize: 9,
                            fontWeight: FontWeight.w500,
                            color: palette.onImageText.withValues(
                              alpha: leaderName != null ? .68 : .48,
                            ),
                          ),
                        ),
                      ),
                      if (leaderPoints != null) ...[
                        const SizedBox(width: 8),
                        Text(
                          '${homeFormatPoints(leaderPoints)} pts',
                          key: Key(
                            'home_private_league_leader_points_${league.id}',
                          ),
                          maxLines: 1,
                          style: HomeTypography.numeric(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: palette.onImageText.withValues(alpha: .92),
                          ),
                        ),
                      ],
                    ],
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

class _CardFlag extends StatelessWidget {
  const _CardFlag({super.key, required this.label, required this.color});

  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: color.withValues(alpha: .16),
        borderRadius: BorderRadius.circular(5),
        border: Border.all(color: color.withValues(alpha: .45)),
      ),
      child: Text(
        label,
        maxLines: 1,
        style: HomeTypography.body(
          fontSize: 7,
          fontWeight: FontWeight.w800,
          letterSpacing: .4,
          color: color,
        ),
      ),
    );
  }
}
