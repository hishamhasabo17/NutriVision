import 'dart:async';
import 'dart:convert';
import 'package:nutrivision/features/ai/domain/entities/meal_plan_entity.dart';
import 'package:nutrivision/features/ai/data/models/meal_plan_model.dart';
import 'package:nutrivision/features/ai/data/models/meal_plan_firestore_mapper.dart';
import 'package:nutrivision/features/food_analysis/data/datasources/food_mock_datasource.dart';
import 'package:nutrivision/features/food_analysis/domain/entities/food_item_entity.dart';
import 'package:nutrivision/features/meal_tracking/domain/entities/meal_entity.dart';
import 'package:nutrivision/features/recommendations/domain/entities/recipe_entity.dart';
import 'package:flutter/foundation.dart' show listEquals;
class MealMockDataSource {
  static const String defaultMealId = 'meal_grilled_chicken_bowl';

  final FoodMockDataSource foodDataSource;
  final StreamController<MealEntity> _mealUpdates =
      StreamController<MealEntity>.broadcast();

  Map<String, MealEntity>? _meals;

  final Map<String, MealEntity> _plannedMeals = {};

  final Map<String, RecipeEntity> _plannedRecipes = {};
  // Complete saved meal plan snapshots.
  final Map<String, MealPlanEntity> _savedPlans = {};

// Tracks meals belonging to atomically saved plans.
  final Map<String, String> _plannedMealOwners = {};

  final StreamController<Set<String>>
  _plannedRecipeUpdates =
  StreamController<Set<String>>.broadcast();

  Future<Map<String, MealEntity>>? _seedFuture;

  MealMockDataSource({required this.foodDataSource});

  Future<Map<String, MealEntity>> _ensureSeeded() async {
    final existing = _meals;

    if (existing != null) {
      return existing;
    }

    final pending = _seedFuture ??= _seedMeals();

    try {
      return await pending;
    } finally {
      if (identical(_seedFuture, pending)) {
        _seedFuture = null;
      }
    }
  }

  Future<Map<String, MealEntity>> _seedMeals() async {

    final chicken = await foodDataSource.getFoodById('food_chicken_breast');
    final rice = await foodDataSource.getFoodById('food_white_rice');
    final salad = await foodDataSource.getFoodById('food_salad');
    final oatmeal = await foodDataSource.getFoodById('food_protein_oatmeal');
    final banana = await foodDataSource.getFoodById('food_banana');

    final seeded = <String, MealEntity>{};

    if (chicken != null && rice != null && salad != null) {
      seeded[defaultMealId] = MealEntity(
        id: defaultMealId,
        name: 'Grilled Chicken Bowl',
        mealType: 'Lunch',
        timeLabel: '1:30 PM',
        emoji: '🍗',
        items: [
          MealFoodItemEntity(food: chicken, servingGrams: 200),
          MealFoodItemEntity(food: rice, servingGrams: 150),
          MealFoodItemEntity(food: salad, servingGrams: 120),
        ],
      );
    }

    if (oatmeal != null && banana != null) {
      seeded['meal_protein_oatmeal_breakfast'] = MealEntity(
        id: 'meal_protein_oatmeal_breakfast',
        name: 'Protein Oatmeal Bowl',
        mealType: 'Breakfast',
        timeLabel: '8:15 AM',
        emoji: '🥣',
        items: [
          MealFoodItemEntity(food: oatmeal, servingGrams: 250),
          MealFoodItemEntity(food: banana, servingGrams: 118),
        ],
      );
    }

    _meals = seeded;
    return _meals!;
  }

  Stream<MealEntity> watchMeal(String mealId) {
    return _mealUpdates.stream.where((meal) => meal.id == mealId);
  }

  Future<MealEntity?> getMealById(String mealId) async {
    final meals = await _ensureSeeded();
    return meals[mealId];
  }

  Future<List<MealEntity>> getMeals() async {
    final meals = await _ensureSeeded();
    return meals.values.toList();
  }

