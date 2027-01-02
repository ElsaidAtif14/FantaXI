import 'package:fantasy/core/constants/app_constants.dart';
import 'package:fantasy/core/router/app_router.dart';
import 'package:fantasy/core/theme/app_theme_colors.dart';
import 'package:fantasy/core/theme/theme_cubit.dart';
import 'package:fantasy/features/home/presentation/cubit/home_cubit.dart';
import 'package:fantasy/features/home/presentation/cubit/home_state.dart';
import 'package:fantasy/features/home/presentation/theme/home_theme.dart';
import 'package:fantasy/features/home/presentation/widgets/home_captain_spotlight_section.dart';
import 'package:fantasy/features/home/presentation/widgets/home_feedback.dart';
import 'package:fantasy/features/home/presentation/widgets/home_gameweek_progress_section.dart';
import 'package:fantasy/features/home/presentation/widgets/home_global_national_leagues_section.dart';
import 'package:fantasy/features/home/presentation/widgets/home_hero_section.dart';
import 'package:fantasy/features/home/presentation/widgets/home_private_leagues_section.dart';
import 'package:fantasy/features/home/presentation/widgets/theme_mode_selector.dart';
import 'package:fantasy/features/manager/data/models/fantasy_manager_model.dart';
import 'package:fantasy/shared/cubit/dock_cubit.dart';
import 'package:fantasy/shared/widgets/app_navigation_dock.dart';
import 'package:fantasy/shared/widgets/custom_app_bar.dart';
import 'package:fantasy/shared/widgets/settings_button.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:skeletonizer/skeletonizer.dart';

class HomeBody extends StatefulWidget {
  const HomeBody({
    super.key,
    this.managerId,
    this.isEntryIdLoading = false,
    this.entryIdError,
  });

  final int? managerId;
  final bool isEntryIdLoading;
  final String? entryIdError;

  @override
  State<HomeBody> createState() => _HomeBodyState();
}

class _HomeBodyState extends State<HomeBody> {
  late final ScrollController _scrollController;
  bool _isCurrentRoute = false;

  @override
  void initState() {
    super.initState();
    _scrollController = ScrollController()..addListener(_handleScroll);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _isCurrentRoute = ModalRoute.of(context)?.isCurrent ?? true;
    if (_isCurrentRoute) context.read<DockCubit>().show();
  }

  void _handleScroll() {
    if (!_scrollController.hasClients || !_isCurrentRoute) return;
    context.read<DockCubit>().handleScroll(
      _scrollController.position.userScrollDirection,
    );
  }

