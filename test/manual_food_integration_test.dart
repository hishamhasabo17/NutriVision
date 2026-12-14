
import 'package:flutter_test/flutter_test.dart';

import 'package:nutrivision/features/food_analysis/domain/entities/food_item_entity.dart';
import 'package:nutrivision/features/food_analysis/domain/entities/manual_food_input.dart';
import 'package:nutrivision/features/food_analysis/data/models/food_item_model.dart';

import 'package:nutrivision/features/favorites/domain/entities/favorite_item_entity.dart';
import 'package:nutrivision/features/favorites/data/models/favorite_item_model.dart';

import 'package:nutrivision/features/meal_tracking/domain/entities/meal_entity.dart';
import 'package:nutrivision/features/meal_tracking/data/models/meal_model.dart';

import 'package:nutrivision/core/services/food_image_service.dart';

FoodItemEntity createManualFood({
  String id = 'manual_sandwich',
  String name = 'Homemade sandwich',
  double servingAmount = 150,
  ServingUnit servingUnit = ServingUnit.grams,
  double calories = 350,
  double protein = 25,
  double carbs = 40,
  double fat = 10,
  double? fiber = 3,
  double? sugar = 6,
}) {
  return ManualFoodInput(
    name: name,
    servingAmount: servingAmount,
    servingUnit: servingUnit,
    calories: calories,
    protein: protein,
    carbs: carbs,
    fat: fat,
    fiber: fiber,
    sugar: sugar,
  ).toEntity(id: id);
}

FavoriteItemEntity createFavorite(
    FoodItemEntity food,
    ) {
  return FavoriteItemEntity(
    id: food.id,
    type: FavoriteType.food,
    title: food.name,
    subtitle: '${food.defaultCalories} kcal',
    emoji: food.emoji,
    calories: food.defaultCalories,
    proteinGrams: food.defaultProtein,
    imageUrl: food.imageUrl,
    foodSnapshot: food,
  );
}

MealEntity createMeal(
    List<MealFoodItemEntity> items,
    ) {
  return MealEntity(
    id: 'meal_manual_test',
    name: 'Lunch',
    mealType: 'Lunch',
    timeLabel: '1:00 PM',
    emoji: '🍽️',
    items: items,
    loggedAt: DateTime.utc(2026, 1, 1, 13),
  );
}

