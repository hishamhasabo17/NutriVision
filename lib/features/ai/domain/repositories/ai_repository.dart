
import 'package:nutrivision/features/ai/domain/entities/meal_plan_entity.dart';
import 'package:nutrivision/features/recommendations/domain/entities/recipe_entity.dart';

// ==========================================================
// Core AI repository contract.
// ==========================================================

abstract class AiRepository {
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
// Smart recommendation replacement capability.
// ==========================================================

abstract class AiRecommendationSwapRepository {
  bool get supportsRecommendationSwap;

  Future<RecipeEntity> swapRecommendation({
    required String prompt,
    required RecipeEntity currentRecipe,
    required List<RecipeEntity> excludedRecipes,
  });
}

// ==========================================================
// Targeted meal plan replacement capability.
// ==========================================================

abstract class AiTargetedMealSwapRepository {
  bool get supportsTargetedMealSwap;

  Future<PlannedMeal> swapTargetedMeal({
    required String planId,
    required String prompt,
    required int dayNumber,
    required PlannedMeal currentMeal,
    required List<PlannedMeal> excludedMeals,
  });
}