  @override
  void dispose() {
    _scrollController
      ..removeListener(_handleScroll)
      ..dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<HomeCubit, HomeState>(
      builder: (context, state) {
        final palette = HomeTheme.paletteOf(context);
        final hasManagerId = widget.managerId != null && widget.managerId! > 0;
        final managerSection = state.manager;
        final manager = managerSection.data;
        final managerLoading =
            widget.isEntryIdLoading ||
            (hasManagerId &&
                manager == null &&
                (managerSection.status == HomeSectionStatus.idle ||
                    managerSection.status == HomeSectionStatus.loading));

        return Scaffold(
          extendBody: true,
          backgroundColor: palette.canvas,
          appBar: CustomAppBar(
            title: 'Home',
            action: SettingsButton(
              onTap: () => _showSettings(context, hasManagerId: hasManagerId),
            ),
          ),
          bottomNavigationBar: const AppNavigationDock(currentIndex: 0),
          body: DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  palette.canvas,
                  Color.lerp(palette.canvas, palette.deepSurface, .45)!,
                  palette.canvas,
                ],
              ),
            ),
            child: CustomScrollView(
              controller: _scrollController,
              slivers: [
                if (managerLoading)
                  SliverPadding(
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
                    sliver: SliverToBoxAdapter(
                      child: Skeletonizer(
                        enabled: true,
                        child: const IgnorePointer(
                          child: _HomeLoadingContent(),
                        ),
                      ),
                    ),
                  )
                else if (manager != null)
                  SliverPadding(
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
                    sliver: SliverList(
                      delegate: SliverChildListDelegate([
                        HomeHeroSection(
                          manager: manager,
                          gameweek: state.gameweek ?? manager.currentEvent,
                          eventPoints: _resolvedEventPoints(state, manager),
                          isLive: state.hasLiveFixtures,
                          isLiveKnown: state.fixtures.data != null,
                          isRefreshing:
                              state.isRefreshing || managerSection.isRefreshing,
                          isStale: managerSection.isStale,
                          refreshError:
                              managerSection.refreshError ?? state.refreshError,
                          onRefresh:
                              () => _retryOrRefresh(
                                context,
                                () => context.read<HomeCubit>().refreshAll(),
                              ),
                          onManagerTap:
                              () => _showSettings(
                                context,
                                hasManagerId: hasManagerId,
                              ),
                        ),
                        const SizedBox(height: 12),
                        HomeGameweekProgressSection(
                          state: state,
                          onRetryPicks:
                              () =>
                                  _retrySection(context, HomeSectionKind.picks),
                          onRetryStats:
                              () =>
                                  _retrySection(context, HomeSectionKind.stats),
                          onRetryFixtures:
                              () => _retrySection(
                                context,
                                HomeSectionKind.fixtures,
                              ),
                          onRetryBootstrap:
                              () => _retrySection(
                                context,
                                HomeSectionKind.bootstrap,
                              ),
                          onRetryManager:
                              () => _retrySection(
                                context,
                                HomeSectionKind.manager,
                              ),
                        ),
                        const SizedBox(height: 12),
                        HomeCaptainSpotlightSection(
                          state: state,
                          onRetryPicks:
                              () =>
                                  _retrySection(context, HomeSectionKind.picks),
                          onRetryStats:
                              () =>
                                  _retrySection(context, HomeSectionKind.stats),
                          onRetryBootstrap:
                              () => _retrySection(
                                context,
                                HomeSectionKind.bootstrap,
                              ),
                          onRetryManager:
                              () => _retrySection(
                                context,
                                HomeSectionKind.manager,
                              ),
                        ),
                        const SizedBox(height: 18),
                        HomePrivateLeaguesSection(
                          state: state,
                          onRetryLeagues:
                              () => _retrySection(
                                context,
                                HomeSectionKind.leagues,
                              ),
                        ),
                        const SizedBox(height: 18),
                        HomeGlobalNationalLeaguesSection(
                          state: state,
                          managerPoints: manager.totalPoints,
                          onRetryLeagues:
                              () => _retrySection(
                                context,
                                HomeSectionKind.leagues,
                              ),
                        ),
                        const SizedBox(height: 40),
                      ]),
                    ),
                  )
                else if (widget.entryIdError != null)
                  SliverFillRemaining(
                    hasScrollBody: false,
                    child: HomeFeedback(
                      icon: Icons.storage_rounded,
                      title: 'Could not read your manager ID',
                      message: widget.entryIdError!,
                      actionLabel: 'Open setup',
                      onAction:
                          () => _showSettings(context, hasManagerId: false),
                    ),
                  )
                else if (managerSection.status == HomeSectionStatus.error)
                  SliverFillRemaining(
                    hasScrollBody: false,
                    child: HomeFeedback(
                      icon: Icons.cloud_off_rounded,
                      title: 'Could not load your manager',
                      message:
                          managerSection.error ??
                          'Manager data is unavailable.',
                      actionLabel: 'Try again',
                      onAction:
                          hasManagerId
                              ? () => _retrySection(
                                context,
                                HomeSectionKind.manager,
                              )
                              : null,
                      secondaryActionLabel: 'Change Manager ID',
                      onSecondaryAction:
                          () => _showSettings(
                            context,
                            hasManagerId: hasManagerId,
                          ),
                    ),
                  )
                else if (widget.managerId == null || widget.managerId! <= 0)
                  SliverFillRemaining(
                    hasScrollBody: false,
                    child: HomeFeedback(
                      icon: Icons.person_add_alt_1_rounded,
                      title: 'Add your manager ID',
                      message:
                          'Connect your FPL team to see your points, rank, and leagues.',
                      actionLabel: 'Set Manager ID',
                      onAction:
                          () => _showSettings(context, hasManagerId: false),
                    ),
                  )
                else
                  SliverFillRemaining(
                    hasScrollBody: false,
                    child: Center(
                      child: CircularProgressIndicator(
                        color: palette.primaryPurple,
                        strokeWidth: 2,
                      ),
                    ),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }

  int _resolvedEventPoints(HomeState state, FantasyManagerModel manager) {
    final picks = state.picks.data;
    final gameweek = state.gameweek;
    if (picks != null && gameweek != null && picks.stats.event == gameweek) {
      return picks.stats.points;
    }
    return manager.eventPoints;
  }

  void _retryOrRefresh(BuildContext context, VoidCallback action) {
    action();
  }

  void _retrySection(BuildContext context, HomeSectionKind section) {
    // Errors are handled by HomeCubit and surfaced inside the owning section.
    context.read<HomeCubit>().retry(section);
  }

  void _showSettings(BuildContext context, {required bool hasManagerId}) {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.transparent,
      elevation: 0,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder:
          (sheetContext) => BlocBuilder<ThemeCubit, ThemeMode>(
            builder:
                (sheetContext, themeMode) => SizedBox(
                  width: double.infinity,
                  child: Material(
                    key: const Key('home_settings_sheet_surface'),
                    color: sheetContext.appColors.lineupSurface,
                    shape: const RoundedRectangleBorder(
                      borderRadius: BorderRadius.vertical(
                        top: Radius.circular(24),
                      ),
                    ),
                    clipBehavior: Clip.antiAlias,
                    child: SafeArea(
                      top: false,
                      child: SingleChildScrollView(
                        key: const Key('home_settings_sheet_scroll'),
                        padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            ThemeModeSelector(
                              selectedMode: themeMode,
                              onChanged: (mode) {
                                sheetContext.read<ThemeCubit>().setThemeMode(
                                  mode,
                                );
                              },
                            ),
                            const SizedBox(height: 16),
                            Divider(color: sheetContext.appColors.outline),
                            ListTile(
                              key: const Key('home_settings_change_manager'),
                              contentPadding: EdgeInsets.zero,
                              leading: Icon(
                                Icons.person_outline_rounded,
                                color: sheetContext.appColors.lineupLavender,
                              ),
                              title: Text(
                                hasManagerId
                                    ? 'Change Manager ID'
                                    : 'Set Manager ID',
                                style: TextStyle(
                                  color: sheetContext.appColors.lineupText,
                                ),
                              ),
                              subtitle: Text(
                                hasManagerId
                                    ? 'Sign out of this manager and enter another ID'
                                    : 'Connect your FPL manager ID',
                                style: TextStyle(
                                  color:
                                      sheetContext
                                          .appColors
                                          .lineupTextSecondary,
                                  fontSize: 12,
                                ),
                              ),
                              onTap: () async {
                                Navigator.of(sheetContext).pop();

                                final prefs =
                                    await SharedPreferences.getInstance();
                                await prefs.remove(AppConstants.entryIdKey);

                                if (context.mounted) {
                                  context.go(AppRouter.onboarding);
                                }
                              },
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
          ),
    );
  }
}

class _HomeLoadingContent extends StatelessWidget {
  const _HomeLoadingContent();

  @override
  Widget build(BuildContext context) {
    final palette = HomeTheme.paletteOf(context);
    Widget block(double height, Key key) => Container(
      key: key,
      height: height,
      decoration: BoxDecoration(
        color: palette.cardSurface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: palette.hairline),
      ),
    );

    return Column(
      children: [
        block(300, const Key('home_loading_hero')),
        const SizedBox(height: 12),
        block(176, const Key('home_loading_progress')),
        const SizedBox(height: 12),
        block(96, const Key('home_loading_captain')),
        const SizedBox(height: 18),
        block(238, const Key('home_loading_private_leagues')),
        const SizedBox(height: 18),
        block(190, const Key('home_loading_global_leagues')),
      ],
    );
  }
}
