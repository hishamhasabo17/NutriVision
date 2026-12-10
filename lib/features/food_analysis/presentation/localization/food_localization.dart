
import 'package:intl/intl.dart' show NumberFormat;
import 'package:nutrivision/features/food_analysis/domain/entities/food_item_entity.dart';
import 'package:nutrivision/l10n/app_localizations.dart';

class FoodLocalization {
  FoodLocalization._();

  // --------------------------------------------------
  // Category localization.
  // --------------------------------------------------

  static String category(
      AppLocalizations l10n,
      String category,
      ) {
    return switch (category.trim().toLowerCase()) {
      'chicken' => l10n.categoryChicken,
      'rice' => l10n.categoryRice,
      'eggs' => l10n.categoryEggs,
      'tuna' => l10n.categoryTuna,
      'potatoes' => l10n.categoryPotatoes,
      'oats' => l10n.categoryOats,
      'fruits' => l10n.categoryFruits,
      'vegetables' => l10n.categoryVegetables,
      _ => category,
    };
  }

  // --------------------------------------------------
  // Food name localization.
  // --------------------------------------------------

  static String nameById(
      AppLocalizations l10n,
      String id,
      String originalName,
      ) {
    return switch (id) {
      'food_chicken_breast' => l10n.chickenBreast,
      'food_boiled_egg' => l10n.boiledEgg,
      'food_tuna_water' => l10n.tunaInWater,
      'food_white_rice' => l10n.whiteRice,
      'food_brown_rice' => l10n.brownRice,
      'food_protein_oatmeal' => l10n.proteinOatmeal,
      'food_salad' => l10n.salad,
      'food_sweet_potato' => l10n.bakedSweetPotato,
      'food_banana' => l10n.banana,
      'food_broccoli' => l10n.steamedBroccoli,
      _ => originalName,
    };
  }

  static String name(
      AppLocalizations l10n,
      FoodItemEntity food,
      ) {
    // Preserve external and user-entered food names.

    if (food.source != FoodSource.mock) {
      return food.name;
    }

    return nameById(
      l10n,
      food.id,
      food.name,
    );
  }

  // --------------------------------------------------
  // Preparation localization.
  // --------------------------------------------------

  static String preparation(
      AppLocalizations l10n,
      FoodItemEntity food,
      ) {
    if (food.source != FoodSource.mock) {
      return food.preparation;
    }

    return switch (
    food.preparation.trim().toLowerCase()
    ) {
      'grilled' => l10n.preparationGrilled,
      'hard boiled' => l10n.preparationHardBoiled,
      'drained' => l10n.preparationDrained,
      'steamed' => l10n.preparationSteamed,
      'cooked' => l10n.preparationCooked,

      'cooked with milk' =>
      l10n.preparationCookedWithMilk,

      'fresh mixed greens' =>
      l10n.preparationMixedGreens,

      'roasted' => l10n.preparationRoasted,
      'fresh' => l10n.preparationFresh,

      _ => food.preparation,
    };
  }

  // --------------------------------------------------
  // Serving size localization.
  // --------------------------------------------------

  static String servingLabel(
      AppLocalizations l10n,
      FoodItemEntity food,
      NumberFormat numberFormat,
      ) {
    final amount = numberFormat.format(
      food.defaultServingAmount,
    );

    // Manual food servings must use localized units
    // while preserving the original serving amount.

    if (food.source == FoodSource.manual) {
      final formattedAmount = formatNutrient(
        food.defaultServingAmount,
        l10n.localeName,
      );

      final unit = food.isLiquid
          ? l10n.milliliterUnit
          : l10n.gramUnit;

      return '$formattedAmount $unit';
    }

    // Handle external liquid products.

    if (food.isLiquid) {
      return '$amount ${l10n.milliliterUnit}';
    }

    // Preserve external food serving labels.

    if (food.source != FoodSource.mock) {
      return food.servingLabel;
    }

    // Preserve existing mock food translations.

    return switch (food.id) {
      'food_chicken_breast' ||
      'food_tuna_water' ||
      'food_white_rice' ||
      'food_brown_rice' ||
      'food_broccoli' =>
          l10n.servingAmount(amount),

      'food_boiled_egg' =>
      l10n.oneLargeServing,

      'food_protein_oatmeal' ||
      'food_salad' =>
          l10n.bowlServing(amount),

      'food_sweet_potato' =>
          l10n.mediumServing(amount),

      'food_banana' =>
          l10n.oneMediumServing(amount),

      _ => food.servingLabel,
    };
  }

