
import 'package:flutter_test/flutter_test.dart';

import 'package:nutrivision/features/favorites/domain/entities/favorite_item_entity.dart';
import 'package:nutrivision/features/food_analysis/domain/entities/food_item_entity.dart';
import 'package:nutrivision/features/meal_tracking/domain/entities/meal_entity.dart';
import 'package:nutrivision/features/meal_tracking/domain/mappers/meal_favorite_mapper.dart';

const _chicken = FoodItemEntity(
  id: 'test_chicken',
  name: 'Chicken Breast',
  preparation: 'Grilled',
  emoji: '🍗',
  category: 'Chicken',
  servingLabel: '100g serving',
  servingUnit: ServingUnit.grams,
  defaultServingGrams: 100,
  caloriesPer100g: 165,
  proteinPer100g: 31,
  carbsPer100g: 0,
  fatPer100g: 3.6,
);

MealEntity _makeMeal({
  String id = 'test_meal',
  String name = 'Chicken Lunch',
  String type = 'Lunch',
  String emoji = '🍗',
  List<MealFoodItemEntity> items = const [
    MealFoodItemEntity(
      food: _chicken,
      servingGrams: 200,
    ),
  ],
}) {
  return MealEntity(
    id: id,
    name: name,
    mealType: type,
    timeLabel: '12:30 PM',
    emoji: emoji,
    items: items,
    loggedAt: DateTime.utc(2026, 12, 10),
  );
}

void main() {
  group('MealFavoriteMapper', () {
    test('preserves the real meal ID', () {
      final meal = _makeMeal(
        id: 'firestore_meal_123',
      );

      final favorite =
      MealFavoriteMapper.fromMeal(meal);

      expect(
        favorite.id,
        'firestore_meal_123',
      );
    });

    test('uses meal favorite type', () {
      final favorite =
      MealFavoriteMapper.fromMeal(
        _makeMeal(),
      );

      expect(
        favorite.type,
        FavoriteType.meal,
      );
    });

    test('preserves the meal name', () {
      final favorite =
      MealFavoriteMapper.fromMeal(
        _makeMeal(
          name: 'Healthy Chicken Lunch',
        ),
      );

      expect(
        favorite.title,
        'Healthy Chicken Lunch',
      );
    });

    test('preserves the meal type as subtitle', () {
      final favorite =
      MealFavoriteMapper.fromMeal(
        _makeMeal(type: 'Dinner'),
      );

      expect(favorite.subtitle, 'Dinner');
    });

    test('preserves the meal emoji', () {
      final favorite =
      MealFavoriteMapper.fromMeal(
        _makeMeal(emoji: '🥗'),
      );

      expect(favorite.emoji, '🥗');
    });

    test('preserves total meal calories', () {
      final favorite =
      MealFavoriteMapper.fromMeal(
        _makeMeal(),
      );

      expect(favorite.calories, 330);
    });

    test('preserves total meal protein', () {
      final favorite =
      MealFavoriteMapper.fromMeal(
        _makeMeal(),
      );

      expect(favorite.proteinGrams, 62);
    });

    test('rounds fractional protein correctly', () {
      final meal = _makeMeal(
        items: const [
          MealFoodItemEntity(
            food: _chicken,
            servingGrams: 150,
          ),
        ],
      );

      final favorite =
      MealFavoriteMapper.fromMeal(meal);

      expect(favorite.proteinGrams, 47);
    });

    test('rounds fractional calories correctly', () {
      final meal = _makeMeal(
        items: const [
          MealFoodItemEntity(
            food: _chicken,
            servingGrams: 150,
          ),
        ],
      );

      final favorite =
      MealFavoriteMapper.fromMeal(meal);

      expect(
        favorite.calories,
        meal.totalCalories,
      );
    });

    test('supports meals with multiple items', () {
      final meal = _makeMeal(
        items: const [
          MealFoodItemEntity(
            food: _chicken,
            servingGrams: 100,
          ),
          MealFoodItemEntity(
            food: _chicken,
            servingGrams: 200,
          ),
        ],
      );

      final favorite =
      MealFavoriteMapper.fromMeal(meal);

      expect(favorite.calories, 495);
      expect(favorite.proteinGrams, 93);
    });

    test('supports empty meals', () {
      final favorite =
      MealFavoriteMapper.fromMeal(
        _makeMeal(items: const []),
      );

      expect(favorite.calories, 0);
      expect(favorite.proteinGrams, 0);
    });

    test('does not create a food snapshot for meals', () {
      final favorite =
      MealFavoriteMapper.fromMeal(
        _makeMeal(),
      );

      expect(favorite.foodSnapshot, isNull);
      expect(favorite.hasFoodSnapshot, isFalse);
    });

    test('does not assign an unrelated image URL', () {
      final favorite =
      MealFavoriteMapper.fromMeal(
        _makeMeal(),
      );

      expect(favorite.imageUrl, isNull);
    });

    test('preserves Arabic meal names', () {
      final favorite =
      MealFavoriteMapper.fromMeal(
        _makeMeal(name: 'وجبة الغداء'),
      );

      expect(
        favorite.title,
        'وجبة الغداء',
      );
    });

    test('rejects an empty meal ID', () {
      expect(
            () => MealFavoriteMapper.fromMeal(
          _makeMeal(id: ''),
        ),
        throwsArgumentError,
      );
    });

    test('rejects a whitespace-only meal ID', () {
      expect(
            () => MealFavoriteMapper.fromMeal(
          _makeMeal(id: '   '),
        ),
        throwsArgumentError,
      );
    });

    test('does not modify the original meal', () {
      final meal = _makeMeal();

      MealFavoriteMapper.fromMeal(meal);

      expect(meal.id, 'test_meal');
      expect(meal.name, 'Chicken Lunch');
      expect(meal.items.length, 1);
      expect(meal.totalCalories, 330);
    });

    test('same meal ID preserves favorite identity', () {
      final first =
      MealFavoriteMapper.fromMeal(
        _makeMeal(name: 'Original Lunch'),
      );

      final second =
      MealFavoriteMapper.fromMeal(
        _makeMeal(name: 'Updated Lunch'),
      );

      expect(first, second);

      expect(
        first.hashCode,
        second.hashCode,
      );
    });

    test('different meals have different identities', () {
      final first =
      MealFavoriteMapper.fromMeal(
        _makeMeal(id: 'meal_1'),
      );

      final second =
      MealFavoriteMapper.fromMeal(
        _makeMeal(id: 'meal_2'),
      );

      expect(first, isNot(second));
    });

    test('meal identity differs from food identity', () {
      final mealFavorite =
      MealFavoriteMapper.fromMeal(
        _makeMeal(id: 'shared_id'),
      );

      const foodFavorite = FavoriteItemEntity(
        id: 'shared_id',
        type: FavoriteType.food,
        title: 'Chicken',
        subtitle: '165 kcal',
        emoji: '🍗',
        calories: 165,
        proteinGrams: 31,
      );

      expect(
        mealFavorite,
        isNot(foodFavorite),
      );
    });
  });
}
