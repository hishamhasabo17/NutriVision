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
import 'package:nutrivision/features/food_analysis/domain/entities/food_item_entity.dart';
import 'package:nutrivision/features/food_analysis/presentation/cubit/food_details_cubit.dart';
import 'package:nutrivision/features/food_analysis/presentation/cubit/food_details_state.dart';
import 'package:nutrivision/features/food_analysis/presentation/widgets/macro_breakdown_bar.dart';
import 'package:nutrivision/l10n/app_localizations.dart';
import 'package:nutrivision/features/food_analysis/presentation/localization/food_localization.dart';
import 'package:nutrivision/core/services/food_image_service.dart';
import 'package:nutrivision/core/widgets/food_image_widget.dart';
import 'package:nutrivision/features/food_analysis/domain/entities/serving_size_policy.dart';
import 'package:nutrivision/core/services/food_category_image_service.dart';
class FoodDetailsScreen extends StatelessWidget {
  final String foodId;
  final FoodItemEntity? initialFood;
  final String? targetMealId;

  const FoodDetailsScreen({
    super.key,
    required this.foodId,
    this.initialFood,
    this.targetMealId,
  });

  @override
  Widget build(BuildContext context) {
    return BlocProvider<FoodDetailsCubit>(
      create: (_) => sl<FoodDetailsCubit>()
        ..loadFood(
          foodId: foodId,
          initialFood: initialFood,
        ),
      child: _FoodDetailsView(
        foodId: foodId,
        targetMealId: targetMealId,
      ),
    );
  }
}

class _FoodDetailsView extends StatelessWidget {
  final String foodId;
  final String? targetMealId;

  const _FoodDetailsView({
    required this.foodId,
    this.targetMealId,
  });


  Future<void> _onToggleFavorite(
      BuildContext context,
      ) async {
    final cubit = context.read<FoodDetailsCubit>();

    if (cubit.isClosed ||
        ModalRoute.of(context)?.isCurrent != true) {
      return;
    }

    await cubit.toggleFavorite();

    if (!context.mounted || cubit.isClosed) {
      return;
    }

    if (ModalRoute.of(context)?.isCurrent != true) {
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
    }
  }




