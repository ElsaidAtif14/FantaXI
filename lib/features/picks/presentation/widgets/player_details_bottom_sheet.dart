import 'package:fantasy/core/theme/app_theme_colors.dart';
import 'package:flutter/material.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:fantasy/features/bootstrap/data/models/player_model.dart';
import 'package:fantasy/features/bootstrap/data/models/bootstrap_model.dart';
import 'package:fantasy/features/picks/data/models/gameweek_picks_model.dart';
import 'package:fantasy/features/picks/data/models/player_event_stats.dart';

class PlayerDetailsBottomSheet extends StatelessWidget {
  final PlayerModel player;
  final TeamPick pick;
  final BootstrapModel? bootstrap;
  final PlayerEventStats? eventStats;
  final int gameweek;
  final bool isCurrentGameweek;

  const PlayerDetailsBottomSheet({
    super.key,
    required this.player,
    required this.pick,
    this.bootstrap,
    required this.eventStats,
    required this.gameweek,
    required this.isCurrentGameweek,
  });

  @override
  Widget build(BuildContext context) {
    final basePoints =
        eventStats?.totalPoints ?? (isCurrentGameweek ? player.eventPoints : 0);
    final points = basePoints * (pick.isOnBench ? 1 : pick.multiplier);
    final pointsLabel = points == 0 ? '—' : '$points';
    final displayedStats = eventStats;
    final statsTitle =
        displayedStats == null ? 'SEASON STATS' : 'GW$gameweek PERFORMANCE';

    final teamName = bootstrap?.getTeam(player.team)?.name ?? 'Unknown Club';

    return Container(
      decoration: BoxDecoration(
        gradient: context.appColors.cardGradient,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        border: Border(top: BorderSide(color: context.appColors.outline)),
      ),
      child: SafeArea(
        top: false,
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 14, 20, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  _buildPlayerImage(context, player.imageUrls),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          player.webName,
                          style: TextStyle(
                            color: context.appColors.textPrimary,
                            fontSize: 20,
                            fontWeight: FontWeight.w800,
                          ),
                          overflow: TextOverflow.ellipsis,
                        ),
                        const SizedBox(height: 5),
                        Text(
                          '${player.positionName}  ·  $teamName',
                          style: TextStyle(
                            color: context.appColors.electricBlue,
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                          overflow: TextOverflow.ellipsis,
                        ),
                        const SizedBox(height: 5),
                        Text(
                          player.formattedPrice,
                          style: TextStyle(
                            color: context.appColors.textSecondary,
                            fontSize: 12,
                          ),
                        ),
                        const SizedBox(height: 8),
                        _buildAvailability(context),
                      ],
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 9,
                    ),
                    decoration: BoxDecoration(
                      color: context.appColors.primary.withOpacity(0.15),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: context.appColors.primary.withOpacity(0.42),
                      ),
                    ),
                    child: Column(
                      children: [
                        Text(
                          'GW$gameweek PTS',
                          style: TextStyle(
                            color: context.appColors.textSecondary,
                            fontSize: 9,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        Text(
                          pointsLabel,
                          style: TextStyle(
                            color: context.appColors.primaryLight,
                            fontSize: 24,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 22),
              Text(
                'SEASON SNAPSHOT',
                style: TextStyle(
                  color: context.appColors.textMuted,
                  fontSize: 10,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 0.8,
                ),
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: _buildMetric(
                      context,
                      'TOTAL POINTS',
                      _statValue(player.totalPoints),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _buildMetric(
                      context,
                      'FORM',
                      player.form == 0 ? '—' : player.form.toStringAsFixed(1),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: _buildMetric(
                      context,
                      'OWNERSHIP',
                      '${player.selectedByPercent}%',
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _buildMetric(
                      context,
                      'PRICE',
                      player.formattedPrice,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 22),
              Text(
                statsTitle,
                style: TextStyle(
                  color: context.appColors.textMuted,
                  fontSize: 10,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 0.8,
                ),
              ),
              const SizedBox(height: 8),
              _buildStatRow(
                context,
                'Minutes played',
                _statValue(displayedStats?.minutes ?? player.minutes),
              ),
              _buildStatRow(
                context,
                'Goals scored',
                _statValue(displayedStats?.goalsScored ?? player.goalsScored),
              ),
              _buildStatRow(
                context,
                'Assists',
                _statValue(displayedStats?.assists ?? player.assists),
              ),
              _buildStatRow(
                context,
                'Clean sheets',
                _statValue(displayedStats?.cleanSheets ?? player.cleanSheets),
              ),
              _buildStatRow(
                context,
                'Bonus points',
                _statValue(displayedStats?.bonus ?? player.bonus),
              ),
              const SizedBox(height: 14),
              SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  onPressed: () => Navigator.pop(context),
                  icon: const Icon(Icons.close_rounded, size: 18),
                  label: const Text('Close'),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: context.appColors.textSecondary,
                    minimumSize: const Size.fromHeight(48),
                    side: BorderSide(color: context.appColors.outline),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  String _statValue(num? value) =>
      value == null || value == 0 ? '—' : value.toString();

  Widget _buildAvailability(BuildContext context) {
    final (label, color) = switch (player.status) {
      'a' => ('Available', context.appColors.lineupMint),
      'd' => ('Doubtful', context.appColors.lineupLavender),
      'i' => ('Injured', context.appColors.rankDown),
      's' => ('Suspended', context.appColors.rankDown),
      'u' => ('Unavailable', context.appColors.rankDown),
      'n' => ('Not in squad', context.appColors.textMuted),
      _ => ('Status unknown', context.appColors.textMuted),
    };

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
          decoration: BoxDecoration(
            color: color.withValues(alpha: .14),
            borderRadius: BorderRadius.circular(999),
            border: Border.all(color: color.withValues(alpha: .4)),
          ),
          child: Text(
            label,
            style: TextStyle(
              color: color,
              fontSize: 10,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
        if (player.news.trim().isNotEmpty) ...[
          const SizedBox(height: 5),
          Text(
            player.news,
            maxLines: 3,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: context.appColors.textSecondary,
              fontSize: 11,
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildMetric(BuildContext context, String label, String value) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
      decoration: BoxDecoration(
        color: context.appColors.surface.withOpacity(0.72),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: context.appColors.outline),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: TextStyle(
              color: context.appColors.textMuted,
              fontSize: 9,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 5),
          Text(
            value,
            style: TextStyle(
              color: context.appColors.textPrimary,
              fontSize: 16,
              fontWeight: FontWeight.w800,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStatRow(BuildContext context, String label, String value) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            label,
            style: TextStyle(
              color: context.appColors.textSecondary,
              fontSize: 14,
            ),
          ),
          Text(
            value,
            style: TextStyle(
              color: context.appColors.textPrimary,
              fontSize: 14,
              fontWeight: FontWeight.bold,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPlayerImage(
    BuildContext context,
    List<String> urls, [
    int index = 0,
  ]) {
    if (index >= urls.length) {
      return const Icon(Icons.sports_soccer, size: 40, color: Colors.white54);
    }

    return CachedNetworkImage(
      imageUrl: urls[index],
      height: 80,
      width: 80,
      fit: BoxFit.contain,
      placeholder:
          (context, url) =>
              const Icon(Icons.sports_soccer, size: 40, color: Colors.white54),
      errorWidget:
          (context, url, error) => _buildPlayerImage(context, urls, index + 1),
    );
  }
}
