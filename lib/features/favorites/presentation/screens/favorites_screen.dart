
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'package:nutrivision/core/di/injection_container.dart';

import 'package:nutrivision/core/routes/app_routes.dart';
import 'package:nutrivision/core/routes/bottom_navigation_handler.dart';

import 'package:nutrivision/core/theme/app_theme_colors.dart';

import 'package:nutrivision/core/widgets/app_back_button.dart';
import 'package:nutrivision/core/widgets/nutri_bottom_nav_bar.dart';
import 'package:nutrivision/core/widgets/nutri_state_views.dart';

import 'package:nutrivision/features/ai/presentation/screens/ai_recommendations_screen.dart';

import 'package:nutrivision/features/favorites/domain/entities/favorite_item_entity.dart';

import 'package:nutrivision/features/favorites/presentation/cubit/favorites_cubit.dart';
import 'package:nutrivision/features/favorites/presentation/cubit/favorites_state.dart';

import 'package:nutrivision/features/favorites/presentation/widgets/favorite_item_card.dart';
import 'package:nutrivision/features/favorites/presentation/widgets/favorites_tab_bar.dart';

import 'package:nutrivision/features/meal_history/view/meal_history_screen.dart';

import 'package:nutrivision/l10n/app_localizations.dart';

// ============================================================
// Favorites Screen.
// ============================================================

class FavoritesScreen extends StatelessWidget {
  final FavoriteType initialTab;

  const FavoritesScreen({
    super.key,
    this.initialTab = FavoriteType.food,
  });

  @override
  Widget build(BuildContext context) {
    return BlocProvider<FavoritesCubit>(
      create: (_) =>
      sl<FavoritesCubit>(
        param1: initialTab,
      )..loadFavorites(),

      child: const _FavoritesView(),
    );
  }
}

// ============================================================
// Favorites View.
// ============================================================

class _FavoritesView extends StatefulWidget {
  const _FavoritesView();

  @override
  State<_FavoritesView> createState() =>
      _FavoritesViewState();
}

class _FavoritesViewState extends State<_FavoritesView> {
  bool _isNavigating = false;

  // ==========================================================
  // Navigation protection.
  // ==========================================================

  bool _canNavigate() {
    return mounted &&
        !_isNavigating &&
        ModalRoute.of(context)?.isCurrent == true;
  }

  Future<void> _runNavigation(
      Future<void> Function() operation,
      ) async {
    if (!_canNavigate()) return;

    _isNavigating = true;

    try {
      FocusScope.of(context).unfocus();

      await operation();
    } finally {
      _isNavigating = false;
    }
  }

  // ==========================================================
  // Favorite item details.
  // ==========================================================


