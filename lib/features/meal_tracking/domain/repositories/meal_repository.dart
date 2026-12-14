import 'package:nutrivision/features/food_analysis/domain/entities/food_item_entity.dart';
import 'package:nutrivision/features/meal_tracking/domain/entities/meal_entity.dart';
import 'package:nutrivision/features/recommendations/domain/entities/recipe_entity.dart';

abstract class MealRepository {
  Stream<MealEntity> watchMeal(String mealId);

  Future<MealEntity?> getMealById(String mealId);

  Future<List<MealEntity>> getMeals();

  Future<MealEntity> addFoodToMeal({
    required String mealId,
    required FoodItemEntity food,
    required double servingGrams,
  });

  Future<MealEntity> removeFoodFromMeal({
    required String mealId,
    required String foodId,
  });

  Future<MealEntity> updateMealInfo({
    required String mealId,
    required String name,
    required String mealType,
    required String timeLabel,
  });

  Future<MealEntity> scaleMealServings({
    required String mealId,
    required double multiplier,
  });

  Future<MealEntity> addRecipeToMealPlan(RecipeEntity recipe);

  Future<MealEntity> createMeal(MealEntity meal);

  Future<void> deleteMeal(String mealId);

  Future<List<MealEntity>> getMealsByDateRange(
      DateTime startUtc,
      DateTime endUtc,
      );

  Stream<List<MealEntity>> watchMealsByDateRange(
      DateTime startUtc,
      DateTime endUtc,
      );

  Future<MealEntity> addPlannedMeal({
    required String id,
    required String name,
    required String mealType,
    required String emoji,
    required List<MealFoodItemEntity> items,
  });
}
abstract class MealSessionGuard {
  String? captureSession();

  void ensureSession(String? expectedUid);
}

abstract class PlannedRecipeStatusReader {
  Stream<Set<String>> watchPlannedRecipeIds();
}


abstract class MealBatchWriter {
  Future<MealEntity> addFoodsToMeal({
    required String mealId,
    required List<MealFoodItemEntity> items,
  });
}



abstract class MealPhotoBatchWriter {
  Future<MealEntity> addFoodsToMealWithPhoto({
    required String mealId,
    required List<MealFoodItemEntity> items,
    required List<int> photoBytes,
  });
}
