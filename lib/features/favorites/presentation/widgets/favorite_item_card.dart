
import 'package:flutter/material.dart';
import 'package:intl/intl.dart' show NumberFormat;

import 'package:nutrivision/core/constants/app_colors.dart';
import 'package:nutrivision/core/theme/app_theme_colors.dart';
import 'package:nutrivision/core/services/food_image_service.dart';
import 'package:nutrivision/core/widgets/food_image_widget.dart';
import 'package:nutrivision/core/widgets/food_emoji_badge.dart';
import 'package:nutrivision/core/widgets/nutri_card.dart';

import 'package:nutrivision/features/favorites/domain/entities/favorite_item_entity.dart';
import 'package:nutrivision/features/favorites/presentation/widgets/meal_favorite_image.dart';

import 'package:nutrivision/features/food_analysis/presentation/localization/food_localization.dart';
import 'package:nutrivision/features/meal_tracking/presentation/localization/meal_localization.dart';
import 'package:nutrivision/features/recommendations/presentation/localization/recipe_localization.dart';

import 'package:nutrivision/l10n/app_localizations.dart';

class FavoriteItemCard extends StatelessWidget {
  final FavoriteItemEntity item;
  final VoidCallback onTap;
  final VoidCallback onRemove;

  const FavoriteItemCard({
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

    // ========================================================
    // Food snapshot and identity.
    // ========================================================

    final food = item.hasFoodSnapshot
        ? item.foodSnapshot
        : null;

    final isCommercialProduct = food != null
        ? FoodImageService.isCommercialFood(food)
        : item.id.startsWith('off_');

    final brand = food != null
        ? FoodLocalization.brandLabel(food)
        : null;

    final identity = food != null
        ? FoodLocalization.identityLabel(
      food,
      isArabic: isArabic,
    )
        : null;

    final preparation = food != null
        ? FoodLocalization.preparationLabel(
      l10n,
      food,
      isArabic: isArabic,
    )
        : '';

    final serving = food != null
        ? FoodLocalization.servingLabel(
      l10n,
      food,
      numberFormat,
    )
        : null;

    // ========================================================
    // Localized title.
    // ========================================================

    final displayTitle = switch (item.type) {
      FavoriteType.food => food != null
          ? FoodLocalization.name(
        l10n,
        food,
      )
          : FoodLocalization.nameById(
        l10n,
        item.id,
        item.title,
      ),

      FavoriteType.recipe => RecipeLocalization.title(
        l10n,
        item.id,
        item.title,
      ),

      FavoriteType.meal => MealLocalization.nameById(
        l10n,
        item.id,
        item.title,
      ),
    };

    // ========================================================
    // Nutrition values.
    // ========================================================

    final calories =
        food?.defaultCalories ?? item.calories;

    final protein = food != null
        ? food.exactProteinForGrams(
      food.defaultServingAmount,
    )
        : item.proteinGrams.toDouble();

    final displaySubtitle =
        '${numberFormat.format(calories)} '
        '${l10n.kcalUnit}'
        ' · '
        '${FoodLocalization.formatNutrient(
      protein,
      localeName,
    )} '
        '${l10n.gramUnit} ${l10n.protein}';

    // ========================================================
    // Card.
    // ========================================================

    return NutriCard(
      onTap: onTap,

      padding: const EdgeInsets.all(10),

      child: Row(
        children: [
          // ==================================================
          // Food image.
          // ==================================================

          if (item.type == FavoriteType.food)
            FoodImageWidget(
              imageUrl:
              food?.imageUrl ?? item.imageUrl,

              assetPath: food != null
                  ? FoodImageService.assetForFood(food)
                  : FoodImageService.assetForLegacyFavorite(
                id: item.id,
                name: item.title,
              ),

              emoji: food != null
                  ? FoodImageService.emojiForFood(food)
                  : FoodImageService.emojiForLegacyFavorite(
                id: item.id,
                name: item.title,
                fallback: item.emoji,
              ),

              width: 54,
              height: 54,
              borderRadius: 14,
              emojiSize: 30,

              fit: isCommercialProduct
                  ? BoxFit.contain
                  : BoxFit.cover,

              backgroundColor:
              context.nutriIconTint,
            )

          // ==================================================
          // Meal image.
          // ==================================================

          else if (item.type == FavoriteType.meal)
            MealFavoriteImage(
              key: ValueKey(
                'favorite_meal_${item.id}',
              ),

              mealId: item.id,
            )

          // ==================================================
          // Recipe emoji.
          // ==================================================

          else
            FoodEmojiBadge(
              emoji: item.emoji,
            ),

          const SizedBox(width: 12),

          // ==================================================
          // Favorite metadata.
          // ==================================================

          Expanded(
            child: Column(
              crossAxisAlignment:
              CrossAxisAlignment.start,

              mainAxisSize: MainAxisSize.min,

              children: [
                // Serving size.

                if (serving != null) ...[
                  Text(
                    serving,

                    textAlign: TextAlign.start,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,

                    style: TextStyle(
                      fontSize: 11,

                      color:
                      context.nutriTextSecondary,
                    ),
                  ),

                  const SizedBox(height: 3),
                ],

                // Favorite title.

                Text(
                  displayTitle,

                  textAlign: TextAlign.start,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,

                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,

                    color:
                    context.nutriTextPrimary,
                  ),
                ),

                // Brand.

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

                      color:
                      context.nutriTextSecondary,
                    ),
                  ),
                ],

                // Food identity.

                if (identity != null) ...[
                  const SizedBox(height: 3),

                  Text(
                    identity,

                    textAlign: TextAlign.start,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,

                    style: TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w600,

                      color:
                      context.nutriTextSecondary,
                    ),
                  ),
                ],

                // Preparation.

                if (preparation.isNotEmpty) ...[
                  const SizedBox(height: 2),

                  Text(
                    preparation,

                    textAlign: TextAlign.start,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,

                    style: TextStyle(
                      fontSize: 10,

                      color:
                      context.nutriTextSecondary,
                    ),
                  ),
                ],

                const SizedBox(height: 4),

                // Nutrition.

                Text(
                  displaySubtitle,

                  textAlign: TextAlign.start,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,

                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,

                    color:
                    context.nutriPrimary,
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(width: 4),

          // ==================================================
          // Remove favorite.
          // ==================================================

          IconButton(
            onPressed: onRemove,

            tooltip: l10n.removeFromFavorites,

            icon: const Icon(
              Icons.favorite_rounded,

              size: 22,

              color: AppColors.figmaError,
            ),
          ),
        ],
      ),
    );
  }
}
