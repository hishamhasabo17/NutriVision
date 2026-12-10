
import 'package:nutrivision/features/food_analysis/domain/entities/food_item_entity.dart';
import 'package:nutrivision/features/meal_tracking/domain/entities/meal_entity.dart';
import 'package:nutrivision/features/meal_tracking/domain/repositories/meal_repository.dart';
import 'package:nutrivision/features/recommendations/domain/entities/recipe_entity.dart';

class UpdateMealUseCase {
  final MealRepository repository;

  const UpdateMealUseCase(this.repository);


  Future<MealEntity> addFood({
    required String mealId,
    required FoodItemEntity food,
    required double servingGrams,
  }) async {
    if (!servingGrams.isFinite || servingGrams <= 0) {
      throw ArgumentError.value(
        servingGrams,
        'servingGrams',
        'Serving amount must be finite and positive.',
      );
    }

    final repo = repository;

    final guard = repo is MealSessionGuard
        ? repo as MealSessionGuard
        : null;

    final session = guard?.captureSession();

    void checkSession() {
      guard?.ensureSession(session);
    }

    checkSession();

    final existing = await repository.getMealById(mealId);

    checkSession();

    if (existing != null) {
      final updated = await repository.addFoodToMeal(
        mealId: mealId,
        food: food,
        servingGrams: servingGrams,
      );

      checkSession();

      return updated;
    }

    final now = DateTime.now();
    final type = _typeFor(now);

    final start = DateTime(
      now.year,
      now.month,
      now.day,
    ).toUtc();

    final end = DateTime(
      now.year,
      now.month,
      now.day + 1,
    ).toUtc();

    final today = await repository.getMealsByDateRange(
      start,
      end,
    );

    checkSession();

    final sameType = today.where(
          (meal) => meal.mealType == type,
    );

    if (sameType.isNotEmpty) {
      final updated = await repository.addFoodToMeal(
        mealId: sameType.first.id,
        food: food,
        servingGrams: servingGrams,
      );

      checkSession();

      return updated;
    }

    final created = await repository.createMeal(
      MealEntity(
        id: '',
        name: type,
        mealType: type,
        timeLabel: _label(now),
        emoji: _emoji(type),
        items: [
          MealFoodItemEntity(
            food: food,
            servingGrams: servingGrams,
          ),
        ],
        loggedAt: now.toUtc(),
      ),
    );

    checkSession();

    return created;
  }


  static String _typeFor(DateTime t) =>
      t.hour < 11
          ? 'Breakfast'
          : t.hour < 16
          ? 'Lunch'
          : t.hour < 21
          ? 'Dinner'
          : 'Snacks';

  static String _label(DateTime t) {
    final h = t.hour % 12 == 0
        ? 12
        : t.hour % 12;

    final m = t.minute
        .toString()
        .padLeft(2, '0');

    return '$h:$m ${t.hour < 12 ? 'AM' : 'PM'}';
  }

  static String _emoji(String type) => switch (type) {
    'Breakfast' => '🥣',
    'Lunch' => '🍗',
    'Dinner' => '🍽️',
    _ => '🍎',
  };

  Future<MealEntity> removeFood({
    required String mealId,
    required String foodId,
  }) {
    return repository.removeFoodFromMeal(
      mealId: mealId,
      foodId: foodId,
    );
  }

  Future<MealEntity> updateInfo({
    required String mealId,
    required String name,
    required String mealType,
    required String timeLabel,
  }) {
    return repository.updateMealInfo(
      mealId: mealId,
      name: name,
      mealType: mealType,
      timeLabel: timeLabel,
    );
  }

  Future<MealEntity> scaleServings({
    required String mealId,
    required double multiplier,
  }) {
    return repository.scaleMealServings(
      mealId: mealId,
      multiplier: multiplier,
    );
  }

  Future<MealEntity> addRecipeToMealPlan(
      RecipeEntity recipe,
      ) {
    return repository.addRecipeToMealPlan(recipe);
  }

  Future<MealEntity> addPlannedMeal({
    required String id,
    required String name,
    required String mealType,
    required String emoji,
    required List<MealFoodItemEntity> items,
  }) {
    return repository.addPlannedMeal(
      id: id,
      name: name,
      mealType: mealType,
      emoji: emoji,
      items: items,
    );
  }


  Future<void> deleteMeal(String mealId) async {
    final normalizedId = mealId.trim();

    if (normalizedId.isEmpty) {
      throw ArgumentError.value(
        mealId,
        'mealId',
        'Meal ID must not be empty.',
      );
    }

    final repo = repository;

    final guard = repo is MealSessionGuard
        ? repo as MealSessionGuard
        : null;

    final session = guard?.captureSession();

    guard?.ensureSession(session);

    await repo.deleteMeal(normalizedId);

    guard?.ensureSession(session);
  }

}