  Future<void> _showServingSheet(
      BuildContext context,
      double currentGrams,
      ServingUnit servingUnit,
      ) async {
    final cubit = context.read<FoodDetailsCubit>();

    final selectedAmount =
    await showModalBottomSheet<double>(
      context: context,
      backgroundColor: context.nutriSurface,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(24),
        ),
      ),
      builder: (_) => _ServingSizeSheet(
        initialAmount: currentGrams,
        servingUnit: servingUnit,
      ),
    );

    if (!context.mounted || cubit.isClosed) {
      return;
    }

    if (selectedAmount != null) {
      cubit.updateServingGrams(selectedAmount);
    }
  }



  Future<void> _onAddToMeal(
      BuildContext context,
      ) async {
    final cubit = context.read<FoodDetailsCubit>();

    if (cubit.isClosed ||
        cubit.state.isAddingToMeal ||
        ModalRoute.of(context)?.isCurrent != true) {
      return;
    }

    final updatedMeal = await cubit.addToMeal(
      mealId: targetMealId,
    );

    if (!context.mounted || cubit.isClosed) {
      return;
    }

    if (ModalRoute.of(context)?.isCurrent != true) {
      return;
    }

    final l10n = AppLocalizations.of(context);

    if (updatedMeal == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(l10n.failedToAddFood),
          behavior: SnackBarBehavior.floating,
        ),
      );

      return;
    }

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          l10n.addedToMeal(updatedMeal.name),
        ),
        behavior: SnackBarBehavior.floating,
      ),
    );

    Navigator.pushNamed(
      context,
      AppRoutes.mealDetails,
      arguments: MealDetailsArgs(
        mealId: updatedMeal.id,
      ),
    );
  }


  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);

    final numberFormat = NumberFormat.decimalPattern(
      Localizations.localeOf(context).toString(),
    );

    final localeName =
    Localizations.localeOf(context).toString();

    final isArabic =
        Localizations.localeOf(context).languageCode == 'ar';

    String formatGrams(num amount) {
      return '${FoodLocalization.formatNutrient(amount, localeName)} '
          '${l10n.gramUnit}';
    }

    return Scaffold(
      backgroundColor: context.nutriBackground,

      body: SafeArea(
        child: BlocBuilder<
            FoodDetailsCubit,
            FoodDetailsState>(
          builder: (context, state) {
            // Loading state
            if (state.isLoading &&
                state.food == null) {
              return const Padding(
                padding: EdgeInsets.all(20),
                child: NutriLoadingState(),
              );
            }

            // Error state
            if (state.errorMessage != null &&
                state.food == null) {
              return NutriErrorState(
                message: FoodLocalization.detailsError(
                  l10n,
                  state.errorMessage,
                ),
                onRetry: () => context
                    .read<FoodDetailsCubit>()
                    .loadFood(foodId: foodId),
                onGoBack: () =>
                    Navigator.maybePop(context),
              );
            }

            final food = state.food;

            if (food == null) {
              return const SizedBox.shrink();
            }


            final servingUnitLabel = food.isLiquid
                ? l10n.milliliterUnit
                : l10n.gramUnit;

            final formattedServing =
            FoodLocalization.formatNutrient(
              state.servingGrams,
              localeName,
            );

            final servingText = food.isLiquid
                ? '$formattedServing $servingUnitLabel'
                : l10n.servingAmount(formattedServing);


            return SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(
                20, 12, 20, 28,
              ),

              child: Column(
                crossAxisAlignment:
                CrossAxisAlignment.start,
                children: [
                  // Food image / emoji

                  Stack(
                    children: [
                      FoodImageWidget(
                        imageUrl: food.imageUrl,
                        assetPath: FoodImageService.assetForFood(food),
                        emoji: FoodImageService.emojiForFood(food),
                        fallbackIcon:
                        FoodCategoryImageService.iconForFood(food),
                        fallbackSemanticLabel: isArabic
                            ? 'رمز توضيحي لفئة الطعام'
                            : 'Illustrative food category icon',
                        width: double.infinity,
                        height: 230,
                        borderRadius: 24,
                        emojiSize: 74,
                        backgroundColor: context.nutriIconTint,
                        fit: FoodImageService.isCommercialFood(food)
                            ? BoxFit.contain
                            : BoxFit.cover,
                      ),



                      if (Navigator.canPop(context))
                        PositionedDirectional(
                          top: 12,
                          start: 12,
                          child: AppBackButton(
                            backgroundColor: context.nutriSurface
                                .withValues(alpha: 0.85),
                            showBorder: false,
                          ),
                        ),
                    ],
                  ),


                  const SizedBox(height: 12),

                  // Food name
                  Text(
                    FoodLocalization.name(l10n, food),
                    textAlign: TextAlign.start,
                    style: TextStyle(
                      fontSize: 26,
                      fontWeight: FontWeight.w800,
                      color: context.nutriTextPrimary,
                      height: 1.2,
                    ),
                  ),


                  if (FoodLocalization.brandLabel(food) != null) ...[
                    const SizedBox(height: 6),

                    Text(
                      FoodLocalization.brandLabel(food)!,
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                        color: context.nutriTextSecondary,
                      ),
                    ),
                  ],

                  const SizedBox(height: 8),

                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: context.nutriIconTint,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      FoodLocalization.identityLabel(
                        food,
                        isArabic: isArabic,
                      ),
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: context.nutriPrimary,
                      ),
                    ),
                  ),

                  const SizedBox(height: 6),


                  const SizedBox(height: 2),

                  // Preparation and serving
                  Text(
                    food.preparation.trim().isEmpty
                        ? servingText
                        : '${FoodLocalization.preparationLabel(
                      l10n,
                      food,
                      isArabic: isArabic,
                    )}'
                        ' · $servingText',
                    textAlign: TextAlign.start,
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w500,
                      color: context.nutriTextSecondary,
                    ),
                  ),

                  const SizedBox(height: 12),

                  // Calories
                  Wrap(
                    spacing: 8,
                    runSpacing: 4,
                    crossAxisAlignment:
                    WrapCrossAlignment.center,
                    children: [
                      Text(
                        numberFormat.format(
                          state.calories,
                        ),
                        style: const TextStyle(
                          fontSize: 44,
                          fontWeight: FontWeight.w800,
                          color: AppColors.accentOrange,
                          height: 1.1,
                        ),
                      ),

                      Text(
                        l10n.kcalUnit,
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w500,
                          color:
                          context.nutriTextSecondary,
                        ),
                      ),
                    ],
                  ),

                  const SizedBox(height: 12),

                  // Macronutrient distribution
                  MacroBreakdownBar(
                    proteinGrams: state.protein,
                    carbsGrams: state.carbs,
                    fatGrams: state.fat,
                  ),

                  const SizedBox(height: 12),

                  // Macronutrient cards

                  Row(
                    children: [
                      Expanded(
                        child: MacroStatTile(
                          value: formatGrams(
                            food.exactProteinForGrams(
                              state.servingGrams,
                            ),
                          ),
                          label: l10n.protein,
                          valueColor: context.nutriPrimary,
                        ),
                      ),

                      const SizedBox(width: 8),

                      Expanded(
                        child: MacroStatTile(
                          value: formatGrams(
                            food.exactCarbsForGrams(
                              state.servingGrams,
                            ),
                          ),
                          label: l10n.carbs,
                          valueColor: AppColors.accentOrange,
                        ),
                      ),

                      const SizedBox(width: 8),

                      Expanded(
                        child: MacroStatTile(
                          value: formatGrams(
                            food.exactFatForGrams(
                              state.servingGrams,
                            ),
                          ),
                          label: l10n.fat,
                          valueColor: AppColors.hydrationBlue,
                        ),
                      ),
                    ],
                  ),


                  const SizedBox(height: 12),

                  // Nutrition facts
                  NutriCard(
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      children: [


            InkWell(
            onTap: () => _showServingSheet(
            context,
            state.servingGrams,
            food.servingUnit,
            ),
            borderRadius: BorderRadius.circular(8),
            child: Padding(
            padding: const EdgeInsets.symmetric(
            vertical: 4,
            ),
            child: Row(
            children: [
            Expanded(
            child: _NutritionFactRow(
            label: l10n.servingSize,
            value:
            '$formattedServing $servingUnitLabel',
            ),
            ),

            const SizedBox(width: 8),

            Icon(
            Icons.edit_outlined,
            size: 18,
            color: context.nutriPrimary,
            ),
            ],
            ),
            ),
            ),



            const SizedBox(height: 14),



                        _NutritionFactRow(
                          label: l10n.fiber,
                          value: food.hasFiberData
                              ? formatGrams(
                            food.fiberPer100g *
                                state.servingGrams / 100,
                          )
                              : l10n.nutritionNotAvailable,
                        ),

                        const SizedBox(height: 14),

                        _NutritionFactRow(
                          label: l10n.sugar,
                          value: food.hasSugarData
                              ? formatGrams(
                            food.sugarPer100g *
                                state.servingGrams / 100,
                          )
                              : l10n.nutritionNotAvailable,
                        ),


                      ],
                    ),
                  ),

                  const SizedBox(height: 12),

                  // Add food to meal
                  NutriPrimaryButton(
                    label: state.isAddingToMeal
                        ? l10n.addingToMeal
                        : l10n.addToMeal,
                    onPressed: state.isAddingToMeal
                        ? null
                        : () => _onAddToMeal(context),
                  ),

                  const SizedBox(height: 12),

                  // Favorite action
                  NutriSecondaryButton(
                    label: state.isFavorite
                        ? l10n.addedToFavorites
                        : l10n.addToFavorites,
                    leading: Icon(
                      state.isFavorite
                          ? Icons.favorite_rounded
                          : Icons.favorite_border_rounded,
                      size: 18,
                      color: state.isFavorite
                          ? AppColors.figmaError
                          : context.nutriTextPrimary,
                    ),
                    textColor: state.isFavorite
                        ? AppColors.figmaError
                        : null,
                    onPressed: () => _onToggleFavorite(context),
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

class _NutritionFactRow extends StatelessWidget {
  final String label;
  final String value;

  const _NutritionFactRow({
    required this.label,
    required this.value,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: Text(
            label,
            textAlign: TextAlign.start,
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w400,
              color: context.nutriTextSecondary,
            ),
          ),
        ),

        const SizedBox(width: 12),

        Flexible(
          child: Text(
            value,
            textAlign: TextAlign.end,
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w700,
              color: context.nutriTextPrimary,
            ),
          ),
        ),
      ],
    );
  }
}

