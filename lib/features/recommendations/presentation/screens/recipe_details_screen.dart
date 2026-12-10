import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:intl/intl.dart' show NumberFormat;
import 'package:nutrivision/core/constants/app_colors.dart';
import 'package:nutrivision/core/di/injection_container.dart';
import 'package:nutrivision/core/routes/app_routes.dart';
import 'package:nutrivision/core/theme/app_theme_colors.dart';
import 'package:nutrivision/core/widgets/app_back_button.dart';
import 'package:nutrivision/core/widgets/macro_stat_tile.dart';
import 'package:nutrivision/core/widgets/nutri_buttons.dart';
import 'package:nutrivision/core/widgets/nutri_card.dart';
import 'package:nutrivision/core/widgets/nutri_state_views.dart';
import 'package:nutrivision/features/favorites/domain/entities/favorite_item_entity.dart';
import 'package:nutrivision/features/recommendations/presentation/cubit/recipe_details_cubit.dart';
import 'package:nutrivision/features/recommendations/presentation/cubit/recipe_details_state.dart';
import 'package:nutrivision/l10n/app_localizations.dart';
import 'package:nutrivision/features/recommendations/presentation/localization/recipe_localization.dart';
class RecipeDetailsScreen extends StatelessWidget {
  final String recipeId;

  const RecipeDetailsScreen({
    super.key,
    this.recipeId = 'recipe_lemon_herb_chicken_bowl',
  });

  @override
  Widget build(BuildContext context) {
    return BlocProvider<RecipeDetailsCubit>(
      create: (_) =>
      sl<RecipeDetailsCubit>()..loadRecipe(recipeId),
      child: _RecipeDetailsView(recipeId: recipeId),
    );
  }
}

class _RecipeDetailsView extends StatelessWidget {
  final String recipeId;

  const _RecipeDetailsView({
    required this.recipeId,
  });




