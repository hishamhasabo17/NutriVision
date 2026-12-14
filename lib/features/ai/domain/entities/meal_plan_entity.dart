
class PlannedFood {
  final String name;

  final double grams;

  final int calories;

  final double proteinGrams;

  final double carbsGrams;

  final double fatGrams;

  const PlannedFood({
    required this.name,
    required this.grams,
    required this.calories,
    required this.proteinGrams,
    required this.carbsGrams,
    required this.fatGrams,
  });

  // ==========================================================
  // Food validation.
  // ==========================================================

  bool get isValid =>
      name.trim().isNotEmpty &&
          grams.isFinite &&
          grams > 0 &&
          calories >= 0 &&
          proteinGrams.isFinite &&
          proteinGrams >= 0 &&
          carbsGrams.isFinite &&
          carbsGrams >= 0 &&
          fatGrams.isFinite &&
          fatGrams >= 0;
}

class PlannedMeal {
  final String type;

  final List<PlannedFood> foods;

  const PlannedMeal({
    required this.type,
    required this.foods,
  });

  // ==========================================================
  // Meal identity.
  // ==========================================================

  String get normalizedType {
    final value = type.trim().toLowerCase();

    return value == 'snacks'
        ? 'snack'
        : value;
  }

  bool get hasSupportedType =>
      const <String>{
        'breakfast',
        'lunch',
        'dinner',
        'snack',
      }.contains(normalizedType);

  // ==========================================================
  // Meal nutrition totals.
  // ==========================================================

  int get calories =>
      foods.fold<int>(
        0,
            (sum, food) => sum + food.calories,
      );

  double get proteinGrams =>
      foods.fold<double>(
        0,
            (sum, food) => sum + food.proteinGrams,
      );

  double get carbsGrams =>
      foods.fold<double>(
        0,
            (sum, food) => sum + food.carbsGrams,
      );

  double get fatGrams =>
      foods.fold<double>(
        0,
            (sum, food) => sum + food.fatGrams,
      );

  int get foodCount =>
      foods.length;

  bool get hasFoods =>
      foods.isNotEmpty;

  // ==========================================================
  // Meal validation.
  // ==========================================================

  bool get isValid =>
      hasSupportedType &&
          hasFoods &&
          foods.every((food) => food.isValid) &&
          proteinGrams.isFinite &&
          carbsGrams.isFinite &&
          fatGrams.isFinite;
}

class PlannedDay {
  final int dayNumber;

  final List<PlannedMeal> meals;

  const PlannedDay({
    required this.dayNumber,
    required this.meals,
  });

  // ==========================================================
  // Daily nutrition totals.
  // ==========================================================

  int get calories =>
      meals.fold<int>(
        0,
            (sum, meal) => sum + meal.calories,
      );

  double get proteinGrams =>
      meals.fold<double>(
        0,
            (sum, meal) => sum + meal.proteinGrams,
      );

  double get carbsGrams =>
      meals.fold<double>(
        0,
            (sum, meal) => sum + meal.carbsGrams,
      );

  double get fatGrams =>
      meals.fold<double>(
        0,
            (sum, meal) => sum + meal.fatGrams,
      );

  int get mealCount =>
      meals.length;

  int get foodCount =>
      meals.fold<int>(
        0,
            (sum, meal) => sum + meal.foodCount,
      );

  bool get hasMeals =>
      meals.isNotEmpty;

  // ==========================================================
  // Prevent duplicate meal slots.
  // ==========================================================

  bool get hasUniqueMealTypes {
    final seenTypes = <String>{};

    for (final meal in meals) {
      if (!seenTypes.add(meal.normalizedType)) {
        return false;
      }
    }

    return true;
  }

  // ==========================================================
  // Day validation.
  // ==========================================================

  bool get isValid =>
      dayNumber > 0 &&
          hasMeals &&
          hasUniqueMealTypes &&
          meals.every((meal) => meal.isValid) &&
          proteinGrams.isFinite &&
          carbsGrams.isFinite &&
          fatGrams.isFinite;
}

class MealPlanEntity {
  final String id;

  final String title;

  final List<PlannedDay> days;

  final DateTime createdAt;

  const MealPlanEntity({
    required this.id,
    required this.title,
    required this.days,
    required this.createdAt,
  });

  // ==========================================================
  // Plan structure.
  // ==========================================================

  int get dayCount =>
      days.length;

  int get mealCount =>
      days.fold<int>(
        0,
            (sum, day) => sum + day.mealCount,
      );

  int get foodCount =>
      days.fold<int>(
        0,
            (sum, day) => sum + day.foodCount,
      );

  bool get hasDays =>
      days.isNotEmpty;

  bool get hasMeals =>
      days.any((day) => day.hasMeals);

  // ==========================================================
  // Nutrition totals for the complete plan.
  // ==========================================================

  int get totalCalories =>
      days.fold<int>(
        0,
            (sum, day) => sum + day.calories,
      );

  double get totalProteinGrams =>
      days.fold<double>(
        0,
            (sum, day) => sum + day.proteinGrams,
      );

  double get totalCarbsGrams =>
      days.fold<double>(
        0,
            (sum, day) => sum + day.carbsGrams,
      );

  double get totalFatGrams =>
      days.fold<double>(
        0,
            (sum, day) => sum + day.fatGrams,
      );

  // ==========================================================
  // Average nutrition per planned day.
  // ==========================================================

  double get averageDailyCalories =>
      dayCount == 0
          ? 0.0
          : totalCalories / dayCount;

  double get averageDailyProteinGrams =>
      dayCount == 0
          ? 0.0
          : totalProteinGrams / dayCount;

  double get averageDailyCarbsGrams =>
      dayCount == 0
          ? 0.0
          : totalCarbsGrams / dayCount;

  double get averageDailyFatGrams =>
      dayCount == 0
          ? 0.0
          : totalFatGrams / dayCount;

  // ==========================================================
  // Day identity validation.
  // ==========================================================

  bool get hasSequentialDays {
    for (var i = 0; i < days.length; i++) {
      if (days[i].dayNumber != i + 1) {
        return false;
      }
    }

    return true;
  }

  // ==========================================================
  // Retrieve a day using its exact day number.
  // ==========================================================

  PlannedDay? getDay(int dayNumber) {
    for (final day in days) {
      if (day.dayNumber == dayNumber) {
        return day;
      }
    }

    return null;
  }

  // ==========================================================
  // Complete structural validation.
  // ==========================================================

  bool get isValid =>
      id.trim().isNotEmpty &&
          id == id.trim() &&
          !id.contains('/') &&
          id != '.' &&
          id != '..' &&
          !id.startsWith('recipe_') &&
          title.trim().isNotEmpty &&
          hasDays &&
          hasSequentialDays &&
          days.every((day) => day.isValid) &&
          totalProteinGrams.isFinite &&
          totalCarbsGrams.isFinite &&
          totalFatGrams.isFinite;
}