  Future<MealEntity> addFoodToMeal({
    required String mealId,
    required FoodItemEntity food,
    required double servingGrams,
  }) async {
    final meals = await _ensureSeeded();
    final meal = meals[mealId];

if (meal == null) {
  throw StateError('Meal $mealId not found.');
}
    final updatedItems = List<MealFoodItemEntity>.from(meal.items);

    final existingIndex = updatedItems.indexWhere(
      (item) => item.food.id == food.id,
    );
    if (existingIndex >= 0) {
      final existing = updatedItems[existingIndex];
      if (existing.food.servingUnit != food.servingUnit) {
        throw StateError(
          'Cannot merge food portions with different serving units.',
        );
      }
      updatedItems[existingIndex] = existing.copyWith(
        servingGrams: existing.servingGrams + servingGrams,
      );
    } else {
      updatedItems.add(
        MealFoodItemEntity(food: food, servingGrams: servingGrams),
      );
    }

    final updatedMeal = meal.copyWith(items: updatedItems);
    meals[updatedMeal.id] = updatedMeal;
    _mealUpdates.add(updatedMeal);
    return updatedMeal;
  }

  Future<MealEntity> removeFoodFromMeal({
    required String mealId,
    required String foodId,
  }) async {
    final meals = await _ensureSeeded();
    final meal = meals[mealId];

if (meal == null) {
  throw StateError('Meal $mealId not found.');
}
    final updatedItems = meal.items
        .where((item) => item.food.id != foodId)
        .toList();

    final updatedMeal = meal.copyWith(items: updatedItems);
    meals[updatedMeal.id] = updatedMeal;
    _mealUpdates.add(updatedMeal);
    return updatedMeal;
  }

  Future<MealEntity> updateMealInfo({
    required String mealId,
    required String name,
    required String mealType,
    required String timeLabel,
  }) async {
    final meals = await _ensureSeeded();
    final meal = meals[mealId];

if (meal == null) {
  throw StateError('Meal $mealId not found.');
}
    final updatedMeal = meal.copyWith(
      name: name,
      mealType: mealType,
      timeLabel: timeLabel,
    );
    meals[updatedMeal.id] = updatedMeal;
    _mealUpdates.add(updatedMeal);
    return updatedMeal;
  }

  Future<MealEntity> scaleMealServings({
    required String mealId,
    required double multiplier,
  }) async {
    final meals = await _ensureSeeded();
    final meal = meals[mealId];

if (meal == null) {
  throw StateError('Meal $mealId not found.');
}
    final scaledItems = meal.items.map((item) {
      final newGrams = (item.servingGrams * multiplier).clamp(10, 2000);
      return item.copyWith(servingGrams: newGrams.toDouble());
    }).toList();

    final updatedMeal = meal.copyWith(items: scaledItems);
    meals[updatedMeal.id] = updatedMeal;
    _mealUpdates.add(updatedMeal);
    return updatedMeal;
  }



  Future<MealEntity> addRecipeToMealPlan(
      RecipeEntity recipe,
      ) async {
    if (recipe.id.trim().isEmpty ||
        recipe.id != recipe.id.trim() ||
        recipe.title.trim().isEmpty) {
      throw ArgumentError(
        'Invalid planned recipe identity.',
      );
    }

    if (recipe.calories < 0 ||
        recipe.proteinGrams < 0 ||
        recipe.carbsGrams < 0 ||
        recipe.fatGrams < 0 ||
        !recipe.rating.isFinite ||
        recipe.rating < 0 ||
        recipe.rating > 5) {
      throw ArgumentError(
        'Invalid planned recipe nutrition or rating.',
      );
    }

    final mealId = 'meal_plan_${recipe.id}';

    final existing = _plannedMeals[mealId];

    // Repeated requests must not create duplicate meals.

    if (existing != null) {
      final savedRecipe = _plannedRecipes[recipe.id];

      if (savedRecipe == null ||
          !_hasSameRecipeContent(savedRecipe, recipe)) {
        throw StateError(
          'Planned recipe identity conflict.',
        );
      }

      return existing;
    }

    // Preserve the original recipe content.

    final snapshot = RecipeEntity(
      id: recipe.id,
      title: recipe.title,
      description: recipe.description,
      emoji: recipe.emoji,
      isAiGenerated: recipe.isAiGenerated,
      rating: recipe.rating,
      calories: recipe.calories,
      proteinGrams: recipe.proteinGrams,
      carbsGrams: recipe.carbsGrams,
      fatGrams: recipe.fatGrams,
      prepTimeLabel: recipe.prepTimeLabel,
      difficulty: recipe.difficulty,
      ingredients: List<String>.unmodifiable(
        recipe.ingredients,
      ),
      steps: List<String>.unmodifiable(
        recipe.steps,
      ),
    );

    // Match the live repository's compatibility result.
    // Planned recipes are not consumed meals.

    final plannedMeal = MealEntity(
      id: mealId,
      name: snapshot.title,
      mealType: 'Planned Meal',
      timeLabel: 'Today',
      emoji: snapshot.emoji,
      items: const [],
      createdAt: DateTime.now(),
    );

    _plannedRecipes[snapshot.id] = snapshot;

    _plannedMeals[mealId] = plannedMeal;

    _emitPlannedRecipeIds();

    return plannedMeal;
  }