  // --------------------------------------------------
  // Food details error localization.
  // --------------------------------------------------

  static String detailsError(
      AppLocalizations l10n,
      String? message,
      ) {
    return switch (message) {
      'Food item could not be found.' =>
      l10n.foodNotFound,

      'Failed to load food details.' =>
      l10n.failedToLoadFoodDetails,

      'Failed to add food to meal.' =>
      l10n.failedToAddFood,

      'Failed to update favorite.' =>
      l10n.failedToUpdateFavorite,

      _ => l10n.somethingWentWrong,
    };
  }

  // --------------------------------------------------
  // Food source localization.
  // --------------------------------------------------

  static String sourceLabel(
      FoodItemEntity food, {
        required bool isArabic,
      }) {
    return switch (food.source) {
      FoodSource.usda => 'USDA',

      FoodSource.openFoodFacts =>
      'Open Food Facts',

      FoodSource.manual =>
      isArabic ? 'إدخال يدوي' : 'Manual entry',

      FoodSource.mock =>
      isArabic ? 'بيانات تجريبية' : 'Demo data',
    };
  }

  // --------------------------------------------------
  // Brand information.
  // --------------------------------------------------

  static String? brandLabel(
      FoodItemEntity food,
      ) {
    final name = food.brandName?.trim();

    if (name != null && name.isNotEmpty) {
      return name;
    }

    final owner = food.brandOwner?.trim();

    if (owner != null && owner.isNotEmpty) {
      return owner;
    }

    return null;
  }

  // --------------------------------------------------
  // Food data type localization.
  // --------------------------------------------------

  static String? dataTypeLabel(
      FoodItemEntity food, {
        required bool isArabic,
      }) {
    // Manual foods do not have external data types.

    if (food.source == FoodSource.manual) {
      return null;
    }

    final type = food.dataType?.trim();

    switch (type?.toLowerCase()) {
      case 'foundation':
        return 'Foundation';

      case 'sr legacy':
        return 'SR Legacy';

      case 'survey (fndds)':
        return 'FNDDS';

      case 'branded':
        return isArabic
            ? 'منتج تجاري'
            : 'Branded';

      default:
        if (food.isBranded ||
            food.source == FoodSource.openFoodFacts) {
          return isArabic
              ? 'منتج تجاري'
              : 'Branded';
        }

        return type == null || type.isEmpty
            ? null
            : type;
    }
  }

  // --------------------------------------------------
  // Combined food identity.
  // --------------------------------------------------

  static String identityLabel(
      FoodItemEntity food, {
        required bool isArabic,
      }) {
    final source = sourceLabel(
      food,
      isArabic: isArabic,
    );

    final type = dataTypeLabel(
      food,
      isArabic: isArabic,
    );

    return [
      source,
      ?type,
    ].join(' · ');
  }

  // --------------------------------------------------
  // External preparation localization.
  // --------------------------------------------------

  static String preparationLabel(
      AppLocalizations l10n,
      FoodItemEntity food, {
        required bool isArabic,
      }) {
    final value = food.preparation.trim();

    if (food.source == FoodSource.mock) {
      return preparation(
        l10n,
        food,
      );
    }

    if (food.source == FoodSource.manual) {
      return value;
    }

    if (!isArabic) {
      return value;
    }

    return switch (value.toLowerCase()) {
      'raw' => 'نيء',
      'fresh' => 'طازج',
      'dried' || 'dehydrated' => 'مجفف',
      'freeze-dried' => 'مجفف بالتجميد',
      'fried' => 'مقلي',
      'grilled' => 'مشوي',
      'boiled' => 'مسلوق',
      'hard boiled' => 'مسلوق جيدًا',
      'steamed' => 'مطهو بالبخار',
      'cooked' => 'مطهو',
      'uncooked' => 'غير مطهو',
      'baked' => 'مخبوز',
      'roasted' => 'محمص',
      'canned' => 'معلب',
      'frozen' => 'مجمد',
      _ => value,
    };
  }

  // --------------------------------------------------
  // Nutrition number formatting.
  // --------------------------------------------------

  static String formatNutrient(
      num amount,
      String locale,
      ) {
    final formatter = NumberFormat(
      '#,##0.##',
      locale,
    );

    return formatter.format(amount);
  }
}
