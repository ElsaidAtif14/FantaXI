import 'package:fantasy/features/bootstrap/data/models/bootstrap_model.dart';
import 'package:fantasy/features/manager/data/models/fantasy_manager_model.dart';
import 'package:fantasy/features/picks/data/models/gameweek_picks_model.dart';
import 'package:fantasy/features/picks/data/models/player_event_stats.dart';
import 'package:fantasy/features/picks/presentation/widgets/chip_dashboard.dart';
import 'package:fantasy/features/picks/presentation/widgets/formation_actions.dart';
import 'package:fantasy/features/picks/presentation/widgets/manager_summary_cards.dart';
import 'package:fantasy/features/picks/presentation/widgets/pitch_view.dart';
import 'package:fantasy/features/picks/presentation/widgets/squad_empty_state.dart';
import 'package:fantasy/features/picks/presentation/widgets/squad_header.dart';
import 'package:flutter/material.dart';

class SquadContentView extends StatelessWidget {
  const SquadContentView({
    super.key,
    required this.controller,
    required this.gameweek,
    required this.manager,
    required this.bootstrap,
    required this.picks,
    required this.playerStats,
    required this.currentGameweek,
    required this.onPreviousGameweek,
    required this.onNextGameweek,
  });

  final ScrollController controller;
  final int gameweek;
  final FantasyManagerModel manager;
  final BootstrapModel bootstrap;
  final GameWeekPicksModel? picks;
  final Map<int, PlayerEventStats> playerStats;
  final int? currentGameweek;
  final VoidCallback onPreviousGameweek;
  final VoidCallback onNextGameweek;

  @override
  Widget build(BuildContext context) {
    final startingXI = picks?.startingXI ?? const <TeamPick>[];
    final formation = _StartingFormation.fromPicks(startingXI);

    return CustomScrollView(
      controller: controller,
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      slivers: [
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 26),
          sliver: SliverList(
            delegate: SliverChildListDelegate([
              SquadHeader(
                manager: manager,
                gameweek: gameweek,
                canGoPrevious: gameweek > 1,
                canGoNext: gameweek < manager.currentEvent,
                onPrevious: onPreviousGameweek,
                onNext: onNextGameweek,
              ),
              const SizedBox(height: 8),
              ManagerSummaryCards(
                gameweek: gameweek,
                points: picks?.stats.points,
                overallTotal: picks?.stats.totalPoints,
              ),
              const SizedBox(height: 12),
              FormationActions(
                defenders: formation.defenders,
                midfielders: formation.midfielders,
                forwards: formation.forwards,
                played: null,
                startingCount: startingXI.length,
              ),
              const SizedBox(height: 8),
              _SquadPitch(
                picks: picks,
                bootstrap: bootstrap,
                playerStats: playerStats,
                gameweek: gameweek,
                currentGameweek: currentGameweek,
              ),
              const SizedBox(height: 12),
              ChipDashboard(picks: picks),
              const SizedBox(height: 40),
            ]),
          ),
        ),
      ],
    );
  }
}

class _SquadPitch extends StatelessWidget {
  const _SquadPitch({
    required this.picks,
    required this.bootstrap,
    required this.playerStats,
    required this.gameweek,
    required this.currentGameweek,
  });

  final GameWeekPicksModel? picks;
  final BootstrapModel bootstrap;
  final Map<int, PlayerEventStats> playerStats;
  final int gameweek;
  final int? currentGameweek;

  @override
  Widget build(BuildContext context) {
    if (picks == null) {
      return const SquadEmptyState(
        message: 'Squad data is unavailable for this gameweek.',
      );
    }
    if (picks!.picks.isEmpty) return const SquadEmptyState();
    return PitchView(
      picksModel: picks!,
      bootstrap: bootstrap,
      playerStats: playerStats,
      gameweek: gameweek,
      currentGameweek: currentGameweek,
    );
  }
}

class _StartingFormation {
  const _StartingFormation({
    required this.defenders,
    required this.midfielders,
    required this.forwards,
  });

  final int defenders;
  final int midfielders;
  final int forwards;

  factory _StartingFormation.fromPicks(List<TeamPick> picks) =>
      _StartingFormation(
        defenders: picks.where((pick) => pick.elementType == 2).length,
        midfielders: picks.where((pick) => pick.elementType == 3).length,
        forwards: picks.where((pick) => pick.elementType == 4).length,
      );
}
