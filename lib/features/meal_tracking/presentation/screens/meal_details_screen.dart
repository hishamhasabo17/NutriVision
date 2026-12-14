import 'dart:typed_data';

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

import 'package:nutrivision/features/meal_tracking/data/datasources/meal_mock_datasource.dart';
import 'package:nutrivision/features/meal_tracking/domain/entities/meal_entity.dart';
import 'package:nutrivision/features/meal_tracking/presentation/cubit/meal_details_cubit.dart';
import 'package:nutrivision/features/meal_tracking/presentation/cubit/meal_details_state.dart';
import 'package:nutrivision/features/meal_tracking/presentation/widgets/meal_food_item_tile.dart';
import 'package:nutrivision/features/meal_tracking/presentation/localization/meal_localization.dart';

import 'package:nutrivision/features/food_analysis/presentation/localization/food_localization.dart';

import 'package:nutrivision/l10n/app_localizations.dart';

// ============================================================
// Meal Details Screen.
// ============================================================

class MealDetailsScreen extends StatelessWidget {
  final String mealId;

  const MealDetailsScreen({
    super.key,
    this.mealId = MealMockDataSource.defaultMealId,
  });

  @override
  Widget build(BuildContext context) {
    return BlocProvider<MealDetailsCubit>(
      create: (_) =>
      sl<MealDetailsCubit>()..loadMeal(mealId),

      child: _MealDetailsView(
        mealId: mealId,
      ),
    );
  }
}

// ============================================================
// Meal Details View.
// ============================================================

class _MealDetailsView extends StatelessWidget {
  final String mealId;

  const _MealDetailsView({
    required this.mealId,
  });

  // ----------------------------------------------------------
  // Localized meal errors.
  // ----------------------------------------------------------

  String _localizedMealError(
      BuildContext context,
      String? message,
      ) {
    final l10n = AppLocalizations.of(context);

    final isArabic =
        Localizations.localeOf(context).languageCode ==
            'ar';

    return switch (message) {
      'Failed to remove food.' => isArabic
          ? 'تعذر حذف الطعام من الوجبة.'
          : 'Failed to remove food.',

      'Failed to update meal.' => isArabic
          ? 'تعذر حفظ تعديلات الوجبة.'
          : 'Failed to update meal.',

      'Failed to scale servings.' => isArabic
          ? 'تعذر تعديل حجم الحصص.'
          : 'Failed to scale servings.',

      'Failed to load meal details.' =>
      l10n.failedToLoadMeal,

      _ => l10n.error,
    };
  }

  // ----------------------------------------------------------
  // Localized meal type.
  // ----------------------------------------------------------

  String _localizedMealType(
      AppLocalizations l10n,
      String type,
      ) {
    return MealLocalization.type(
      l10n,
      type,
    );
  }

  // ----------------------------------------------------------
  // Edit meal bottom sheet.
  // ----------------------------------------------------------

