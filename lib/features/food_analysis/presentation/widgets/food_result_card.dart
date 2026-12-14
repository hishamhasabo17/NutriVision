import 'package:flutter/material.dart';
import 'package:intl/intl.dart' show NumberFormat;
import 'package:nutrivision/core/theme/app_theme_colors.dart';
import 'package:nutrivision/core/services/food_image_service.dart';
import 'package:nutrivision/core/widgets/food_image_widget.dart';
import 'package:nutrivision/core/widgets/nutri_card.dart';
import 'package:nutrivision/features/food_analysis/domain/entities/food_item_entity.dart';
import 'package:nutrivision/features/food_analysis/presentation/localization/food_localization.dart';
import 'package:nutrivision/l10n/app_localizations.dart';
import 'package:nutrivision/core/services/food_category_image_service.dart';
class FoodResultCard extends StatelessWidget {
  final FoodItemEntity food;
  final FoodSortBy activeSort;
  final VoidCallback onTap;

  const FoodResultCard({
    super.key,
    required this.food,
    required this.activeSort,
    required this.onTap,
  });

  String _macroSubtitle(
      AppLocalizations l10n,
      String locale,
      ) {
    final amount = food.defaultServingAmount;

    final (value, label) = switch (activeSort) {
      FoodSortBy.relevance ||
      FoodSortBy.calories ||
      FoodSortBy.protein => (
      food.exactProteinForGrams(amount),
      l10n.protein,
      ),

      FoodSortBy.carbs => (
      food.exactCarbsForGrams(amount),
      l10n.carbs,
      ),

      FoodSortBy.fat => (
      food.exactFatForGrams(amount),
      l10n.fat,
      ),
    };

    return '${FoodLocalization.formatNutrient(value, locale)} '
        '${l10n.gramUnit} $label';
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);

    final locale =
    Localizations.localeOf(context);

    final localeName = locale.toString();

    final isArabic = locale.languageCode == 'ar';

    final numberFormat = NumberFormat.decimalPattern(
      localeName,
    );

    final displayName = FoodLocalization.name(
      l10n,
      food,
    );

    final displayServing = FoodLocalization.servingLabel(
      l10n,
      food,
      numberFormat,
    );

    final brand = FoodLocalization.brandLabel(food);

    final identity = FoodLocalization.identityLabel(
      food,
      isArabic: isArabic,
    );

    final preparation = FoodLocalization.preparationLabel(
      l10n,
      food,
      isArabic: isArabic,
    );

    final isCommercial =
    FoodImageService.isCommercialFood(food);

    return NutriCard(
      onTap: onTap,
      padding: const EdgeInsets.all(10),
      child: Row(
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
            width: 54,
            height: 54,
            borderRadius: 14,
            emojiSize: 30,
            fit: isCommercial
                ? BoxFit.contain
                : BoxFit.cover,
            backgroundColor: context.nutriIconTint,
          ),


          const SizedBox(width: 12),

          Expanded(
            flex: 3,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  displayServing,
                  textAlign: TextAlign.start,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w500,
                    color: context.nutriTextSecondary,
                  ),
                ),

                const SizedBox(height: 3),

                Text(
                  displayName,
                  textAlign: TextAlign.start,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: context.nutriTextPrimary,
                  ),
                ),

                if (brand != null) ...[
                  const SizedBox(height: 3),

                  Text(
                    brand,
                    textAlign: TextAlign.start,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: context.nutriTextSecondary,
                    ),
                  ),
                ],

                const SizedBox(height: 3),

                Text(
                  identity,
                  textAlign: TextAlign.start,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w600,
                    color: context.nutriTextSecondary,
                  ),
                ),

                if (preparation.isNotEmpty) ...[
                  const SizedBox(height: 2),

                  Text(
                    preparation,
                    textAlign: TextAlign.start,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w500,
                      color: context.nutriTextSecondary,
                    ),
                  ),
                ],
              ],
            ),
          ),

          const SizedBox(width: 10),

          Flexible(
            flex: 2,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  '${numberFormat.format(food.defaultCalories)} '
                      '${l10n.kcalUnit}',
                  textAlign: TextAlign.end,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: context.nutriTextPrimary,
                  ),
                ),

                const SizedBox(height: 3),

                Text(
                  _macroSubtitle(l10n, localeName),
                  textAlign: TextAlign.end,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: context.nutriPrimary,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