void main() {
  // --------------------------------------------------
  // Manual food model persistence.
  // --------------------------------------------------

  group('Manual Food Model Integration', () {
    test('preserves identity after JSON round trip', () {
      final food = createManualFood();

      final restored = FoodItemModel.fromJson(
        FoodItemModel.fromEntity(food).toJson(),
      );

      expect(restored.id, food.id);
      expect(restored.name, food.name);
      expect(restored.source, FoodSource.manual);
      expect(restored.externalId, isNull);
      expect(restored.barcode, isNull);
    });

    test('preserves exact nutrition values', () {
      final food = createManualFood();

      final restored = FoodItemModel.fromJson(
        FoodItemModel.fromEntity(food).toJson(),
      );

      expect(
        restored.caloriesPer100g,
        closeTo(food.caloriesPer100g, 0.000001),
      );

      expect(
        restored.proteinPer100g,
        closeTo(food.proteinPer100g, 0.000001),
      );

      expect(
        restored.carbsPer100g,
        closeTo(food.carbsPer100g, 0.000001),
      );

      expect(
        restored.fatPer100g,
        closeTo(food.fatPer100g, 0.000001),
      );
    });

    test('preserves liquid serving units', () {
      final food = createManualFood(
        id: 'manual_drink',
        name: 'Homemade drink',
        servingAmount: 250,
        servingUnit: ServingUnit.milliliters,
      );

      final restored = FoodItemModel.fromJson(
        FoodItemModel.fromEntity(food).toJson(),
      );

      expect(
        restored.servingUnit,
        ServingUnit.milliliters,
      );

      expect(restored.isLiquid, isTrue);
      expect(restored.defaultServingAmount, 250);
    });

    test('preserves unavailable optional nutrients', () {
      final food = createManualFood(
        fiber: null,
        sugar: null,
      );

      final restored = FoodItemModel.fromJson(
        FoodItemModel.fromEntity(food).toJson(),
      );

      expect(restored.hasFiberData, isFalse);
      expect(restored.hasSugarData, isFalse);
    });

    test('preserves explicit zero optional nutrients', () {
      final food = createManualFood(
        fiber: 0,
        sugar: 0,
      );

      final restored = FoodItemModel.fromJson(
        FoodItemModel.fromEntity(food).toJson(),
      );

      expect(restored.hasFiberData, isTrue);
      expect(restored.hasSugarData, isTrue);

      expect(restored.fiberPer100g, 0);
      expect(restored.sugarPer100g, 0);
    });

    test('preserves Arabic manual food names', () {
      final food = createManualFood(
        name: 'ساندوتش دجاج منزلي',
      );

      final restored = FoodItemModel.fromJson(
        FoodItemModel.fromEntity(food).toJson(),
      );

      expect(
        restored.name,
        'ساندوتش دجاج منزلي',
      );
    });
  });

  // --------------------------------------------------
  // Favorites integration.
  // --------------------------------------------------

  group('Manual Food Favorites Integration', () {
    test('preserves manual food snapshot', () {
      final food = createManualFood();

      final favorite = createFavorite(food);

      final restored = FavoriteItemModel.fromJson(
        FavoriteItemModel.fromEntity(
          favorite,
        ).toJson(),
      );

      expect(restored.hasFoodSnapshot, isTrue);
      expect(restored.id, food.id);

      expect(
        restored.foodSnapshot!.source,
        FoodSource.manual,
      );

      expect(
        restored.foodSnapshot!.name,
        food.name,
      );
    });

    test('preserves exact nutrition in favorites', () {
      final food = createManualFood();

      final restored = FavoriteItemModel.fromJson(
        FavoriteItemModel.fromEntity(
          createFavorite(food),
        ).toJson(),
      );

      final snapshot = restored.foodSnapshot!;

      expect(
        snapshot.exactCaloriesForGrams(150),
        closeTo(350, 0.000001),
      );

      expect(
        snapshot.exactProteinForGrams(150),
        closeTo(25, 0.000001),
      );

      expect(
        snapshot.exactCarbsForGrams(150),
        closeTo(40, 0.000001),
      );

      expect(
        snapshot.exactFatForGrams(150),
        closeTo(10, 0.000001),
      );
    });

    test('preserves milliliters in favorite snapshot', () {
      final food = createManualFood(
        id: 'manual_drink',
        servingAmount: 250,
        servingUnit: ServingUnit.milliliters,
      );

      final restored = FavoriteItemModel.fromJson(
        FavoriteItemModel.fromEntity(
          createFavorite(food),
        ).toJson(),
      );

      expect(
        restored.foodSnapshot!.servingUnit,
        ServingUnit.milliliters,
      );

      expect(
        restored.foodSnapshot!.defaultServingAmount,
        250,
      );
    });

    test('preserves missing fiber and sugar in favorites', () {
      final food = createManualFood(
        fiber: null,
        sugar: null,
      );

      final restored = FavoriteItemModel.fromJson(
        FavoriteItemModel.fromEntity(
          createFavorite(food),
        ).toJson(),
      );

      expect(
        restored.foodSnapshot!.hasFiberData,
        isFalse,
      );

      expect(
        restored.foodSnapshot!.hasSugarData,
        isFalse,
      );
    });

    test('does not confuse manual and external IDs', () {
      final first = createManualFood(
        id: 'manual_first',
        name: 'Chicken breast',
      );

      final second = createManualFood(
        id: 'manual_second',
        name: 'Chicken breast',
        calories: 500,
      );

      final firstFavorite = createFavorite(first);
      final secondFavorite = createFavorite(second);

      expect(
        firstFavorite.id,
        isNot(secondFavorite.id),
      );

      expect(
        firstFavorite.foodSnapshot!.caloriesPer100g,
        isNot(
          secondFavorite.foodSnapshot!.caloriesPer100g,
        ),
      );
    });
  });

  // --------------------------------------------------
  // Meal item integration.
  // --------------------------------------------------

  group('Manual Food Meal Item Integration', () {
    test('calculates original serving nutrition', () {
      final item = MealFoodItemEntity(
        food: createManualFood(),
        servingGrams: 150,
      );

      expect(
        item.exactCalories,
        closeTo(350, 0.000001),
      );

      expect(
        item.exactProtein,
        closeTo(25, 0.000001),
      );

      expect(
        item.exactCarbs,
        closeTo(40, 0.000001),
      );

      expect(
        item.exactFat,
        closeTo(10, 0.000001),
      );
    });

    test('calculates doubled serving nutrition', () {
      final item = MealFoodItemEntity(
        food: createManualFood(),
        servingGrams: 300,
      );

      expect(
        item.exactCalories,
        closeTo(700, 0.000001),
      );

      expect(
        item.exactProtein,
        closeTo(50, 0.000001),
      );
    });

    test('calculates half serving nutrition', () {
      final item = MealFoodItemEntity(
        food: createManualFood(),
        servingGrams: 75,
      );

      expect(
        item.exactCalories,
        closeTo(175, 0.000001),
      );

      expect(
        item.exactProtein,
        closeTo(12.5, 0.000001),
      );
    });

    test('preserves decimal serving amounts', () {
      final item = MealFoodItemEntity(
        food: createManualFood(),
        servingGrams: 125.5,
      );

      final restored = MealFoodItemModel.fromJson(
        MealFoodItemModel.fromEntity(item).toJson(),
      );

      expect(restored.servingAmount, 125.5);

      expect(
        restored.exactCalories,
        closeTo(item.exactCalories, 0.000001),
      );
    });

    test('preserves food identity inside meal item', () {
      final item = MealFoodItemEntity(
        food: createManualFood(),
        servingGrams: 150,
      );

      final restored = MealFoodItemModel.fromJson(
        MealFoodItemModel.fromEntity(item).toJson(),
      );

      expect(
        restored.food.id,
        'manual_sandwich',
      );

      expect(
        restored.food.source,
        FoodSource.manual,
      );
    });

    test('separates liquid volume from food weight', () {
      final item = MealFoodItemEntity(
        food: createManualFood(
          id: 'manual_drink',
          servingUnit: ServingUnit.milliliters,
          servingAmount: 250,
        ),
        servingGrams: 250,
      );

      expect(item.isLiquid, isTrue);
      expect(item.volumeMl, 250);
      expect(item.weightGrams, 0);
      expect(item.servingUnitSymbol, 'ml');
    });

    test('preserves liquid units after serialization', () {
      final item = MealFoodItemEntity(
        food: createManualFood(
          id: 'manual_drink',
          servingUnit: ServingUnit.milliliters,
          servingAmount: 250,
        ),
        servingGrams: 330,
      );

      final restored = MealFoodItemModel.fromJson(
        MealFoodItemModel.fromEntity(item).toJson(),
      );

      expect(restored.isLiquid, isTrue);
      expect(restored.volumeMl, 330);
      expect(restored.weightGrams, 0);
    });
  });

  // --------------------------------------------------
  // Full meal integration.
  // --------------------------------------------------

  group('Manual Food Meal Model Integration', () {
    test('preserves complete manual food in meal', () {
      final meal = createMeal([
        MealFoodItemEntity(
          food: createManualFood(),
          servingGrams: 150,
        ),
      ]);

      final restored = MealModel.fromJson(
        MealModel.fromEntity(meal).toJson(),
      );

      expect(restored.items, hasLength(1));

      expect(
        restored.items.first.food.source,
        FoodSource.manual,
      );

      expect(
        restored.items.first.food.id,
        'manual_sandwich',
      );

      expect(
        restored.exactTotalCalories,
        closeTo(350, 0.000001),
      );
    });

    test('preserves mixed solid and liquid meals', () {
      final meal = createMeal([
        MealFoodItemEntity(
          food: createManualFood(),
          servingGrams: 150,
        ),
        MealFoodItemEntity(
          food: createManualFood(
            id: 'manual_drink',
            servingUnit: ServingUnit.milliliters,
            servingAmount: 250,
            calories: 150,
          ),
          servingGrams: 250,
        ),
      ]);

      final restored = MealModel.fromJson(
        MealModel.fromEntity(meal).toJson(),
      );

      expect(restored.items, hasLength(2));

      expect(restored.hasSolids, isTrue);
      expect(restored.hasLiquids, isTrue);

      expect(restored.totalServingGrams, 150);
      expect(restored.totalServingMl, 250);

      expect(
        restored.exactTotalCalories,
        closeTo(500, 0.000001),
      );
    });

    test('keeps different manual food IDs separate', () {
      final meal = createMeal([
        MealFoodItemEntity(
          food: createManualFood(
            id: 'manual_first',
            name: 'Homemade food',
          ),
          servingGrams: 150,
        ),
        MealFoodItemEntity(
          food: createManualFood(
            id: 'manual_second',
            name: 'Homemade food',
          ),
          servingGrams: 150,
        ),
      ]);

      final restored = MealModel.fromJson(
        MealModel.fromEntity(meal).toJson(),
      );

      expect(restored.items, hasLength(2));

      expect(
        restored.items.first.food.id,
        isNot(restored.items.last.food.id),
      );
    });

    test('preserves optional nutrients in meal snapshot', () {
      final meal = createMeal([
        MealFoodItemEntity(
          food: createManualFood(
            fiber: null,
            sugar: 0,
          ),
          servingGrams: 150,
        ),
      ]);

      final restored = MealModel.fromJson(
        MealModel.fromEntity(meal).toJson(),
      );

      final food = restored.items.first.food;

      expect(food.hasFiberData, isFalse);
      expect(food.hasSugarData, isTrue);
      expect(food.sugarPer100g, 0);
    });

    test('includes full food snapshot in Firestore payload', () {
      final meal = createMeal([
        MealFoodItemEntity(
          food: createManualFood(),
          servingGrams: 150,
        ),
      ]);

      final payload = MealModel.fromEntity(
        meal,
      ).toFirestore(isNew: true);

      final items = payload['items'] as List;

      final item = Map<String, dynamic>.from(
        items.first as Map,
      );

      final food = Map<String, dynamic>.from(
        item['food'] as Map,
      );

      expect(food['id'], 'manual_sandwich');
      expect(food['source'], 'manual');
      expect(food['servingUnit'], 'grams');

      expect(
        food['proteinPer100g'],
        closeTo(16.6666666667, 0.000001),
      );

      expect(item['servingGrams'], 150);
      expect(payload['schemaVersion'], 1);
    });
  });

  // --------------------------------------------------
  // Manual food image safety.
  // --------------------------------------------------

  group('Manual Food Image Safety', () {
    test('does not assign generic ingredient images', () {
      final food = createManualFood(
        name: 'Chicken breast',
      );

      expect(
        FoodImageService.assetForFood(food),
        isNull,
      );
    });

    test('does not assign images to custom fruit foods', () {
      final food = createManualFood(
        name: 'Banana',
      );

      expect(
        FoodImageService.assetForFood(food),
        isNull,
      );
    });

    test('does not assign remote product metadata', () {
      final food = createManualFood();

      expect(food.imageUrl, isNull);
      expect(food.externalId, isNull);
      expect(food.barcode, isNull);

      expect(
        FoodImageService.isCommercialFood(food),
        isFalse,
      );
    });

    test('does not assign legacy mock assets', () {
      expect(
        FoodImageService.assetForLegacyFavorite(
          id: 'manual_chicken',
          name: 'Chicken breast',
        ),
        isNull,
      );
    });


    test('uses safe emoji for manual solid foods', () {
      final food = createManualFood(
        name: 'Chicken breast',
      );

      expect(
        FoodImageService.emojiForFood(food),
        '🍽️',
      );
    });

    test('uses drink emoji for manual liquids', () {
      final food = createManualFood(
        id: 'manual_drink',
        name: 'Homemade drink',
        servingUnit: ServingUnit.milliliters,
        servingAmount: 250,
      );

      expect(
        FoodImageService.emojiForFood(food),
        '🥤',
      );
    });

    test('preserves safe manual drink favorite emoji', () {
      expect(
        FoodImageService.emojiForLegacyFavorite(
          id: 'manual_drink',
          name: 'Homemade drink',
          fallback: '🥤',
        ),
        '🥤',
      );
    });

    test('rejects speculative manual favorite emojis', () {
      expect(
        FoodImageService.emojiForLegacyFavorite(
          id: 'manual_food',
          name: 'Homemade food',
          fallback: '🍗',
        ),
        '🍽️',
      );
    });

  });
}
