
import 'package:flutter_test/flutter_test.dart';

import 'package:nutrivision/features/food_analysis/domain/entities/food_item_entity.dart';
import 'package:nutrivision/features/food_analysis/data/models/food_item_model.dart';
import 'package:nutrivision/features/food_analysis/data/models/usda_food_model.dart';

import 'package:nutrivision/features/favorites/domain/entities/favorite_item_entity.dart';
import 'package:nutrivision/features/favorites/data/models/favorite_item_model.dart';

import 'package:nutrivision/features/meal_tracking/domain/entities/meal_entity.dart';
import 'package:nutrivision/features/meal_tracking/data/models/meal_model.dart';

UsdaFoodModel createFood() {
  return const UsdaFoodModel(
    id: 'usda_123456',
    externalId: '123456',
    name: 'Example Protein Drink',
    preparation: '',
    emoji: '🥛',
    category: 'Dairy',
    servingLabel: '100 ml',
    servingUnit: ServingUnit.milliliters,
    defaultServingGrams: 100,
    detailServingGrams: 250,
    caloriesPer100g: 80,
    proteinPer100g: 10,
    carbsPer100g: 6,
    fatPer100g: 2,
    fiberPer100g: 0,
    sugarPer100g: 4,
    hasFiberData: true,
    hasSugarData: true,
    dataType: 'Branded',
    brandName: 'Example Brand',
    brandOwner: 'Example Company',
    barcode: '1234567890123',
  );
}

FavoriteItemEntity createFavorite({
  bool includeSnapshot = true,
}) {
  final food = createFood();

  return FavoriteItemEntity(
    id: food.id,
    type: FavoriteType.food,
    title: food.name,
    subtitle: '80 kcal · 10g protein',
    emoji: food.emoji,
    calories: food.defaultCalories,
    proteinGrams: food.defaultProtein,
    imageUrl: food.imageUrl,
    foodSnapshot: includeSnapshot ? food : null,
  );
}

