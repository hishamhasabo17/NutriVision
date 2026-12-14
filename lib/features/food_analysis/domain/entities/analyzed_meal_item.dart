
import 'package:nutrivision/features/food_analysis/domain/entities/food_item_entity.dart';

class AnalyzedMealItem {
  final FoodItemEntity food;

  final double grams;

  AnalyzedMealItem({
    required this.food,
    required this.grams,
  }) {
    if (!isValid) {
      throw ArgumentError(
        'Invalid analyzed meal item.',
      );
    }
  }

  // ==========================================================
  // Portion validation.
  // ==========================================================

  bool get isValid =>
      food.id.trim().isNotEmpty &&
          food.name.trim().isNotEmpty &&
          food.servingUnit == ServingUnit.grams &&
          (food.source == FoodSource.usda ||
              food.source == FoodSource.manual) &&
          grams.isFinite &&
          grams > 0 &&
          grams <= 5000 &&
          calories.isFinite &&
          calories >= 0 &&
          protein.isFinite &&
          protein >= 0 &&
          carbs.isFinite &&
          carbs >= 0 &&
          fat.isFinite &&
          fat >= 0;

  // ==========================================================
  // Nutrition calculated from the selected food.
  // ==========================================================

  double get calories =>
      food.exactCaloriesForGrams(grams);

  double get protein =>
      food.exactProteinForGrams(grams);

  double get carbs =>
      food.exactCarbsForGrams(grams);

  double get fat =>
      food.exactFatForGrams(grams);

  int get roundedCalories =>
      calories.round();

  // ==========================================================
  // Immutable portion editing.
  // ==========================================================

  AnalyzedMealItem copyWith({
    FoodItemEntity? food,
    double? grams,
  }) {
    return AnalyzedMealItem(
      food: food ?? this.food,
      grams: grams ?? this.grams,
    );
  }
}
