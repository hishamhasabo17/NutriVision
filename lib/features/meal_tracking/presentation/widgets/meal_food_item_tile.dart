
import 'package:flutter/material.dart';
import 'package:intl/intl.dart' show NumberFormat;
import 'package:nutrivision/core/theme/app_theme_colors.dart';
import 'package:nutrivision/core/services/food_image_service.dart';
import 'package:nutrivision/core/widgets/food_image_widget.dart';
import 'package:nutrivision/core/widgets/nutri_card.dart';
import 'package:nutrivision/features/food_analysis/presentation/localization/food_localization.dart';
import 'package:nutrivision/features/meal_tracking/domain/entities/meal_entity.dart';
import 'package:nutrivision/l10n/app_localizations.dart';

class MealFoodItemTile extends StatelessWidget {
  final MealFoodItemEntity item;
  final VoidCallback onTap;
  final VoidCallback onRemove;

  const MealFoodItemTile({
    super.key,
    required this.item,
    required this.onTap,
    required this.onRemove,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);

    final locale = Localizations.localeOf(context);

    final localeName = locale.toString();

    final isArabic = locale.languageCode == 'ar';

    final numberFormat = NumberFormat.decimalPattern(
      localeName,
    );

    final food = item.food;

    final displayName = FoodLocalization.name(
      l10n,
      food,
    );

    final brand = FoodLocalization.brandLabel(food);

    final identity = FoodLocalization.identityLabel(
      food,
      isArabic: isArabic,
    );

    final preparation =
    FoodLocalization.preparationLabel(
      l10n,
      food,
      isArabic: isArabic,
    );

    final isCommercial =
    FoodImageService.isCommercialFood(food);

    final servingUnit = item.isLiquid
        ? l10n.milliliterUnit
        : l10n.gramUnit;

    final servingAmount =
    FoodLocalization.formatNutrient(
      item.servingAmount,
      localeName,
    );

    final displaySubtitle =
        '$servingAmount $servingUnit'
        ' · '
        '${numberFormat.format(item.calories)} '
        '${l10n.kcalUnit}';

    final protein =
    FoodLocalization.formatNutrient(
      item.exactProtein,
      localeName,
    );

    final displayProtein =
        '$protein ${l10n.gramUnit} ${l10n.protein}';

    return NutriCard(
      onTap: onTap,
      padding: const EdgeInsets.all(10),
      child: Row(
        children: [
          FoodImageWidget(
            imageUrl: food.imageUrl,
            assetPath:
            FoodImageService.assetForFood(food),
            emoji:
            FoodImageService.emojiForFood(food),
            width: 48,
            height: 48,
            borderRadius: 14,
            emojiSize: 24,
            fit: isCommercial
                ? BoxFit.contain
                : BoxFit.cover,
            backgroundColor: context.nutriIconTint,
          ),

          const SizedBox(width: 12),

          Expanded(
            child: Column(
              crossAxisAlignment:
              CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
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
                      color: context.nutriTextSecondary,
                    ),
                  ),
                ],

                const SizedBox(height: 4),

                Text(
                  displaySubtitle,
                  textAlign: TextAlign.start,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                    color: context.nutriTextSecondary,
                  ),
                ),

                const SizedBox(height: 2),

                Text(
                  displayProtein,
                  textAlign: TextAlign.start,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: context.nutriPrimary,
                  ),
                ),
              ],
            ),
          ),

          IconButton(
            onPressed: onRemove,
            tooltip: l10n.removeFood,
            visualDensity: VisualDensity.compact,
            icon: Icon(
              Icons.close_rounded,
              size: 18,
              color: context.nutriTextSecondary,
            ),
          ),
        ],
      ),
    );
  }
}
