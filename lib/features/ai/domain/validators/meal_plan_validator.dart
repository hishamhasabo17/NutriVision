
import 'dart:math' as math;

import 'package:nutrivision/features/ai/domain/entities/meal_plan_entity.dart';

/// Validation rules for AI-generated meal plans.
///
/// These rules describe the current generation policy,
/// not personalized medical or nutritional requirements.
class MealPlanValidator {
  MealPlanValidator._();

  // ==========================================================
  // Generation policy.
  // ==========================================================

  static const int requiredDayCount = 2;

  static const int requiredMealsPerDay = 3;

  static const int requiredMealCount =
      requiredDayCount * requiredMealsPerDay;

  static const int minFoodsPerMeal = 1;

  static const int maxFoodsPerMeal = 3;

  static const int minMealCalories = 300;

  static const int maxMealCalories = 700;

  static const double maxFoodGrams = 1500;

  static const int maxFoodCalories = 1500;

  static const double macroWeightTolerance = 1.05;

  static const double minimumCalorieTolerance = 50;

  static const double relativeCalorieTolerance = 0.25;

  static const Set<String> requiredMealTypes = {
    'breakfast',
    'lunch',
    'dinner',
  };

  // ==========================================================
  // Normalize meal types.
  // ==========================================================

  static String normalizeMealType(String type) {
    final normalized = type.trim().toLowerCase();

    return normalized == 'snacks'
        ? 'snack'
        : normalized;
  }

  // ==========================================================
  // Normalize food names for duplicate detection.
  // ==========================================================

  static String normalizeFoodName(String name) {
    return name
        .trim()
        .toLowerCase()
        .replaceAll(RegExp(r'\s+'), ' ');
  }

  // ==========================================================
  // Validate an individual food.
  // ==========================================================

  static void validateFood(PlannedFood food) {
    if (!food.isValid) {
      throw const FormatException(
        'Invalid planned food.',
      );
    }

    if (food.grams > maxFoodGrams ||
        food.calories > maxFoodCalories) {
      throw const FormatException(
        'Planned food exceeds supported serving limits.',
      );
    }

    if (food.proteinGrams > food.grams ||
        food.carbsGrams > food.grams ||
        food.fatGrams > food.grams) {
      throw const FormatException(
        'Food macronutrients exceed serving weight.',
      );
    }

    final totalMacros =
        food.proteinGrams +
            food.carbsGrams +
            food.fatGrams;

    if (!totalMacros.isFinite ||
        totalMacros >
            food.grams * macroWeightTolerance) {
      throw const FormatException(
        'Total macronutrients exceed serving weight.',
      );
    }

    final estimatedCalories =
        food.proteinGrams * 4 +
            food.carbsGrams * 4 +
            food.fatGrams * 9;

    if (!estimatedCalories.isFinite) {
      throw const FormatException(
        'Invalid estimated food energy.',
      );
    }

    final tolerance = math.max(
      minimumCalorieTolerance,
      food.calories * relativeCalorieTolerance,
    );

    final difference =
    (estimatedCalories - food.calories).abs();

    if (difference > tolerance) {
      throw const FormatException(
        'Inconsistent food nutrition values.',
      );
    }
  }

  // ==========================================================
  // Validate a generated or replacement meal.
  // ==========================================================

  static void validateMeal(
      PlannedMeal meal, {
        String? expectedMealType,
      }) {
    if (!meal.isValid) {
      throw const FormatException(
        'Invalid planned meal.',
      );
    }

    if (expectedMealType != null) {
      final expected = normalizeMealType(
        expectedMealType,
      );

      if (expected.isEmpty ||
          meal.normalizedType != expected) {
        throw const FormatException(
          'Unexpected planned meal type.',
        );
      }
    }

    if (meal.foodCount < minFoodsPerMeal ||
        meal.foodCount > maxFoodsPerMeal) {
      throw const FormatException(
        'A planned meal must contain '
            'one to three foods.',
      );
    }

    if (meal.calories < minMealCalories ||
        meal.calories > maxMealCalories) {
      throw const FormatException(
        'Meal calories are outside '
            'the supported range.',
      );
    }

    for (final food in meal.foods) {
      validateFood(food);
    }
  }