  Future<void> _navigateToDetails(
      FavoriteItemEntity item,
      ) async {
    if (!_canNavigate()) return;

    final cubit = context.read<FavoritesCubit>();

    if (cubit.isClosed ||
        cubit.isRemoving(item) ||
        cubit.state.isLoading) {
      return;
    }

    if (item.id.trim().isEmpty) {
      final isArabic =
          Localizations.localeOf(context).languageCode == 'ar';

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            isArabic
                ? 'هذا العنصر غير متاح.'
                : 'This item is unavailable.',
          ),
          behavior: SnackBarBehavior.floating,
        ),
      );

      return;
    }

    await _runNavigation(() async {
      switch (item.type) {
        case FavoriteType.food:
          await Navigator.of(context).pushNamed<void>(
            AppRoutes.foodDetails,
            arguments: FoodDetailsArgs(
              foodId: item.id,
              initialFood: item.hasFoodSnapshot
                  ? item.foodSnapshot
                  : null,
            ),
          );

          break;

        case FavoriteType.recipe:
          await Navigator.of(context).pushNamed<void>(
            AppRoutes.recipeDetails,
            arguments: RecipeDetailsArgs(
              recipeId: item.id,
              initialRecipe: item.hasRecipeSnapshot
                  ? item.recipeSnapshot
                  : null,
            ),
          );

          break;

        case FavoriteType.meal:
          await Navigator.of(context).pushNamed<void>(
            AppRoutes.mealDetails,
            arguments: MealDetailsArgs(
              mealId: item.id,
            ),
          );

          break;
      }
    });
  }


  // ==========================================================
  // Empty favorites navigation.
  // ==========================================================

  Future<void> _openEmptyTabDestination(
      FavoriteType tab,
      ) async {
    if (!_canNavigate()) return;

    await _runNavigation(() async {
      switch (tab) {
      // Browse and search foods.

        case FavoriteType.food:
          await Navigator.of(context).pushNamed<void>(
            AppRoutes.searchFood,
          );

          break;

      // Browse recipe recommendations.

        case FavoriteType.recipe:
          await Navigator.of(context).push<void>(
            MaterialPageRoute<void>(
              builder: (_) =>
              const AiRecommendationsScreen(),
            ),
          );

          break;

      // Browse actual recorded meals.

        case FavoriteType.meal:
          await Navigator.of(context).push<void>(
            MaterialPageRoute<void>(
              builder: (_) =>
              const MealHistoryScreen(),
            ),
          );

          break;
      }
    });
  }

  // ==========================================================
  // Remove favorite.
  // ==========================================================

  Future<void> _removeFavorite(
      FavoriteItemEntity item,
      ) async {
    if (!_canNavigate()) return;

    final cubit = context.read<FavoritesCubit>();

    if (cubit.isClosed ||
        cubit.isRemoving(item)) {
      return;
    }

    await cubit.removeFavorite(item);
  }

  // ==========================================================
  // Centralized bottom navigation.
  // ==========================================================

  void _handleNavTab(NutriNavTab tab) {
    if (!_canNavigate()) return;

    BottomNavigationHandler.onTabSelected(
      context,
      tab,
    );
  }

  // ==========================================================
  // UI.
  // ==========================================================

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);

    final bottomInset =
        MediaQuery.paddingOf(context).bottom;

    final showBottomNavigation =
    BottomNavigationHandler.canNavigate(
      context,
    );

    return Scaffold(
      backgroundColor: context.nutriBackground,

      body: SafeArea(
        bottom: false,

        child: Stack(
          children: [
            BlocConsumer<
                FavoritesCubit,
                FavoritesState>(
              // ----------------------------------------------
              // Removal errors.
              // ----------------------------------------------

              listenWhen: (previous, current) =>
              previous.errorMessage !=
                  current.errorMessage &&
                  current.errorMessage ==
                      'Failed to remove favorite.',

              listener: (context, state) {
                if (!context.mounted ||
                    ModalRoute.of(context)?.isCurrent !=
                        true) {
                  return;
                }

                ScaffoldMessenger.of(context)
                    .showSnackBar(
                  SnackBar(
                    content: Text(
                      l10n.failedToRemoveFavorite,
                    ),

                    behavior:
                    SnackBarBehavior.floating,
                  ),
                );
              },

              builder: (context, state) {
                final items =
                    state.visibleFavorites;

                return CustomScrollView(
                  slivers: [
                    // ========================================
                    // Header and tabs.
                    // ========================================

                    SliverPadding(
                      padding:
                      const EdgeInsets.fromLTRB(
                        20,
                        14,
                        20,
                        10,
                      ),

                      sliver: SliverToBoxAdapter(
                        child: Column(
                          crossAxisAlignment:
                          CrossAxisAlignment.start,

                          children: [
                            Row(
                              children: [
                                const AppBackButton(),

                                const SizedBox(
                                  width: 12,
                                ),

                                Expanded(
                                  child: Text(
                                    l10n.favorites,

                                    textAlign:
                                    TextAlign.start,

                                    style: TextStyle(
                                      fontSize: 24,

                                      fontWeight:
                                      FontWeight.w800,

                                      color: context
                                          .nutriTextPrimary,
                                    ),
                                  ),
                                ),
                              ],
                            ),

                            const SizedBox(
                              height: 14,
                            ),

                            FavoritesTabBar(
                              selectedTab:
                              state.selectedTab,

                              onTabSelected: (tab) {
                                if (!_canNavigate()) {
                                  return;
                                }

                                context
                                    .read<
                                    FavoritesCubit>()
                                    .selectTab(tab);
                              },
                            ),
                          ],
                        ),
                      ),
                    ),

                    // ========================================
                    // Loading state.
                    // ========================================

                    if (state.isLoading &&
                        state.allFavorites.isEmpty)
                      const SliverPadding(
                        padding:
                        EdgeInsets.symmetric(
                          horizontal: 20,
                        ),

                        sliver: SliverToBoxAdapter(
                          child: NutriLoadingState(),
                        ),
                      )

                    // ========================================
                    // Error state.
                    // ========================================

                    else if (
                    state.errorMessage != null &&
                        state.errorMessage !=
                            'Failed to remove favorite.')
                      SliverPadding(
                        padding:
                        const EdgeInsets.symmetric(
                          horizontal: 20,
                        ),

                        sliver: SliverToBoxAdapter(
                          child: NutriErrorState(
                            message:
                            l10n.failedToLoadFavorites,

                            onRetry: () {
                              if (!_canNavigate()) {
                                return;
                              }

                              context
                                  .read<
                                  FavoritesCubit>()
                                  .loadFavorites();
                            },
                          ),
                        ),
                      )

                    // ========================================
                    // Empty favorites state.
                    // ========================================

                    else if (items.isEmpty)
                        SliverPadding(
                          padding:
                          const EdgeInsets.symmetric(
                            horizontal: 20,
                          ),

                          sliver: SliverToBoxAdapter(
                            child: _EmptyFavoritesForTab(
                              tab: state.selectedTab,

                              onAction: () =>
                                  _openEmptyTabDestination(
                                    state.selectedTab,
                                  ),
                            ),
                          ),
                        )

                      // ========================================
                      // Favorite items.
                      // ========================================

                      else
                        SliverPadding(
                          padding:
                          const EdgeInsets.symmetric(
                            horizontal: 20,
                          ),

                          sliver: SliverList.separated(
                            itemCount: items.length,

                            separatorBuilder: (_, _) =>
                            const SizedBox(
                              height: 10,
                            ),

                            itemBuilder: (
                                context,
                                index,
                                ) {
                              final item = items[index];

                              return FavoriteItemCard(
                                key: ValueKey(
                                  '${item.type.name}:${item.id}',
                                ),

                                item: item,

                                onTap: () =>
                                    _navigateToDetails(
                                      item,
                                    ),

                                onRemove: () =>
                                    _removeFavorite(
                                      item,
                                    ),
                              );
                            },
                          ),
                        ),

                    // ========================================
                    // Bottom spacing.
                    // ========================================

                    SliverToBoxAdapter(
                      child: SizedBox(
                        height: showBottomNavigation
                            ? 108 + bottomInset
                            : 24 + bottomInset,
                      ),
                    ),
                  ],
                );
              },
            ),

            // ================================================
            // Centralized bottom navigation.
            // ================================================

            if (showBottomNavigation)
              Positioned(
                left: 20,
                right: 20,

                bottom: bottomInset + 16,

                child: NutriBottomNavBar(
                  activeTab: NutriNavTab.profile,

                  onTabSelected: _handleNavTab,
                ),
              ),
          ],
        ),
      ),
    );
  }
}

// ============================================================
// Empty favorites states.
// ============================================================

class _EmptyFavoritesForTab extends StatelessWidget {
  final FavoriteType tab;

  final VoidCallback onAction;

  const _EmptyFavoritesForTab({
    required this.tab,
    required this.onAction,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);

    switch (tab) {
      case FavoriteType.food:
        return NutriEmptyState(
          emoji: '🥗',

          title: l10n.noFavoriteFoods,

          message:
          l10n.noFavoriteFoodsMessage,

          actionLabel: l10n.searchFood,

          onAction: onAction,
        );

      case FavoriteType.recipe:
        return NutriEmptyState(
          emoji: '📖',

          title: l10n.noSavedRecipes,

          message:
          l10n.noSavedRecipesMessage,

          actionLabel: l10n.browseRecipe,

          onAction: onAction,
        );

      case FavoriteType.meal:
        return NutriEmptyState(
          emoji: '🍽',

          title: l10n.noFavoriteMeals,

          message:
          l10n.noFavoriteMealsMessage,

          actionLabel: l10n.viewMeal,

          onAction: onAction,
        );
    }
  }
}