void main() {
  group('Food identity persistence', () {
    test('preserves metadata when converting entity to model', () {
      final food = createFood();

      final model = FoodItemModel.fromEntity(food);

      expect(model.dataType, 'Branded');
      expect(model.brandName, 'Example Brand');
      expect(model.brandOwner, 'Example Company');
      expect(model.brand, 'Example Brand');
      expect(model.isBranded, isTrue);
      expect(model.source, FoodSource.usda);
    });

    test('preserves identity through JSON round trip', () {
      final food = createFood();

      final json =
      FoodItemModel.fromEntity(food).toJson();

      final restored = FoodItemModel.fromJson(json);

      expect(restored.id, food.id);
      expect(restored.name, food.name);
      expect(restored.externalId, food.externalId);
      expect(restored.barcode, food.barcode);
      expect(restored.imageUrl, food.imageUrl);
      expect(restored.source, food.source);
      expect(restored.dataType, food.dataType);
      expect(restored.brandName, food.brandName);
      expect(restored.brandOwner, food.brandOwner);
      expect(restored.isBranded, isTrue);
    });

    test('preserves complete nutritional information', () {
      final food = createFood();

      final restored = FoodItemModel.fromJson(
        FoodItemModel.fromEntity(food).toJson(),
      );

      expect(restored.caloriesPer100g, 80);
      expect(restored.proteinPer100g, 10);
      expect(restored.carbsPer100g, 6);
      expect(restored.fatPer100g, 2);
      expect(restored.fiberPer100g, 0);
      expect(restored.sugarPer100g, 4);

      expect(restored.hasFiberData, isTrue);
      expect(restored.hasSugarData, isTrue);
    });

    test('preserves liquid serving unit and amounts', () {
      final food = createFood();

      final restored = FoodItemModel.fromJson(
        FoodItemModel.fromEntity(food).toJson(),
      );

      expect(
        restored.servingUnit,
        ServingUnit.milliliters,
      );

      expect(restored.isLiquid, isTrue);
      expect(restored.defaultServingAmount, 100);
      expect(restored.detailServingAmount, 250);

      expect(restored.exactCaloriesForGrams(250), 200);
      expect(restored.exactProteinForGrams(250), 25);
    });

    test('supports legacy food without identity metadata', () {
      final json =
      FoodItemModel.fromEntity(createFood()).toJson()
        ..remove('dataType')
        ..remove('brandName')
        ..remove('brandOwner')
        ..remove('brand')
        ..remove('barcode');

      final restored = FoodItemModel.fromJson(json);

      expect(restored.dataType, isNull);
      expect(restored.brandName, isNull);
      expect(restored.brandOwner, isNull);
      expect(restored.isBranded, isFalse);
      expect(restored.caloriesPer100g, 80);
    });

    test('supports legacy brand field', () {
      final json =
      FoodItemModel.fromEntity(createFood()).toJson()
        ..remove('brandName')
        ..remove('brandOwner');

      json['brand'] = 'Legacy Brand';

      final restored = FoodItemModel.fromJson(json);

      expect(restored.brandName, 'Legacy Brand');
      expect(restored.brand, 'Legacy Brand');
    });

    test('uses brand owner when brand name is missing', () {
      final json =
      FoodItemModel.fromEntity(createFood()).toJson()
        ..remove('brandName')
        ..remove('brand');

      final restored = FoodItemModel.fromJson(json);

      expect(restored.brand, 'Example Company');
    });
  });

  group('Favorite food snapshot persistence', () {
    test('recognizes valid food snapshot', () {
      final favorite = createFavorite();

      expect(favorite.hasFoodSnapshot, isTrue);
      expect(favorite.foodSnapshot, isNotNull);
    });

    test('preserves complete snapshot through JSON', () {
      final favorite = createFavorite();

      final json =
      FavoriteItemModel.fromEntity(favorite).toJson();

      final restored = FavoriteItemModel.fromJson(json);

      expect(restored.hasFoodSnapshot, isTrue);

      final food = restored.foodSnapshot!;

      expect(food.id, favorite.id);
      expect(food.brandName, 'Example Brand');
      expect(food.brandOwner, 'Example Company');
      expect(food.dataType, 'Branded');
      expect(food.source, FoodSource.usda);
      expect(food.caloriesPer100g, 80);
      expect(food.proteinPer100g, 10);
      expect(food.carbsPer100g, 6);
      expect(food.fatPer100g, 2);
      expect(food.isLiquid, isTrue);
      expect(food.hasFiberData, isTrue);
      expect(food.hasSugarData, isTrue);
    });

    test('supports legacy favorites without snapshot', () {
      final favorite = createFavorite(
        includeSnapshot: false,
      );

      final json =
      FavoriteItemModel.fromEntity(favorite).toJson();

      expect(json.containsKey('foodSnapshot'), isFalse);

      final restored = FavoriteItemModel.fromJson(json);

      expect(restored.foodSnapshot, isNull);
      expect(restored.hasFoodSnapshot, isFalse);
      expect(restored.id, favorite.id);
      expect(restored.calories, favorite.calories);
    });

    test('rejects snapshot with mismatched food ID', () {
      final json =
      FavoriteItemModel.fromEntity(
        createFavorite(),
      ).toJson();

      final snapshot = Map<String, dynamic>.from(
        json['foodSnapshot'] as Map,
      );

      snapshot['id'] = 'usda_different';

      json['foodSnapshot'] = snapshot;

      final restored = FavoriteItemModel.fromJson(json);

      expect(restored.foodSnapshot, isNull);
      expect(restored.hasFoodSnapshot, isFalse);
    });

    test('ignores malformed snapshot without losing favorite', () {
      final json =
      FavoriteItemModel.fromEntity(
        createFavorite(),
      ).toJson();

      json['foodSnapshot'] = {
        'id': 'usda_123456',
        'name': 'Incomplete Food',
      };

      final restored = FavoriteItemModel.fromJson(json);

      expect(restored.foodSnapshot, isNull);
      expect(restored.id, 'usda_123456');
      expect(restored.calories, 80);
    });

    test('rejects negative nutritional values', () {
      final json =
      FavoriteItemModel.fromEntity(
        createFavorite(),
      ).toJson();

      final snapshot = Map<String, dynamic>.from(
        json['foodSnapshot'] as Map,
      );

      snapshot['caloriesPer100g'] = -10;

      json['foodSnapshot'] = snapshot;

      final restored = FavoriteItemModel.fromJson(json);

      expect(restored.foodSnapshot, isNull);
    });

    test('rejects non-finite nutritional values', () {
      final json =
      FavoriteItemModel.fromEntity(
        createFavorite(),
      ).toJson();

      final snapshot = Map<String, dynamic>.from(
        json['foodSnapshot'] as Map,
      );

      snapshot['proteinPer100g'] = double.nan;

      json['foodSnapshot'] = snapshot;

      final restored = FavoriteItemModel.fromJson(json);

      expect(restored.foodSnapshot, isNull);
    });

    test('rejects invalid serving amount', () {
      final json =
      FavoriteItemModel.fromEntity(
        createFavorite(),
      ).toJson();

      final snapshot = Map<String, dynamic>.from(
        json['foodSnapshot'] as Map,
      );

      snapshot['defaultServingGrams'] = 0;

      json['foodSnapshot'] = snapshot;

      final restored = FavoriteItemModel.fromJson(json);

      expect(restored.foodSnapshot, isNull);
    });

    test('does not attach food snapshots to recipe favorites', () {
      final food = createFood();

      final favorite = FavoriteItemEntity(
        id: food.id,
        type: FavoriteType.recipe,
        title: 'Example Recipe',
        subtitle: 'Recipe',
        emoji: '🍽️',
        calories: 400,
        proteinGrams: 25,
        foodSnapshot: food,
      );

      final model = FavoriteItemModel.fromEntity(favorite);

      expect(model.hasFoodSnapshot, isFalse);
      expect(model.foodSnapshot, isNull);

      expect(
        model.toJson().containsKey('foodSnapshot'),
        isFalse,
      );
    });

    test('preserves existing favorite equality behavior', () {
      final first = createFavorite();

      final second = createFavorite(
        includeSnapshot: false,
      );

      expect(first, second);
      expect(first.hashCode, second.hashCode);
    });
  });

  group('Meal food identity persistence', () {
    test('preserves food metadata when saving meal item', () {
      final entity = MealFoodItemEntity(
        food: createFood(),
        servingGrams: 250,
      );

      final json =
      MealFoodItemModel.fromEntity(entity).toJson();

      final restored = MealFoodItemModel.fromJson(json);

      expect(restored.food.id, entity.food.id);
      expect(restored.food.brandName, 'Example Brand');
      expect(restored.food.brandOwner, 'Example Company');
      expect(restored.food.dataType, 'Branded');
      expect(restored.food.source, FoodSource.usda);

      expect(
        restored.food.servingUnit,
        ServingUnit.milliliters,
      );

      expect(restored.servingGrams, 250);
    });

    test('preserves meal item nutrition after serialization', () {
      final entity = MealFoodItemEntity(
        food: createFood(),
        servingGrams: 250,
      );

      final restored = MealFoodItemModel.fromJson(
        MealFoodItemModel.fromEntity(entity).toJson(),
      );

      expect(restored.calories, entity.calories);
      expect(restored.food.exactProteinForGrams(restored.servingGrams),
          entity.food.exactProteinForGrams(entity.servingGrams));

      expect(restored.food.exactCarbsForGrams(restored.servingGrams),
          entity.food.exactCarbsForGrams(entity.servingGrams));

      expect(restored.food.exactFatForGrams(restored.servingGrams),
          entity.food.exactFatForGrams(entity.servingGrams));
    });

    test('preserves metadata when saving complete meal', () {
      final meal = MealEntity(
        id: 'meal_test',
        name: 'Breakfast',
        mealType: 'Breakfast',
        timeLabel: '8:00 AM',
        emoji: '🍽️',
        loggedAt: DateTime.utc(2026, 12, 8, 8),
        items: [
          MealFoodItemEntity(
            food: createFood(),
            servingGrams: 250,
          ),
        ],
      );

      final restored = MealModel.fromJson(
        MealModel.fromEntity(meal).toJson(),
      );

      expect(restored.id, meal.id);
      expect(restored.items.length, 1);

      final food = restored.items.single.food;

      expect(food.brandName, 'Example Brand');
      expect(food.brandOwner, 'Example Company');
      expect(food.dataType, 'Branded');
      expect(food.isLiquid, isTrue);
      expect(food.hasFiberData, isTrue);

      expect(
        restored.items.single.servingGrams,
        250,
      );
    });
  });
}