class _ServingSizeSheet extends StatefulWidget {
  final double initialAmount;
  final ServingUnit servingUnit;

  const _ServingSizeSheet({
    required this.initialAmount,
    required this.servingUnit,
  });

  @override
  State<_ServingSizeSheet> createState() =>
      _ServingSizeSheetState();
}

class _ServingSizeSheetState
    extends State<_ServingSizeSheet> {
  static const double _minAmount =
      ServingSizePolicy.minAmount;

  static const double _maxAmount =
      ServingSizePolicy.maxAmount;

  late final TextEditingController _controller;

  late double _amount;

  bool _isValid = true;

  bool get _isLiquid =>
      widget.servingUnit == ServingUnit.milliliters;

  @override
  void initState() {
    super.initState();

    _amount = widget.initialAmount.isFinite
        ? widget.initialAmount
        .clamp(_minAmount, _maxAmount)
        .toDouble()
        : 100.0;

    _controller = TextEditingController(
      text: _editableAmount(_amount),
    );
  }

  String _editableAmount(double value) {
    if (value == value.roundToDouble()) {
      return value.toInt().toString();
    }

    return value
        .toStringAsFixed(2)
        .replaceFirst(RegExp(r'0+$'), '')
        .replaceFirst(RegExp(r'\.$'), '');
  }

  String _normalizeInput(String input) {
    const arabicDigits = '٠١٢٣٤٥٦٧٨٩';
    const persianDigits = '۰۱۲۳۴۵۶۷۸۹';

    var result = input.trim();

    for (var i = 0; i < 10; i++) {
      result = result
          .replaceAll(
        arabicDigits[i],
        i.toString(),
      )
          .replaceAll(
        persianDigits[i],
        i.toString(),
      );
    }

    return result
        .replaceAll('٫', '.')
        .replaceAll(',', '.');
  }


  void _onAmountChanged(String input) {
    final normalized = _normalizeInput(input);

    final decimalPlaces =
        ServingSizePolicy.maxDecimalPlaces;

    final pattern =
        r'^\d+(?:\.\d{0,' +
            decimalPlaces.toString() +
            r'})?$';

    final hasValidFormat = RegExp(
      pattern,
    ).hasMatch(normalized);

    final parsed = double.tryParse(normalized);

    final valid = hasValidFormat &&
        parsed != null &&
        ServingSizePolicy.isValidManualServing(
          parsed,
        );

    setState(() {
      _isValid = valid;

      if (valid) {
        _amount = parsed;
      }
    });
  }



  void _selectAmount(double amount) {
    if (!amount.isFinite) {
      return;
    }

    setState(() {
      _amount = ServingSizePolicy.clamp(
        amount,
      );

      _isValid = true;

      _controller.text =
          _editableAmount(_amount);

      _controller.selection =
          TextSelection.collapsed(
            offset: _controller.text.length,
          );
    });
  }


  void _apply() {
    if (!_isValid) return;

    FocusScope.of(context).unfocus();

    Navigator.pop(context, _amount);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);

    final locale = Localizations.localeOf(context);

    final isArabic = locale.languageCode == 'ar';

    final localeName = locale.toString();

    final unitLabel = _isLiquid
        ? l10n.milliliterUnit
        : l10n.gramUnit;

    final presets = _isLiquid
        ? const [100.0, 250.0, 330.0, 500.0]
        : const [50.0, 100.0, 150.0, 200.0];

    String formatAmount(double amount) {
      return FoodLocalization.formatNutrient(
        amount,
        localeName,
      );
    }

    final validationMessage = isArabic
        ? 'أدخل كمية من ${formatAmount(_minAmount)} '
        'إلى ${formatAmount(_maxAmount)} $unitLabel'
        : 'Enter an amount from ${formatAmount(_minAmount)} '
        'to ${formatAmount(_maxAmount)} $unitLabel';

    final keyboardInset =
        MediaQuery.viewInsetsOf(context).bottom;

    return SafeArea(
      top: false,
      child: SingleChildScrollView(
        keyboardDismissBehavior:
        ScrollViewKeyboardDismissBehavior.onDrag,
        padding: EdgeInsets.fromLTRB(
          20,
          14,
          20,
          28 + keyboardInset,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment:
          CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: context.nutriTextSecondary
                      .withValues(alpha: 0.3),
                  borderRadius:
                  BorderRadius.circular(10),
                ),
              ),
            ),

            const SizedBox(height: 18),

            Text(
              l10n.adjustServingSize,
              textAlign: TextAlign.start,
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.w800,
                color: context.nutriTextPrimary,
              ),
            ),

            const SizedBox(height: 16),

            Text(
              isArabic
                  ? 'الكمية المخصصة'
                  : 'Custom amount',
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: context.nutriTextSecondary,
              ),
            ),

            const SizedBox(height: 8),

            TextField(
              controller: _controller,
              keyboardType:
              const TextInputType.numberWithOptions(
                decimal: true,
              ),
              textInputAction: TextInputAction.done,
              onChanged: _onAmountChanged,
              onSubmitted: (_) => _apply(),
              style: TextStyle(
                fontSize: 24,
                fontWeight: FontWeight.w800,
                color: context.nutriPrimary,
              ),
              decoration: InputDecoration(
                suffixText: unitLabel,
                errorText:
                _isValid ? null : validationMessage,
                filled: true,
                fillColor: context.nutriBackground,
                contentPadding:
                const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 14,
                ),
                border: OutlineInputBorder(
                  borderRadius:
                  BorderRadius.circular(14),
                ),
              ),
            ),

            const SizedBox(height: 20),

            Text(
              isArabic
                  ? 'اختيار سريع'
                  : 'Quick select',
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: context.nutriTextSecondary,
              ),
            ),

            const SizedBox(height: 8),

            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: presets.map((preset) {
                final selected =
                    _isValid &&
                        (_amount - preset).abs() < 0.001;

                return ChoiceChip(
                  label: Text(
                    '${formatAmount(preset)} $unitLabel',
                  ),
                  selected: selected,
                  onSelected: (_) {
                    _selectAmount(preset);
                  },
                );
              }).toList(),
            ),

            const SizedBox(height: 14),

            Slider(
              value: _amount,
              min: _minAmount,
              max: _maxAmount,
              divisions: ServingSizePolicy.sliderDivisions,
              activeColor: context.nutriPrimary,
              label:
              '${formatAmount(_amount)} $unitLabel',
              onChanged: _selectAmount,
            ),

            Row(
              mainAxisAlignment:
              MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  '${formatAmount(_minAmount)} $unitLabel',
                  style: TextStyle(
                    fontSize: 11,
                    color: context.nutriTextSecondary,
                  ),
                ),

                Text(
                  '${formatAmount(_maxAmount)} $unitLabel',
                  style: TextStyle(
                    fontSize: 11,
                    color: context.nutriTextSecondary,
                  ),
                ),
              ],
            ),

            const SizedBox(height: 20),

            NutriPrimaryButton(
              label: l10n.applyServing,
              onPressed: _isValid ? _apply : null,
            ),
          ],
        ),
      ),
    );
  }
}