  // ==========================================================
  // Validate one complete generated day.
  // ==========================================================

  static void validateGeneratedDay(
      PlannedDay day, {
        required int expectedDayNumber,
      }) {
    if (!day.isValid ||
        day.dayNumber != expectedDayNumber) {
      throw const FormatException(
        'Invalid generated meal plan day.',
      );
    }

    if (day.mealCount != requiredMealsPerDay) {
      throw const FormatException(
        'A generated day must contain exactly '
            'three meals.',
      );
    }

    final actualTypes = day.meals
        .map((meal) => meal.normalizedType)
        .toSet();

    if (actualTypes.length !=
        requiredMealTypes.length ||
        !actualTypes.containsAll(
          requiredMealTypes,
        )) {
      throw const FormatException(
        'Each day must contain breakfast, '
            'lunch and dinner.',
      );
    }

    for (final meal in day.meals) {
      validateMeal(meal);
    }
  }

  // ==========================================================
  // Validate a complete AI-generated meal plan.
  // ==========================================================

  static void validateGeneratedPlan(
      MealPlanEntity plan,
      ) {
    if (!plan.isValid) {
      throw const FormatException(
        'Invalid generated meal plan.',
      );
    }

    if (plan.dayCount != requiredDayCount) {
      throw const FormatException(
        'A generated meal plan must contain '
            'exactly two days.',
      );
    }

    if (plan.mealCount != requiredMealCount) {
      throw const FormatException(
        'A generated meal plan must contain '
            'exactly six meals.',
      );
    }

    for (var i = 0; i < plan.days.length; i++) {
      validateGeneratedDay(
        plan.days[i],
        expectedDayNumber: i + 1,
      );
    }
  }

  // ==========================================================
  // Compare meal content independently of food order
  // and serving quantities.
  // ==========================================================

  static bool haveDuplicateMealContent(
      PlannedMeal first,
      PlannedMeal second,
      ) {
    final firstNames = first.foods
        .map(
          (food) => normalizeFoodName(food.name),
    )
        .where((name) => name.isNotEmpty)
        .toSet();

    final secondNames = second.foods
        .map(
          (food) => normalizeFoodName(food.name),
    )
        .where((name) => name.isNotEmpty)
        .toSet();

    if (firstNames.isEmpty ||
        secondNames.isEmpty) {
      return false;
    }

    return firstNames.length == secondNames.length &&
        firstNames.containsAll(secondNames);
  }

  // ==========================================================
  // Validate a replacement against its target
  // and all excluded meals.
  // ==========================================================

  static void validateReplacement(
      PlannedMeal replacement, {
        required String expectedMealType,
        required Iterable<PlannedMeal> excludedMeals,
      }) {
    validateMeal(
      replacement,
      expectedMealType: expectedMealType,
    );

    for (final excluded in excludedMeals) {
      if (haveDuplicateMealContent(
        replacement,
        excluded,
      )) {
        throw StateError(
          'The replacement duplicates an excluded meal.',
        );
      }
    }
  }

  // ==========================================================
  // Non-throwing validation helpers.
  // ==========================================================

  static bool isValidFood(PlannedFood food) {
    try {
      validateFood(food);
      return true;
    } on FormatException {
      return false;
    }
  }

  static bool isValidMeal(
      PlannedMeal meal, {
        String? expectedMealType,
      }) {
    try {
      validateMeal(
        meal,
        expectedMealType: expectedMealType,
      );

      return true;
    } on FormatException {
      return false;
    }
  }

  static bool isValidGeneratedPlan(
      MealPlanEntity plan,
      ) {
    try {
      validateGeneratedPlan(plan);
      return true;
    } on FormatException {
      return false;
    }
  }
}