  Future<void> _showEditMealSheet(
      BuildContext context,
      MealEntity meal,
      ) async {
    final cubit = context.read<MealDetailsCubit>();

    if (cubit.isClosed ||
        cubit.isUpdating ||
        ModalRoute.of(context)?.isCurrent != true) {
      return;
    }

    final l10n = AppLocalizations.of(context);

    String name = meal.name;

    String time = meal.timeLabel;

    String selectedType = meal.mealType;

    const mealTypes = [
      'Breakfast',
      'Lunch',
      'Dinner',
      'Snacks',
    ];

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: context.nutriSurface,

      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(24),
        ),
      ),

      builder: (sheetContext) {
        return StatefulBuilder(
          builder: (sheetContext, setSheetState) {
            return SafeArea(
              top: false,

              child: SingleChildScrollView(
                child: Padding(
                  padding: EdgeInsets.fromLTRB(
                    20,
                    20,
                    20,
                    MediaQuery.viewInsetsOf(
                      sheetContext,
                    ).bottom +
                        24,
                  ),

                  child: Column(
                    mainAxisSize: MainAxisSize.min,

                    crossAxisAlignment:
                    CrossAxisAlignment.start,

                    children: [
                      Text(
                        l10n.editMeal,

                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w800,

                          color:
                          sheetContext.nutriTextPrimary,
                        ),
                      ),

                      const SizedBox(height: 14),

                      // Meal name.

                      TextFormField(
                        initialValue: meal.name,

                        onChanged: (value) {
                          name = value;
                        },

                        textAlign: TextAlign.start,

                        decoration: InputDecoration(
                          labelText: l10n.mealName,
                        ),
                      ),

                      const SizedBox(height: 12),

                      // Meal time.

                      TextFormField(
                        initialValue: meal.timeLabel,

                        onChanged: (value) {
                          time = value;
                        },

                        textDirection: TextDirection.ltr,

                        decoration: InputDecoration(
                          labelText: l10n.time,
                        ),
                      ),

                      const SizedBox(height: 12),

                      // Meal type selector.

                      Wrap(
                        spacing: 8,
                        runSpacing: 6,

                        children: mealTypes.map((type) {
                          return ChoiceChip(
                            label: Text(
                              _localizedMealType(
                                l10n,
                                type,
                              ),
                            ),

                            selected:
                            selectedType == type,

                            onSelected: (_) {
                              setSheetState(() {
                                selectedType = type;
                              });
                            },
                          );
                        }).toList(),
                      ),

                      const SizedBox(height: 16),

                      // Save changes.

                      NutriPrimaryButton(
                        label: l10n.saveChanges,

                        onPressed: () {
                          final trimmedName = name.trim();

                          final trimmedTime = time.trim();

                          if (!cubit.isClosed) {
                            cubit.updateMealInfo(
                              name: trimmedName.isEmpty
                                  ? meal.name
                                  : trimmedName,

                              mealType: selectedType,

                              timeLabel: trimmedTime.isEmpty
                                  ? meal.timeLabel
                                  : trimmedTime,
                            );
                          }

                          Navigator.pop(sheetContext);
                        },
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }

  // ----------------------------------------------------------
  // Change serving bottom sheet.
  // ----------------------------------------------------------

  Future<void> _showChangeServingSheet(
      BuildContext context,
      ) async {
    final cubit = context.read<MealDetailsCubit>();

    if (cubit.isClosed ||
        cubit.isUpdating ||
        ModalRoute.of(context)?.isCurrent != true) {
      return;
    }

    final l10n = AppLocalizations.of(context);

    final numberFormat = NumberFormat.decimalPattern(
      Localizations.localeOf(context).toString(),
    );

    double selectedMultiplier = 1.0;

    const multipliers = [
      0.5,
      0.75,
      1.25,
      1.5,
      2.0,
    ];

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: context.nutriSurface,

      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(24),
        ),
      ),

      builder: (sheetContext) {
        return StatefulBuilder(
          builder: (sheetContext, setSheetState) {
            return SafeArea(
              top: false,

              child: SingleChildScrollView(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(
                    20,
                    20,
                    20,
                    28,
                  ),

                  child: Column(
                    mainAxisSize: MainAxisSize.min,

                    crossAxisAlignment:
                    CrossAxisAlignment.start,

                    children: [
                      Text(
                        l10n.changeServing,

                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w800,

                          color:
                          sheetContext.nutriTextPrimary,
                        ),
                      ),

                      const SizedBox(height: 8),

                      Text(
                        l10n.scaleMealPortions,

                        style: TextStyle(
                          fontSize: 13,

                          color: sheetContext
                              .nutriTextSecondary,
                        ),
                      ),

                      const SizedBox(height: 14),

                      // Serving multiplier selector.

                      Wrap(
                        spacing: 8,
                        runSpacing: 6,

                        children:
                        multipliers.map((multiplier) {
                          return ChoiceChip(
                            label: Text(
                              '${numberFormat.format(multiplier)}×',
                            ),

                            selected:
                            selectedMultiplier ==
                                multiplier,

                            onSelected: (_) {
                              setSheetState(() {
                                selectedMultiplier =
                                    multiplier;
                              });
                            },
                          );
                        }).toList(),
                      ),

                      const SizedBox(height: 16),

                      // Apply multiplier.

                      NutriPrimaryButton(
                        label:
                        l10n.applyServingMultiplier(
                          numberFormat.format(
                            selectedMultiplier,
                          ),
                        ),

                        onPressed: () {
                          if (!cubit.isClosed) {
                            cubit.scaleServings(
                              selectedMultiplier,
                            );
                          }

                          Navigator.pop(sheetContext);
                        },
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }


  Future<void> _onToggleFavorite(
      BuildContext context,
      ) async {
    final cubit = context.read<MealDetailsCubit>();

    final currentMealId = cubit.state.meal?.id;

    if (cubit.isClosed ||
        cubit.isSessionInvalidated ||
        !cubit.canToggleFavorite ||
        currentMealId == null ||
        ModalRoute.of(context)?.isCurrent != true) {
      return;
    }

    await cubit.toggleFavorite();

    if (!context.mounted ||
        cubit.isClosed ||
        cubit.isSessionInvalidated ||
        cubit.state.isDeleted ||
        cubit.state.meal?.id != currentMealId ||
        ModalRoute.of(context)?.isCurrent != true) {
      return;
    }

    if (cubit.state.favoriteError != null) {
      final l10n = AppLocalizations.of(context);

      final messenger = ScaffoldMessenger.of(context);

      messenger.hideCurrentSnackBar();

      messenger.showSnackBar(
        SnackBar(
          content: Text(
            l10n.failedToUpdateFavorite,
          ),
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }


  // ----------------------------------------------------------
  // Delete meal confirmation.
  // ----------------------------------------------------------

  Future<void> _confirmDeleteMeal(
      BuildContext context,
      MealEntity meal,
      ) async {
    final cubit = context.read<MealDetailsCubit>();

    if (cubit.isClosed ||
        cubit.isUpdating ||
        ModalRoute.of(context)?.isCurrent != true) {
      return;
    }

    final isArabic =
        Localizations.localeOf(context).languageCode ==
            'ar';

    final confirmed = await showDialog<bool>(
      context: context,

      builder: (dialogContext) {
        return AlertDialog(
          icon: Icon(
            Icons.delete_outline_rounded,

            color: Theme.of(dialogContext)
                .colorScheme
                .error,

            size: 32,
          ),

          title: Text(
            isArabic
                ? 'حذف الوجبة'
                : 'Delete Meal',
          ),

          content: Text(
            isArabic
                ? 'هل أنت متأكد من حذف هذه الوجبة؟ '
                'سيتم حذف جميع الأطعمة المسجلة بها.'
                : 'Are you sure you want to delete '
                'this meal? All food items in this '
                'meal will be removed.',
          ),

          actions: [
            // Cancel deletion.

            TextButton(
              onPressed: () {
                Navigator.of(dialogContext).pop(false);
              },

              child: Text(
                isArabic ? 'إلغاء' : 'Cancel',
              ),
            ),

            // Confirm deletion.

            FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor:
                Theme.of(dialogContext)
                    .colorScheme
                    .error,

                foregroundColor:
                Theme.of(dialogContext)
                    .colorScheme
                    .onError,
              ),

              onPressed: () {
                Navigator.of(dialogContext).pop(true);
              },

              child: Text(
                isArabic ? 'حذف' : 'Delete',
              ),
            ),
          ],
        );
      },
    );

    // Validate screen and meal before deleting.

    if (confirmed != true ||
        !context.mounted ||
        cubit.isClosed ||
        cubit.isUpdating ||
        cubit.state.meal?.id != meal.id ||
        ModalRoute.of(context)?.isCurrent != true) {
      return;
    }

    final deleted = await cubit.deleteMeal();

    // Validate screen after asynchronous deletion.

    if (!context.mounted ||
        cubit.isClosed ||
        ModalRoute.of(context)?.isCurrent != true) {
      return;
    }

    // Deletion failed or could not be confirmed.

    if (!deleted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            isArabic
                ? 'تعذر تأكيد حذف الوجبة.'
                : 'Unable to confirm meal deletion.',
          ),

          behavior: SnackBarBehavior.floating,
        ),
      );

      return;
    }


// Deletion completed successfully.

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          cubit.state.favoriteCleanupFailed
              ? (isArabic
              ? 'تم حذف الوجبة، لكن تعذر إزالتها من المفضلة.'
              : 'Meal deleted, but favorite cleanup failed.')
              : (isArabic
              ? 'تم حذف الوجبة بنجاح.'
              : 'Meal deleted successfully.'),
        ),

        behavior: SnackBarBehavior.floating,
      ),
    );

    Navigator.of(context).maybePop();
  }


  // ----------------------------------------------------------
  // Main screen.
  // ----------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);

    final numberFormat = NumberFormat.decimalPattern(
      Localizations.localeOf(context).toString(),
    );

    String formatGrams(num value) {
      return '${FoodLocalization.formatNutrient(
        value,
        Localizations.localeOf(context).toString(),
      )} ${l10n.gramUnit}';
    }

    return Scaffold(
      backgroundColor: context.nutriBackground,

      body: SafeArea(
        child: BlocConsumer<
            MealDetailsCubit,
            MealDetailsState>(
          // --------------------------------------------------
          // Listen for meal operation errors.
          // --------------------------------------------------

          listenWhen: (previous, current) =>
          current.meal != null &&
              current.errorMessage != null &&
              previous.errorMessage != current.errorMessage,

          listener: (context, state) {
            if (!context.mounted ||
                ModalRoute.of(context)?.isCurrent != true) {
              return;
            }

            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text(
                  _localizedMealError(
                    context,
                    state.errorMessage,
                  ),
                ),

                behavior: SnackBarBehavior.floating,
              ),
            );
          },

          builder: (context, state) {


            if (state.isDeleted) {
              final isArabic =
                  Localizations.localeOf(context).languageCode ==
                      'ar';

              return Center(
                child: Padding(
                  padding: const EdgeInsets.all(24),

                  child: Column(
                    mainAxisSize: MainAxisSize.min,

                    children: [
                      Icon(
                        Icons.check_circle_outline_rounded,
                        color: context.nutriPrimary,
                        size: 64,
                      ),

                      const SizedBox(height: 16),

                      Text(
                        isArabic
                            ? 'تم حذف الوجبة'
                            : 'Meal deleted',

                        style: TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.w700,
                          color: context.nutriTextPrimary,
                        ),
                      ),

                      const SizedBox(height: 16),

                      NutriPrimaryButton(
                        label: isArabic
                            ? 'رجوع'
                            : 'Go Back',

                        onPressed: () {
                          Navigator.maybePop(context);
                        },
                      ),
                    ],
                  ),
                ),
              );
            }

            // ------------------------------------------------
            // Loading state.
            // ------------------------------------------------

            if (state.isLoading && state.meal == null) {
              return const Padding(
                padding: EdgeInsets.all(20),
                child: NutriLoadingState(),
              );
            }

            // ------------------------------------------------
            // Error state.
            // ------------------------------------------------

            if (state.errorMessage != null &&
                state.meal == null) {
              return NutriErrorState(
                message: l10n.failedToLoadMeal,

                onRetry: () => context
                    .read<MealDetailsCubit>()
                    .loadMeal(mealId),

                onGoBack: () =>
                    Navigator.maybePop(context),
              );
            }

            final meal = state.meal;

            if (meal == null) {
              return const SizedBox.shrink();
            }

            return SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(
                20,
                12,
                20,
                28,
              ),

              child: Column(
                crossAxisAlignment:
                CrossAxisAlignment.start,

                children: [
                  // ------------------------------------------
                  // Header.
                  // ------------------------------------------

                  Row(
                    children: [
                      const AppBackButton(),

                      const SizedBox(width: 12),

                      Expanded(
                        child: Column(
                          crossAxisAlignment:
                          CrossAxisAlignment.start,

                          children: [
                            Text(
                              MealLocalization.nameById(
                                l10n,
                                meal.id,
                                meal.name,
                              ),

                              textAlign: TextAlign.start,
                              maxLines: 2,

                              overflow:
                              TextOverflow.ellipsis,

                              style: TextStyle(
                                fontSize: 22,

                                fontWeight:
                                FontWeight.w800,

                                color:
                                context.nutriTextPrimary,
                              ),
                            ),

                            const SizedBox(height: 2),

                            Text(
                              '${MealLocalization.type(
                                l10n,
                                meal.mealType,
                              )}'
                                  ' · ${MealLocalization.time(
                                l10n,
                                meal.timeLabel,
                              )}',

                              textAlign: TextAlign.start,

                              style: TextStyle(
                                fontSize: 13,

                                fontWeight:
                                FontWeight.w500,

                                color: context
                                    .nutriTextSecondary,
                              ),
                            ),
                          ],
                        ),
                      ),

                      // Edit meal icon.

                      IconButton(
                        onPressed: () =>
                            _showEditMealSheet(
                              context,
                              meal,
                            ),

                        tooltip: l10n.editMeal,

                        icon: Icon(
                          Icons.edit_outlined,

                          color:
                          context.nutriTextPrimary,
                        ),
                      ),
                    ],
                  ),

                  const SizedBox(height: 12),

                  // Captured meal photo (optional for older meals).
                  if (meal.photoBytes != null &&
                      meal.photoBytes!.isNotEmpty) ...[
                    ClipRRect(
                      borderRadius: BorderRadius.circular(18),
                      child: Image.memory(
                        Uint8List.fromList(meal.photoBytes!),
                        key: ValueKey('meal_details_photo_${meal.id}'),
                        width: double.infinity,
                        height: 200,
                        fit: BoxFit.cover,
                        errorBuilder: (_, _, _) => const SizedBox.shrink(),
                      ),
                    ),
                    const SizedBox(height: 12),
                  ],

                  // ------------------------------------------
                  // Nutrition summary.
                  // ------------------------------------------

                  NutriCard(
                    padding: const EdgeInsets.all(16),

                    child: Column(
                      crossAxisAlignment:
                      CrossAxisAlignment.start,

                      children: [
                        // Total calories.

                        Text(
                          numberFormat.format(
                            meal.totalCalories,
                          ),

                          style: const TextStyle(
                            fontSize: 42,

                            fontWeight:
                            FontWeight.w800,

                            color:
                            AppColors.accentOrange,

                            height: 1.1,
                          ),
                        ),

                        const SizedBox(height: 4),

                        Text(
                          l10n.kcalTotal,

                          style: TextStyle(
                            fontSize: 14,

                            fontWeight:
                            FontWeight.w500,

                            color:
                            context.nutriTextSecondary,
                          ),
                        ),

                        const SizedBox(height: 12),

                        // Macronutrient totals.

                        Row(
                          children: [
                            // Protein.

                            Expanded(
                              child: MacroStatTile(
                                value: formatGrams(
                                  meal.exactTotalProtein,
                                ),

                                label: l10n.protein,

                                valueColor:
                                context.nutriPrimary,
                              ),
                            ),

                            const SizedBox(width: 8),

                            // Carbohydrates.

                            Expanded(
                              child: MacroStatTile(
                                value: formatGrams(
                                  meal.exactTotalCarbs,
                                ),

                                label: l10n.carbs,

                                valueColor:
                                AppColors.accentOrange,
                              ),
                            ),

                            const SizedBox(width: 8),

                            // Fat.

                            Expanded(
                              child: MacroStatTile(
                                value: formatGrams(
                                  meal.exactTotalFat,
                                ),

                                label: l10n.fat,

                                valueColor:
                                AppColors.hydrationBlue,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 12),

                  // ------------------------------------------
                  // Foods in meal header.
                  // ------------------------------------------

                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          l10n.foodsInMeal,

                          style: TextStyle(
                            fontSize: 16,

                            fontWeight:
                            FontWeight.w800,

                            color:
                            context.nutriTextPrimary,
                          ),
                        ),
                      ),

                      // Add food to this meal.

                      TextButton(
                        onPressed: () {
                          Navigator.pushNamed(
                            context,
                            AppRoutes.searchFood,

                            arguments: SearchFoodArgs(
                              targetMealId: meal.id,
                            ),
                          );
                        },

                        style: TextButton.styleFrom(
                          padding:
                          const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 4,
                          ),

                          minimumSize: Size.zero,

                          tapTargetSize:
                          MaterialTapTargetSize
                              .shrinkWrap,
                        ),

                        child: Text(
                          '+ ${l10n.addFood}',

                          textAlign: TextAlign.center,

                          style: TextStyle(
                            fontSize: 13,

                            fontWeight:
                            FontWeight.w700,

                            color: context.nutriPrimary,
                          ),
                        ),
                      ),
                    ],
                  ),

                  const SizedBox(height: 12),

                  // ------------------------------------------
                  // Empty meal state.
                  // ------------------------------------------

                  if (meal.items.isEmpty)
                    NutriEmptyState(
                      emoji: '🍽',

                      title: l10n.noFoodsInMeal,

                      message:
                      l10n.noFoodsInMealMessage,

                      actionLabel: l10n.addFood,

                      onAction: () {
                        Navigator.pushNamed(
                          context,
                          AppRoutes.searchFood,

                          arguments: SearchFoodArgs(
                            targetMealId: meal.id,
                          ),
                        );
                      },
                    )

                  // ------------------------------------------
                  // Meal food items.
                  // ------------------------------------------

                  else
                    Column(
                      children: List.generate(
                        meal.items.length,
                            (index) {
                          final item = meal.items[index];

                          return Padding(
                            padding: EdgeInsets.only(
                              bottom: index ==
                                  meal.items.length - 1
                                  ? 0
                                  : 12,
                            ),

                            child: MealFoodItemTile(
                              item: item,

                              // Open the selected food.

                              onTap: () {
                                Navigator.pushNamed(
                                  context,

                                  AppRoutes.foodDetails,

                                  arguments:
                                  FoodDetailsArgs(
                                    foodId: item.food.id,

                                    initialFood: item.food,

                                    targetMealId: meal.id,
                                  ),
                                );
                              },

                              // Remove selected food.

                              onRemove: () => context
                                  .read<MealDetailsCubit>()
                                  .removeFood(
                                item.food.id,
                              ),
                            ),
                          );
                        },
                      ),
                    ),

                  const SizedBox(height: 12),

                  // ------------------------------------------
                  // Edit meal button.
                  // ------------------------------------------

                  NutriPrimaryButton(
                    label: l10n.editMeal,

                    onPressed: () =>
                        _showEditMealSheet(
                          context,
                          meal,
                        ),
                  ),

                  const SizedBox(height: 12),

                  // ------------------------------------------
                  // Change serving button.
                  // ------------------------------------------

                  NutriSecondaryButton(
                    label: l10n.changeServing,

                    onPressed: meal.items.isEmpty
                        ? null
                        : () =>
                        _showChangeServingSheet(
                          context,
                        ),
                  ),

                  const SizedBox(height: 12),


                  NutriSecondaryButton(
                    label: state.isFavorite
                        ? l10n.addedToFavorites
                        : l10n.addToFavorites,

                    leading: Icon(
                      state.isFavorite
                          ? Icons.favorite_rounded
                          : Icons.favorite_border_rounded,

                      size: 20,

                      color: state.isFavorite
                          ? AppColors.figmaError
                          : context.nutriTextPrimary,
                    ),

                    textColor: state.isFavorite
                        ? AppColors.figmaError
                        : null,

                    onPressed: state.isFavoriteLoading ||
                        state.isTogglingFavorite ||
                        state.isDeleting ||
                        state.isDeleted
                        ? null
                        : () => _onToggleFavorite(context),
                  ),

                  const SizedBox(height: 12),


                  // ------------------------------------------
                  // Delete meal button.
                  // ------------------------------------------

                  SizedBox(
                    width: double.infinity,

                    child: OutlinedButton.icon(
                      onPressed: state.isDeleting ||
                          state.isTogglingFavorite
                          ? null
                          : () => _confirmDeleteMeal(
                        context,
                        meal,
                      ),

                      icon: const Icon(
                        Icons.delete_outline_rounded,
                        size: 20,
                      ),

                      label: Text(
                        Localizations.localeOf(context)
                            .languageCode ==
                            'ar'
                            ? 'حذف الوجبة'
                            : 'Delete Meal',
                      ),

                      style: OutlinedButton.styleFrom(
                        foregroundColor:
                        Theme.of(context)
                            .colorScheme
                            .error,

                        side: BorderSide(
                          color: Theme.of(context)
                              .colorScheme
                              .error,
                        ),

                        minimumSize: const Size(
                          double.infinity,
                          52,
                        ),

                        shape: RoundedRectangleBorder(
                          borderRadius:
                          BorderRadius.circular(14),
                        ),
                      ),
                    ),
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
