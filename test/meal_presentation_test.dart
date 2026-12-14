
import 'package:flutter_test/flutter_test.dart';
import 'package:nutrivision/features/meal_tracking/models/meal.dart';

void main() {
  Meal createMeal({
    String name = 'Lunch',
    String icon = '🍎',
    String? imageUrl,
    String? assetPath,
    String? foodEmoji,
    List<String> foodNames = const [],
    int itemCount = 0,
  }) {
    return Meal(
      id: 'test-meal',
      type: 'Lunch',
      icon: icon,
      name: name,
      time: '12:02 PM',
      kcal: 506,
      protein: 26,
      carbs: 93,
      fat: 2,
      imageUrl: imageUrl,
      assetPath: assetPath,
      foodEmoji: foodEmoji,
      foodNames: foodNames,
      itemCount: itemCount,
    );
  }

  group('Meal presentation', () {
    test('legacy meal constructor remains compatible', () {
      final meal = createMeal();

      expect(meal.displayName, 'Lunch');
      expect(meal.primaryFoodName, 'Lunch');
      expect(meal.hasFoodItems, isFalse);
      expect(meal.additionalFoodCount, 0);
      expect(meal.additionalFoodNames, isNull);
    });

    test('single food displays its actual name', () {
      final meal = createMeal(
        foodNames: ['Apple'],
        itemCount: 1,
      );

      expect(meal.displayName, 'Apple');
      expect(meal.primaryFoodName, 'Apple');
      expect(meal.hasFoodItems, isTrue);
      expect(meal.additionalFoodCount, 0);
    });

    test('multiple food names are preserved', () {
      final meal = createMeal(
        foodNames: [
          'Apple',
          'Tuna in Water',
          'Banana',
        ],
        itemCount: 3,
      );

      expect(
        meal.displayName,
        'Apple • Tuna in Water • Banana',
      );

      expect(meal.primaryFoodName, 'Apple');
      expect(meal.additionalFoodCount, 2);

      expect(
        meal.additionalFoodNames,
        'Tuna in Water • Banana',
      );
    });

    test('recorded item count is preserved independently', () {
      final meal = createMeal(
        foodNames: ['Apple'],
        itemCount: 3,
      );

      expect(meal.itemCount, 3);
      expect(meal.additionalFoodCount, 0);
    });

    test('remote image URL is preserved', () {
      final meal = createMeal(
        imageUrl: 'https://example.com/apple.jpg',
        foodNames: ['Apple'],
        itemCount: 1,
      );

      expect(
        meal.imageUrl,
        'https://example.com/apple.jpg',
      );
    });

    test('local food image is preserved', () {
      final meal = createMeal(
        assetPath: 'assets/images/foods/banana.webp',
        foodNames: ['Banana'],
        itemCount: 1,
      );

      expect(
        meal.assetPath,
        'assets/images/foods/banana.webp',
      );
    });

    test('food emoji takes priority over meal type emoji', () {
      final meal = createMeal(
        icon: '🍎',
        foodEmoji: '🍌',
        foodNames: ['Banana'],
        itemCount: 1,
      );

      expect(meal.displayEmoji, '🍌');
    });

    test('unknown food uses neutral fallback', () {
      final meal = createMeal(
        icon: '🍎',
        foodNames: ['Unknown Food'],
        itemCount: 1,
      );

      expect(meal.displayEmoji, '🍽️');
    });

    test('blank food emoji uses neutral fallback', () {
      final meal = createMeal(
        foodEmoji: ' ',
        foodNames: ['Unknown Food'],
        itemCount: 1,
      );

      expect(meal.displayEmoji, '🍽️');
    });

    test('legacy meals retain their original emoji', () {
      final meal = createMeal(
        icon: '🥣',
      );

      expect(meal.displayEmoji, '🥣');
    });

    test('empty legacy emoji uses neutral fallback', () {
      final meal = createMeal(
        icon: '',
      );

      expect(meal.displayEmoji, '🍽️');
    });

    test('single additional food label is correct', () {
      final meal = createMeal(
        foodNames: ['Apple', 'Banana'],
        itemCount: 2,
      );

      expect(
        meal.additionalFoodsLabel(arabic: false),
        '+1 more food',
      );

      expect(
        meal.additionalFoodsLabel(arabic: true),
        '+ صنف آخر',
      );
    });

    test('multiple additional foods label is correct', () {
      final meal = createMeal(
        foodNames: ['Apple', 'Banana', 'Tuna'],
        itemCount: 3,
      );

      expect(
        meal.additionalFoodsLabel(arabic: false),
        '+2 more foods',
      );

      expect(
        meal.additionalFoodsLabel(arabic: true),
        '+ صنفان آخران',
      );
    });

    test('single food has no additional foods label', () {
      final meal = createMeal(
        foodNames: ['Apple'],
        itemCount: 1,
      );

      expect(
        meal.additionalFoodsLabel(arabic: false),
        isEmpty,
      );

      expect(
        meal.additionalFoodsLabel(arabic: true),
        isEmpty,
      );
    });

    test('item count supports English and Arabic', () {
      final meal = createMeal(
        foodNames: ['Apple', 'Banana', 'Tuna'],
        itemCount: 3,
      );

      expect(
        meal.itemCountLabel(arabic: false),
        '3 items',
      );

      expect(
        meal.itemCountLabel(arabic: true),
        '3 أصناف',
      );
    });

    test('nutrition totals remain unchanged', () {
      final meal = createMeal(
        foodNames: ['Apple', 'Banana', 'Tuna'],
        itemCount: 3,
      );

      expect(meal.kcal, 506);
      expect(meal.protein, 26);
      expect(meal.carbs, 93);
      expect(meal.fat, 2);
    });
  });
}
