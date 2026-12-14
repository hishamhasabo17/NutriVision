
import 'package:nutrivision/features/ai/domain/entities/meal_plan_entity.dart';
import 'package:nutrivision/features/recommendations/domain/entities/recipe_entity.dart';

// ==========================================================
// Core AI data source contract.
// ==========================================================

abstract class AiDataSource {
  Future<MealPlanEntity> generateMealPlan({
    required String prompt,
  });

  Future<String> sendMessage({
    required String message,
  });

  Future<List<RecipeEntity>> getRecommendations({
    required String prompt,
  });

  Future<PlannedMeal> swapMeal({
    required String planId,
    required String mealType,
    required List<String> currentFoodNames,
  });
}

// ==========================================================
// Optional smart recommendation replacement capability.
// ==========================================================

abstract class AiRecommendationSwapDataSource {
  Future<RecipeEntity> swapRecommendation({
    required String prompt,
    required RecipeEntity currentRecipe,
    required List<RecipeEntity> excludedRecipes,
  });
}

// ==========================================================
// Optional targeted meal replacement capability.
// ==========================================================

abstract class AiTargetedMealSwapDataSource {
  Future<PlannedMeal> swapTargetedMeal({
    required String planId,
    required String prompt,
    required int dayNumber,
    required PlannedMeal currentMeal,
    required List<PlannedMeal> excludedMeals,
  });
}