  Future<MealEntity> createMeal(MealEntity meal) async {
    final meals = await _ensureSeeded();
    final id = meal.id.isEmpty
        ? 'meal_${DateTime.now().microsecondsSinceEpoch}'
        : meal.id;
    final created = meal.copyWith(
      id: id,
      loggedAt: meal.loggedAt ?? DateTime.now().toUtc(),
    );
    meals[id] = created;
    _mealUpdates.add(created);
    return created;
  }


// ============================================================
// Delete a complete locally saved meal plan.
//
// Remove only the generated meals owned by that plan.
// Consumed meals and independently planned recipes
// must remain untouched.
// ============================================================

  Future<void> deleteSavedMealPlan(
      String planId,
      ) async {
    if (planId.trim().isEmpty ||
        planId != planId.trim() ||
        planId.contains('/') ||
        planId == '.' ||
        planId == '..' ||
        planId.startsWith('recipe_') ||
        (planId.startsWith('__') &&
            planId.endsWith('__')) ||
        utf8.encode(planId).length > 1500) {
      throw ArgumentError(
        'Invalid meal plan identity.',
      );
    }

    final existing = _savedPlans[planId];

    if (existing == null) {
      return;
    }

    final ownedMealIds = _plannedMealOwners.entries
        .where(
          (entry) => entry.value == planId,
    )
        .map(
          (entry) => entry.key,
    )
        .toList(growable: false);

    // Commit the complete local deletion without
    // asynchronous gaps between mutations.

    for (final mealId in ownedMealIds) {
      _plannedMeals.remove(mealId);
      _plannedMealOwners.remove(mealId);
    }

    _savedPlans.remove(planId);
  }


  Future<void> deleteMeal(String mealId) async {
    final meals = await _ensureSeeded();
    final removedMeal = meals.remove(mealId);

    if (removedMeal != null) {
      _mealUpdates.add(removedMeal);
    }
  }

  Future<List<MealEntity>> getMealsByDateRange(
      DateTime startUtc,
      DateTime endUtc,
      ) async {
    final meals = await _ensureSeeded();
    return meals.values.where((m) {
      final t = m.loggedAt;
      if (t == null) return false;
      return !t.isBefore(startUtc) && t.isBefore(endUtc);
    }).toList();
  }

  Stream<List<MealEntity>> watchMealsByDateRange(
      DateTime startUtc,
      DateTime endUtc,
      ) async* {
    yield await getMealsByDateRange(startUtc, endUtc);
    await for (final _ in _mealUpdates.stream) {
      yield await getMealsByDateRange(startUtc, endUtc);
    }
  }