  Future<void> _onAddToMealPlan(
      BuildContext context,
      ) async {
    if (!context.mounted ||
        ModalRoute.of(context)?.isCurrent != true) {
      return;
    }

    final cubit =
    context.read<RecipeDetailsCubit>();

    if (cubit.isClosed ||
        cubit.state.isLoading ||
        cubit.state.isAddingToMealPlan ||
        cubit.state.recipe == null) {
      return;
    }

    final meal = await cubit.addToMealPlan();

    if (!context.mounted ||
        cubit.isClosed ||
        ModalRoute.of(context)?.isCurrent != true) {
      return;
    }

    final l10n = AppLocalizations.of(context);

    if (meal == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            l10n.failedToAddMealToPlan,
          ),
          behavior: SnackBarBehavior.floating,
        ),
      );

      return;
    }

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          l10n.mealAddedToPlan(meal.name),
        ),

        behavior: SnackBarBehavior.floating,

        action: SnackBarAction(
          label: MaterialLocalizations.of(context)
              .closeButtonLabel,

          onPressed: () {
            if (!context.mounted ||
                ModalRoute.of(context)?.isCurrent != true) {
              return;
            }

            ScaffoldMessenger.of(context)
                .hideCurrentSnackBar();
          },
        ),
      ),
    );
  }




  Future<void> _onSaveRecipe(
      BuildContext context,
      ) async {
    if (!context.mounted ||
        ModalRoute.of(context)?.isCurrent != true) {
      return;
    }

    final cubit =
    context.read<RecipeDetailsCubit>();

    if (cubit.isClosed ||
        cubit.state.isLoading ||
        cubit.state.recipe == null) {
      return;
    }

    final wasSaved = cubit.state.isSaved;

    final isSaved =
    await cubit.toggleSaveRecipe();

    if (!context.mounted ||
        cubit.isClosed ||
        ModalRoute.of(context)?.isCurrent != true) {
      return;
    }

    final l10n = AppLocalizations.of(context);

    if (cubit.state.errorMessage ==
        'Failed to update favorite.') {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            l10n.failedToUpdateFavorite,
          ),

          behavior: SnackBarBehavior.floating,
        ),
      );

      return;
    }

    if (wasSaved == isSaved) return;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          isSaved
              ? l10n.recipeSavedToFavorites
              : l10n.removedFromFavorites,
        ),

        behavior: SnackBarBehavior.floating,

        action: isSaved
            ? SnackBarAction(
          label: l10n.favorites,

          onPressed: () {
            if (!context.mounted ||
                cubit.isClosed ||
                ModalRoute.of(context)?.isCurrent !=
                    true) {
              return;
            }

            ScaffoldMessenger.of(context)
                .hideCurrentSnackBar();

            Navigator.of(context).pushNamed<void>(
              AppRoutes.favorites,

              arguments: const FavoritesArgs(
                initialTab: FavoriteType.recipe,
              ),
            );
          },
        )
            : null,
      ),
    );
  }



  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);

    final locale =
    Localizations.localeOf(context).toString();

    final numberFormat = NumberFormat.decimalPattern(
      locale,
    );

    final ratingFormat = NumberFormat(
      '0.0',
      locale,
    );

    return Scaffold(
      backgroundColor: context.nutriBackground,
      body: SafeArea(
        child: BlocBuilder<
            RecipeDetailsCubit,
            RecipeDetailsState>(
          builder: (context, state) {
            // Loading
            if (state.isLoading &&
                state.recipe == null) {
              return const Padding(
                padding: EdgeInsets.all(20),
                child: NutriLoadingState(),
              );
            }

            // Error

            if (state.errorMessage != null &&
                state.recipe == null) {
              final isArabic =
                  Localizations.localeOf(context)
                      .languageCode ==
                      'ar';

              final isUnavailable =
                  state.errorMessage ==
                      'Recipe could not be found.';

              return NutriErrorState(
                message: isUnavailable
                    ? (
                    isArabic
                        ? 'هذه الوصفة غير متاحة حاليًا.'
                        : 'This recipe is currently unavailable.'
                )
                    : l10n.failedToLoadRecipe,

                onRetry: () {
                  if (!context.mounted ||
                      ModalRoute.of(context)?.isCurrent != true) {
                    return;
                  }

                  final cubit =
                  context.read<RecipeDetailsCubit>();

                  if (cubit.isClosed ||
                      cubit.state.isLoading) {
                    return;
                  }

                  cubit.loadRecipe(recipeId);
                },

                onGoBack: () {
                  if (!context.mounted ||
                      ModalRoute.of(context)?.isCurrent != true) {
                    return;
                  }

                  Navigator.maybePop(context);
                },
              );
            }


            final recipe = state.recipe;

            if (recipe == null) {
              return const SizedBox.shrink();
            }

            final displayTitle = RecipeLocalization.title(
              l10n,
              recipeId,
              recipe.title,
            );

            return SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(
                20, 12, 20, 28,
              ),
              child: Column(
                crossAxisAlignment:
                CrossAxisAlignment.start,
                children: [
                  // Recipe image / emoji
                  Stack(
                    children: [
                      Semantics(
                        label: recipe.description,
                        child: Container(
                          width: double.infinity,
                          height: 190,
                          decoration: BoxDecoration(
                            color: context.nutriIconTint,
                            borderRadius:
                            BorderRadius.circular(24),
                          ),
                          alignment: Alignment.center,
                          child: Text(
                            recipe.emoji,
                            style: const TextStyle(
                              fontSize: 61,
                              height: 1.1,
                            ),
                          ),
                        ),
                      ),

                      if (Navigator.canPop(context))
                        PositionedDirectional(
                          top: 12,
                          start: 12,
                          child: AppBackButton(
                            backgroundColor: context
                                .nutriSurface
                                .withValues(alpha: 0.85),
                            showBorder: false,
                          ),
                        ),
                    ],
                  ),

                  const SizedBox(height: 10),

                  // AI badge and rating
                  Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    crossAxisAlignment:
                    WrapCrossAlignment.center,
                    children: [
                      if (recipe.isAiGenerated)
                        Container(
                          constraints:
                          const BoxConstraints(
                            minHeight: 36,
                          ),
                          padding:
                          const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 8,
                          ),
                          decoration: BoxDecoration(
                            color: AppColors.aiPurple,
                            borderRadius:
                            BorderRadius.circular(18),
                          ),
                          child: Text(
                            '✦ ${l10n.aiGenerated}',
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: Colors.white,
                            ),
                          ),
                        ),

                      Text(
                        '★ ${ratingFormat.format(recipe.rating)}',
                        style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          color:
                          AppColors.accentOrange,
                        ),
                      ),
                    ],
                  ),

                  const SizedBox(height: 10),

                  // Recipe name
                  Text(
                    displayTitle,
                    textAlign: TextAlign.start,
                    style: TextStyle(
                      fontSize: 24,
                      fontWeight: FontWeight.w800,
                      color: context.nutriTextPrimary,
                    ),
                  ),

                  const SizedBox(height: 10),

                  // Nutrition and preparation stats
                  Row(
                    children: [
                      Expanded(
                        child: MacroStatTile(
                          value: numberFormat.format(
                            recipe.calories,
                          ),
                          label: l10n.kcalUnit,
                          valueColor:
                          AppColors.accentOrange,
                        ),
                      ),

                      const SizedBox(width: 8),

                      Expanded(
                        child: MacroStatTile(
                          value:
                          '${numberFormat.format(recipe.proteinGrams)} '
                              '${l10n.gramUnit}',
                          label: l10n.protein,
                          valueColor: context.nutriPrimary,
                        ),
                      ),

                      const SizedBox(width: 8),

                      Expanded(
                        child: MacroStatTile(
                          value: RecipeLocalization.prepTime(
                            l10n,
                            recipe.prepTimeLabel,
                          ),
                          label: l10n.time,
                        ),
                      ),

                      const SizedBox(width: 8),

                      Expanded(
                        child: MacroStatTile(
                          value: RecipeLocalization.difficulty(
                            l10n,
                            recipe.difficulty,
                          ),
                          label: l10n.level,
                        ),
                      ),
                    ],
                  ),

                  const SizedBox(height: 10),

                  // Ingredients
                  Text(
                    l10n.ingredients,
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                      color: context.nutriTextPrimary,
                    ),
                  ),

                  const SizedBox(height: 10),

                  NutriCard(
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      crossAxisAlignment:
                      CrossAxisAlignment.start,
                      children: List.generate(
                        recipe.ingredients.length,
                            (index) {
                              final ingredient = RecipeLocalization.ingredient(
                                l10n,
                                recipeId,
                                recipe.ingredients[index],
                              );

                          return Padding(
                            padding: EdgeInsets.only(
                              bottom: index ==
                                  recipe.ingredients
                                      .length -
                                      1
                                  ? 0
                                  : 14,
                            ),
                            child: Row(
                              crossAxisAlignment:
                              CrossAxisAlignment.start,
                              children: [
                                Text(
                                  '• ',
                                  style: TextStyle(
                                    fontSize: 14,
                                    fontWeight:
                                    FontWeight.w700,
                                    color:
                                    context.nutriTextPrimary,
                                  ),
                                ),

                                Expanded(
                                  child: Text(
                                    ingredient,
                                    textAlign:
                                    TextAlign.start,
                                    style: TextStyle(
                                      fontSize: 14,
                                      fontWeight:
                                      FontWeight.w400,
                                      color: context
                                          .nutriTextPrimary,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          );
                        },
                      ),
                    ),
                  ),

                  const SizedBox(height: 10),

                  // Preparation steps
                  Text(
                    l10n.steps,
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                      color: context.nutriTextPrimary,
                    ),
                  ),

                  const SizedBox(height: 10),

                  Column(
                    children: List.generate(
                      recipe.steps.length,
                          (index) {
                        return Padding(
                          padding: EdgeInsets.only(
                            bottom: index ==
                                recipe.steps.length - 1
                                ? 0
                                : 10,
                          ),
                          child: Row(
                            crossAxisAlignment:
                            CrossAxisAlignment.start,
                            children: [
                              Container(
                                width: 26,
                                height: 26,
                                decoration: BoxDecoration(
                                  color: context.nutriPrimary,
                                  shape: BoxShape.circle,
                                ),
                                alignment: Alignment.center,
                                child: Text(
                                  numberFormat.format(
                                    index + 1,
                                  ),
                                  style: TextStyle(
                                    fontSize: 13,
                                    fontWeight:
                                    FontWeight.w700,
                                    color: context.nutriOnPrimary,
                                  ),
                                ),
                              ),

                              const SizedBox(width: 10),

                              Expanded(
                                child: Text(
                                  RecipeLocalization.step(
                                    l10n,
                                    recipeId,
                                    recipe.steps[index],
                                  ),
                                  textAlign: TextAlign.start,
                                  style: TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w400,
                                    color: context.nutriTextPrimary,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        );
                      },
                    ),
                  ),

                  const SizedBox(height: 12),

                  // Recipe actions
                  Row(
                    children: [
                      Expanded(
                        child: NutriPrimaryButton(
                          label: state.isAddingToMealPlan
                              ? l10n.addingToMeal
                              : l10n.addToMealPlan,
                          onPressed:
                          state.isAddingToMealPlan
                              ? null
                              : () =>
                              _onAddToMealPlan(
                                context,
                              ),
                        ),
                      ),

                      const SizedBox(width: 8),

                      Expanded(
                        child: NutriSecondaryButton(
                          label: state.isSaved
                              ? l10n.saved
                              : l10n.saveRecipe,
                          leading: state.isSaved
                              ? const Icon(
                            Icons.favorite_rounded,
                            size: 18,
                            color:
                            AppColors.figmaError,
                          )
                              : null,
                          textColor: state.isSaved
                              ? AppColors.figmaError
                              : null,
                          onPressed: () =>
                              _onSaveRecipe(context),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}
