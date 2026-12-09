
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:nutrivision/core/di/injection_container.dart';
import 'package:nutrivision/core/routes/app_routes.dart';
import 'package:nutrivision/core/theme/app_theme_colors.dart';
import 'package:nutrivision/core/widgets/app_back_button.dart';
import 'package:nutrivision/core/widgets/nutri_bottom_nav_bar.dart';
import 'package:nutrivision/core/widgets/nutri_state_views.dart';
import 'package:nutrivision/features/favorites/domain/entities/favorite_item_entity.dart';
import 'package:nutrivision/features/favorites/presentation/cubit/favorites_cubit.dart';
import 'package:nutrivision/features/favorites/presentation/cubit/favorites_state.dart';
import 'package:nutrivision/features/favorites/presentation/widgets/favorite_item_card.dart';
import 'package:nutrivision/features/favorites/presentation/widgets/favorites_tab_bar.dart';
import 'package:nutrivision/l10n/app_localizations.dart';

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
      sl<FavoritesCubit>(param1: initialTab)
        ..loadFavorites(),
      child: const _FavoritesView(),
    );
  }
}

class _FavoritesView extends StatelessWidget {
  const _FavoritesView();


  void _navigateToDetails(
      BuildContext context,
      FavoriteItemEntity item,
      ) {
    switch (item.type) {
      case FavoriteType.food:
        Navigator.pushNamed(
          context,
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
        Navigator.pushNamed(
          context,
          AppRoutes.recipeDetails,
          arguments: RecipeDetailsArgs(
            recipeId: item.id,
          ),
        );
        break;

      case FavoriteType.meal:
        Navigator.pushNamed(
          context,
          AppRoutes.mealDetails,
          arguments: MealDetailsArgs(
            mealId: item.id,
          ),
        );
        break;
    }
  }


  void _handleNavTab(
      BuildContext context,
      NutriNavTab tab,
      ) {
    switch (tab) {
      case NutriNavTab.home:
        Navigator.popUntil(
          context,
              (route) => route.isFirst,
        );

      case NutriNavTab.meals:
        Navigator.pushNamed(
          context,
          AppRoutes.searchFood,
        );

      case NutriNavTab.ai:
        Navigator.pushNamed(
          context,
          AppRoutes.recipeDetails,
        );

      case NutriNavTab.progress:
      case NutriNavTab.profile:
        break;
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);

    final bottomInset =
        MediaQuery.paddingOf(context).bottom;

    return Scaffold(
      backgroundColor: context.nutriBackground,

      body: SafeArea(
        bottom: false,

        child: Stack(
          children: [
            BlocConsumer<FavoritesCubit, FavoritesState>(
              listenWhen: (previous, current) =>
              previous.errorMessage != current.errorMessage &&
                  current.errorMessage == 'Failed to remove favorite.',

              listener: (context, state) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text(l10n.failedToRemoveFavorite),
                    behavior: SnackBarBehavior.floating,
                  ),
                );
              },
              builder: (context, state) {
                final items = state.visibleFavorites;

                return CustomScrollView(
                  slivers: [
                    // Header and tabs.
                    SliverPadding(
                      padding: const EdgeInsets.fromLTRB(
                        20, 14, 20, 10,
                      ),

                      sliver: SliverToBoxAdapter(
                        child: Column(
                          crossAxisAlignment:
                          CrossAxisAlignment.start,

                          children: [
                            // Header with back button.
                            Row(
                              children: [
                                const AppBackButton(),

                                const SizedBox(width: 12),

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

                            const SizedBox(height: 14),

                            FavoritesTabBar(
                              selectedTab:
                              state.selectedTab,

                              onTabSelected: (tab) =>
                                  context
                                      .read<FavoritesCubit>()
                                      .selectTab(tab),
                            ),
                          ],
                        ),
                      ),
                    ),

                    // Loading state.
                    if (state.isLoading &&
                        state.allFavorites.isEmpty)
                      const SliverPadding(
                        padding: EdgeInsets.symmetric(
                          horizontal: 20,
                        ),

                        sliver: SliverToBoxAdapter(
                          child: NutriLoadingState(),
                        ),
                      )

                    // Error state.
                    else if (
                    state.errorMessage != null &&
                        state.errorMessage != 'Failed to remove favorite.'
                    )
                      SliverPadding(
                        padding:
                        const EdgeInsets.symmetric(
                          horizontal: 20,
                        ),

                        sliver: SliverToBoxAdapter(
                          child: NutriErrorState(
                            message:
                            l10n.failedToLoadFavorites,

                            onRetry: () => context
                                .read<FavoritesCubit>()
                                .loadFavorites(),
                          ),
                        ),
                      )

                    // Empty state.
                    else if (items.isEmpty)
                        SliverPadding(
                          padding:
                          const EdgeInsets.symmetric(
                            horizontal: 20,
                          ),

                          sliver: SliverToBoxAdapter(
                            child: _EmptyFavoritesForTab(
                              tab: state.selectedTab,
                            ),
                          ),
                        )

                      // Favorite items.
                      else
                        SliverPadding(
                          padding:
                          const EdgeInsets.symmetric(
                            horizontal: 20,
                          ),

                          sliver: SliverList.separated(
                            itemCount: items.length,

                            separatorBuilder: (_, _) =>
                            const SizedBox(height: 10),

                            itemBuilder: (context, index) {
                              final item = items[index];

                              return FavoriteItemCard(
                                item: item,

                                onTap: () =>
                                    _navigateToDetails(
                                      context,
                                      item,
                                    ),

                                onRemove: () => context
                                    .read<FavoritesCubit>()
                                    .removeFavorite(item),
                              );
                            },
                          ),
                        ),

                    // Prevent content from overlapping
                    // the floating navigation bar.
                    SliverToBoxAdapter(
                      child: SizedBox(
                        height: 108 + bottomInset,
                      ),
                    ),
                  ],
                );
              },
            ),

            // Bottom navigation.
            Positioned(
              left: 20,
              right: 20,
              bottom: bottomInset + 16,

              child: NutriBottomNavBar(
                activeTab: NutriNavTab.meals,

                onTabSelected: (tab) =>
                    _handleNavTab(context, tab),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _EmptyFavoritesForTab extends StatelessWidget {
  final FavoriteType tab;

  const _EmptyFavoritesForTab({
    required this.tab,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);

    switch (tab) {
      case FavoriteType.food:
        return NutriEmptyState(
          emoji: '🥗',
          title: l10n.noFavoriteFoods,
          message: l10n.noFavoriteFoodsMessage,
          actionLabel: l10n.searchFood,

          onAction: () => Navigator.pushNamed(
            context,
            AppRoutes.searchFood,
          ),
        );

      case FavoriteType.recipe:
        return NutriEmptyState(
          emoji: '📖',
          title: l10n.noSavedRecipes,
          message: l10n.noSavedRecipesMessage,
          actionLabel: l10n.browseRecipe,

          onAction: () => Navigator.pushNamed(
            context,
            AppRoutes.recipeDetails,
          ),
        );

      case FavoriteType.meal:
        return NutriEmptyState(
          emoji: '🍽',
          title: l10n.noFavoriteMeals,
          message: l10n.noFavoriteMealsMessage,
          actionLabel: l10n.viewMeal,

          onAction: () => Navigator.pushNamed(
            context,
            AppRoutes.mealDetails,
          ),
        );
    }
  }
}