  Future<MealEntity> addPlannedMeal({
    required String id,
    required String name,
    required String mealType,
    required String emoji,
    required List<MealFoodItemEntity> items,
  }) async {
    // ========================================================
    // Validate meal identity.
    // ========================================================

    if (id.trim().isEmpty ||
        id != id.trim() ||
        name.trim().isEmpty) {
      throw ArgumentError(
        'Invalid planned meal identity.',
      );
    }

    // ========================================================
    // Protect meals belonging to saved complete plans.
    // ========================================================

    if (_plannedMealOwners.containsKey(id)) {
      throw StateError(
        'Cannot modify a meal belonging '
            'to a saved meal plan.',
      );
    }

    // ========================================================
    // Protect planned recipe identities.
    // ========================================================

    if (_plannedRecipes.containsKey(
      id.startsWith('meal_plan_')
          ? id.substring('meal_plan_'.length)
          : id,
    )) {
      throw StateError(
        'Planned meal conflicts with a saved recipe.',
      );
    }

    // ========================================================
    // Validate serving amounts.
    // ========================================================

    for (final item in items) {
      if (!item.servingGrams.isFinite ||
          item.servingGrams <= 0) {
        throw ArgumentError(
          'Invalid planned meal serving amount.',
        );
      }
    }

    final existing = _plannedMeals[id];

    // ========================================================
    // Preserve legacy behavior for independently
    // stored planned meals.
    // ========================================================

    final plannedMeal = MealEntity(
      id: id,

      name: name,

      mealType: mealType,

      timeLabel: 'Today',

      emoji: emoji,

      items: List<MealFoodItemEntity>.unmodifiable(
        items,
      ),

      createdAt:
      existing?.createdAt ?? DateTime.now(),
    );

    _plannedMeals[id] = plannedMeal;

    return plannedMeal;
  }



// ==========================================================
// Atomic local meal plan persistence.
// ==========================================================

  Future<int> saveMealPlan(
      MealPlanEntity plan,
      ) async {
    // ========================================================
    // Validate and freeze the complete plan.
    // ========================================================

    final snapshot = MealPlanModel.snapshot(plan);

    _validateLocalPlanId(snapshot.id);

    // ========================================================
    // Check whether the plan already exists.
    // ========================================================

    final existingPlan = _savedPlans[snapshot.id];

    if (existingPlan != null) {
      if (!_hasSameMealPlanContent(
        existingPlan,
        snapshot,
      )) {
        throw StateError(
          'Meal plan identity conflict.',
        );
      }

      // The same plan has already been saved.
      // Return its meal count without additional writes.

      return existingPlan.mealCount;
    }

    // ========================================================
    // Prepare all meals before modifying local storage.
    // ========================================================

    final preparedMeals = <String, MealEntity>{};

    final preparedOwners = <String, String>{};

    final savedAt = DateTime.now();

    for (final day in snapshot.days) {
      for (final meal in day.meals) {
        // ----------------------------------------------------
        // Create a deterministic meal identity.
        // ----------------------------------------------------

        final mealId = _plannedMealId(
          planId: snapshot.id,

          dayNumber: day.dayNumber,

          mealType: meal.normalizedType,
        );

        // ----------------------------------------------------
        // Reject duplicate meal identities.
        // ----------------------------------------------------

        if (preparedMeals.containsKey(mealId)) {
          throw StateError(
            'Duplicate meal identity inside the plan.',
          );
        }

        // ----------------------------------------------------
        // Protect existing planned meals.
        // ----------------------------------------------------

        if (_plannedMeals.containsKey(mealId) ||
            _plannedMealOwners.containsKey(mealId)) {
          throw StateError(
            'Planned meal identity conflict.',
          );
        }

        // ----------------------------------------------------
        // Protect saved recipes.
        // ----------------------------------------------------

        final recipeId = mealId.substring(
          'meal_plan_'.length,
        );

        if (_plannedRecipes.containsKey(recipeId)) {
          throw StateError(
            'Planned meal conflicts with a saved recipe.',
          );
        }

        // ----------------------------------------------------
        // Convert food servings into immutable meal items.
        // ----------------------------------------------------

        final items = <MealFoodItemEntity>[
          for (
          var index = 0;
          index < meal.foods.length;
          index++
          )
            _plannedFoodToMealItem(
              food: meal.foods[index],

              mealId: mealId,

              foodIndex: index,
            ),
        ];

        // ----------------------------------------------------
        // Prepare the complete planned meal snapshot.
        // ----------------------------------------------------

        final plannedMeal = MealEntity(
          id: mealId,

          name: meal.foods
              .map((food) => food.name)
              .join(', '),

          mealType: 'Planned Meal',

          timeLabel: 'Today',

          emoji: _plannedMealEmoji(
            meal.normalizedType,
          ),

          items: List<MealFoodItemEntity>.unmodifiable(
            items,
          ),

          createdAt: savedAt,
        );

        preparedMeals[mealId] = plannedMeal;

        preparedOwners[mealId] = snapshot.id;
      }
    }

    // ========================================================
    // Verify that every meal was prepared successfully.
    // ========================================================

    if (preparedMeals.isEmpty ||
        preparedMeals.length != snapshot.mealCount ||
        preparedOwners.length != snapshot.mealCount) {
      throw StateError(
        'Incomplete meal plan preparation.',
      );
    }

    // ========================================================
    // Commit the complete plan.
    //
    // No asynchronous operations occur between validation
    // and these in-memory writes.
    //
    // All potentially failing validation and conversion
    // operations have already completed.
    // ========================================================

    _plannedMeals.addAll(preparedMeals);

    _plannedMealOwners.addAll(preparedOwners);

    _savedPlans[snapshot.id] = snapshot;

    return snapshot.mealCount;
  }

// ==========================================================
// Read complete locally saved plans.
// ==========================================================

