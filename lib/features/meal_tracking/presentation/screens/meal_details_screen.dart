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
import 'package:nutrivision/l10n/app_localizations.dart';
import 'package:nutrivision/features/meal_tracking/presentation/localization/meal_localization.dart';
import 'package:nutrivision/features/food_analysis/presentation/localization/food_localization.dart';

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
      child: _MealDetailsView(mealId: mealId),
    );
  }
}

class _MealDetailsView extends StatelessWidget {
  final String mealId;

  const _MealDetailsView({
    required this.mealId,
  });

  String _localizedMealType(
      AppLocalizations l10n,
      String type,
      ) {
    return MealLocalization.type(l10n, type);

  }

  Future<void> _showEditMealSheet(
      BuildContext context,
      MealEntity meal,
      ) async {
    final cubit = context.read<MealDetailsCubit>();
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

  Future<void> _showChangeServingSheet(
      BuildContext context,
      ) async {
    final cubit = context.read<MealDetailsCubit>();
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
                    20, 20, 20, 28,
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
                          color:
                          sheetContext.nutriTextSecondary,
                        ),
                      ),

                      const SizedBox(height: 14),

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

                      NutriPrimaryButton(
                        label: l10n.applyServingMultiplier(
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
        child: BlocBuilder<
            MealDetailsCubit,
            MealDetailsState>(
          builder: (context, state) {
            // Loading
            if (state.isLoading && state.meal == null) {
              return const Padding(
                padding: EdgeInsets.all(20),
                child: NutriLoadingState(),
              );
            }

            // Error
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
                20, 12, 20, 28,
              ),
              child: Column(
                crossAxisAlignment:
                CrossAxisAlignment.start,
                children: [
                  // Header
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
                              '${MealLocalization.type(l10n, meal.mealType)}'
                                  ' · ${MealLocalization.time(l10n, meal.timeLabel)}',
                              textAlign: TextAlign.start,
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight:
                                FontWeight.w500,
                                color:
                                context.nutriTextSecondary,
                              ),
                            ),
                          ],
                        ),
                      ),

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

                  // Nutrition summary
                  NutriCard(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment:
                      CrossAxisAlignment.start,
                      children: [
                        Text(
                          numberFormat.format(
                            meal.totalCalories,
                          ),
                          style: const TextStyle(
                            fontSize: 42,
                            fontWeight: FontWeight.w800,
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
                            fontWeight: FontWeight.w500,
                            color:
                            context.nutriTextSecondary,
                          ),
                        ),

                        const SizedBox(height: 12),

                        Row(
                          children: [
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

                  // Foods header
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          l10n.foodsInMeal,
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w800,
                            color:
                            context.nutriTextPrimary,
                          ),
                        ),
                      ),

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
                            fontWeight: FontWeight.w700,
                            color: context.nutriPrimary,
                          ),
                        ),
                      ),
                    ],
                  ),

                  const SizedBox(height: 12),

                  // Empty meal
                  if (meal.items.isEmpty)
                    NutriEmptyState(
                      emoji: '🍽',
                      title: l10n.noFoodsInMeal,
                      message: l10n.noFoodsInMealMessage,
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
                  else
                  // Meal foods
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
                              onRemove: () => context
                                  .read<MealDetailsCubit>()
                                  .removeFood(item.food.id),
                            ),
                          );
                        },
                      ),
                    ),

                  const SizedBox(height: 12),

                  // Edit meal
                  NutriPrimaryButton(
                    label: l10n.editMeal,
                    onPressed: () =>
                        _showEditMealSheet(
                          context,
                          meal,
                        ),
                  ),

                  const SizedBox(height: 12),

                  // Change serving
                  NutriSecondaryButton(
                    label: l10n.changeServing,
                    onPressed: meal.items.isEmpty
                        ? null
                        : () =>
                        _showChangeServingSheet(
                          context,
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