  Future<List<MealPlanEntity>> getSavedMealPlans() async {
    final plans = _savedPlans.values.toList();

    plans.sort((first, second) {
      final dateComparison =
      second.createdAt.compareTo(
        first.createdAt,
      );

      if (dateComparison != 0) {
        return dateComparison;
      }

      return first.id.compareTo(second.id);
    });

    return List<MealPlanEntity>.unmodifiable(
      plans,
    );
  }

// ==========================================================
// Read one exact saved meal plan.
// ==========================================================

  Future<MealPlanEntity?> getSavedMealPlanById(
      String planId,
      ) async {
    return _savedPlans[planId];
  }

// ==========================================================
// Validate local meal plan identity.
// ==========================================================

  static void _validateLocalPlanId(
      String planId,
      ) {
    if (planId.trim().isEmpty ||
        planId != planId.trim() ||
        planId.contains('/') ||
        planId == '.' ||
        planId == '..' ||
        planId.startsWith('recipe_') ||
        (
            planId.startsWith('__') &&
                planId.endsWith('__')
        ) ||
        utf8.encode(planId).length > 1500) {
      throw ArgumentError(
        'Invalid local meal plan identity.',
      );
    }
  }

// ==========================================================
// Compare saved meal plan content.
//
// Match the remote persistence semantics by comparing
// planned calendar dates rather than creation times.
// ==========================================================

  static bool _hasSameMealPlanContent(
      MealPlanEntity first,
      MealPlanEntity second,
      ) {
    if (first.id != second.id ||
        first.title != second.title ||
        first.dayCount != second.dayCount ||
        first.mealCount != second.mealCount) {
      return false;
    }

    final firstDate = DateTime.utc(
      first.createdAt.year,

      first.createdAt.month,

      first.createdAt.day,
    );

    final secondDate = DateTime.utc(
      second.createdAt.year,

      second.createdAt.month,

      second.createdAt.day,
    );

    if (!firstDate.isAtSameMomentAs(secondDate)) {
      return false;
    }

    return MealPlanFirestoreMapper.haveSameDays(
      first.days,

      second.days,
    );
  }

// ==========================================================
// Generate deterministic planned meal identities.
// ==========================================================

  static String _plannedMealId({
    required String planId,
    required int dayNumber,
    required String mealType,
  }) {
    final encodedPlanId = base64Url
        .encode(
      utf8.encode(planId),
    )
        .replaceAll('=', '');

    return 'meal_plan_batch_'
        '${encodedPlanId}_'
        'd${dayNumber}_'
        '$mealType';
  }

// ==========================================================
// Convert planned food nutrition into per-100g values.
// ==========================================================

  static MealFoodItemEntity _plannedFoodToMealItem({
    required PlannedFood food,
    required String mealId,
    required int foodIndex,
  }) {
    if (!food.isValid) {
      throw ArgumentError(
        'Invalid planned food.',
      );
    }

    final grams = food.grams;

    double per100(num total) {
      final converted = total / grams * 100;

      if (!converted.isFinite ||
          converted < 0) {
        throw const FormatException(
          'Invalid converted food nutrition.',
        );
      }

      return converted;
    }

    final caloriesPer100g = per100(
      food.calories,
    );

    final proteinPer100g = per100(
      food.proteinGrams,
    );

    final carbsPer100g = per100(
      food.carbsGrams,
    );

    final fatPer100g = per100(
      food.fatGrams,
    );

    // Unique food identity within the selected meal.
    //
    // Do not rely on food-name slugs because different
    // foods can have identical normalized names.

    final foodId = '${mealId}_food_$foodIndex';

    return MealFoodItemEntity(
      food: FoodItemEntity(
        id: foodId,

        name: food.name,

        preparation: '',

        emoji: '🍽️',

        category: 'Meal plan',

        servingLabel: '$grams g',

        defaultServingGrams: grams,

        caloriesPer100g: caloriesPer100g,

        proteinPer100g: proteinPer100g,

        carbsPer100g: carbsPer100g,

        fatPer100g: fatPer100g,

        source: FoodSource.manual,
      ),

      servingGrams: grams,
    );
  }

// ==========================================================
// Planned meal presentation emoji.
// ==========================================================

  static String _plannedMealEmoji(
      String type,
      ) {
    switch (type.trim().toLowerCase()) {
      case 'breakfast':
        return '🥣';

      case 'lunch':
        return '🍗';

      case 'dinner':
        return '🐟';

      case 'snack':
      case 'snacks':
        return '🍎';

      default:
        return '🍽️';
    }
  }


  Future<List<MealEntity>> getPlannedMeals() async {
    return List<MealEntity>.unmodifiable(
      _plannedMeals.values,
    );
  }

  Future<MealEntity?> getPlannedMealById(
      String id,
      ) async {
    return _plannedMeals[id];
  }

  Future<List<RecipeEntity>> getPlannedRecipes() async {
    return List<RecipeEntity>.unmodifiable(
      _plannedRecipes.values,
    );
  }

  Future<RecipeEntity?> getPlannedRecipeById(
      String recipeId,
      ) async {
    return _plannedRecipes[recipeId];
  }

  static bool _hasSameRecipeContent(
      RecipeEntity first,
      RecipeEntity second,
      ) {
    return first.id == second.id &&
        first.title == second.title &&
        first.description == second.description &&
        first.emoji == second.emoji &&
        first.isAiGenerated == second.isAiGenerated &&
        first.rating == second.rating &&
        first.calories == second.calories &&
        first.proteinGrams == second.proteinGrams &&
        first.carbsGrams == second.carbsGrams &&
        first.fatGrams == second.fatGrams &&
        first.prepTimeLabel == second.prepTimeLabel &&
        first.difficulty == second.difficulty &&
        listEquals(
          first.ingredients,
          second.ingredients,
        ) &&
        listEquals(
          first.steps,
          second.steps,
        );
  }

  Set<String> _currentPlannedRecipeIds() {
    return Set<String>.unmodifiable(
      _plannedRecipes.keys,
    );
  }

  void _emitPlannedRecipeIds() {
    if (_plannedRecipeUpdates.isClosed) {
      return;
    }

    _plannedRecipeUpdates.add(
      _currentPlannedRecipeIds(),
    );
  }

  Stream<Set<String>> watchPlannedRecipeIds() {
    return Stream<Set<String>>.multi(
          (controller) {
        final subscription =
        _plannedRecipeUpdates.stream.listen(
          controller.add,
          onError: controller.addError,
          onDone: controller.close,
        );

        controller.onCancel = subscription.cancel;

        // Emit the existing saved recipe IDs immediately.

        controller.add(
          _currentPlannedRecipeIds(),
        );
      },
    );
  }

}
