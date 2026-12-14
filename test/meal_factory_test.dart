
import 'package:flutter_test/flutter_test.dart';

import 'package:nutrivision/features/food_analysis/domain/entities/food_item_entity.dart';
import 'package:nutrivision/features/meal_tracking/domain/entities/meal_entity.dart';
import 'package:nutrivision/features/meal_tracking/models/meal.dart';

FoodItemEntity createFood({
  required String name,
  String? imageUrl,
  double calories = 100,
  double protein = 10,
  double carbs = 20,
  double fat = 5,
  ServingUnit servingUnit = ServingUnit.grams,
  FoodSource source = FoodSource.manual,
  String preparation = '',
  String category = 'Other',
  String? dataType,
  String? brandName,
  String? brandOwner,
  String? barcode,
}) {
  return FoodItemEntity(
    id: name,
    name: name,
    preparation: preparation,
    emoji: '🍽️',
    category: category,
    servingLabel: '100',
    servingUnit: servingUnit,
    defaultServingGrams: 100,
    caloriesPer100g: calories,
    proteinPer100g: protein,
    carbsPer100g: carbs,
    fatPer100g: fat,
    imageUrl: imageUrl,
    source: source,
    dataType: dataType,
    brandName: brandName,
    brandOwner: brandOwner,
    barcode: barcode,
  );
}

MealFoodItemEntity createItem(
    FoodItemEntity food, {
      double amount = 100,
    }) {
  return MealFoodItemEntity(
    food: food,
    servingGrams: amount,
  );
}

MealEntity createEntity(
    List<MealFoodItemEntity> items,
    ) {
  return MealEntity(
    id: 'test-meal-id',
    name: 'Lunch',
    mealType: 'Lunch',
    timeLabel: '12:02 PM',
    emoji: '🍎',
    items: items,
    loggedAt: DateTime.utc(2026, 12, 7),
  );
}

void main() {
  group('Meal.fromEntity', () {
    // ==========================================
    // Meal identity and display names
    // ==========================================

    test('preserves meal identity and metadata', () {
      final entity = createEntity([
        createItem(
          createFood(name: 'Apple'),
        ),
      ]);

      final meal = Meal.fromEntity(entity);

      expect(meal.id, entity.id);
      expect(meal.name, entity.name);
      expect(meal.type, entity.mealType);
      expect(meal.time, entity.timeLabel);
      expect(meal.icon, entity.emoji);
    });

    test('normalizes common uppercase food names', () {
      final meal = Meal.fromEntity(
        createEntity([
          createItem(
            createFood(name: 'APPLE'),
          ),
          createItem(
            createFood(name: 'BANANA'),
          ),
          createItem(
            createFood(name: 'TUNA IN WATER'),
          ),
        ]),
      );

      expect(
        meal.foodNames,
        ['Apple', 'Banana', 'Tuna in Water'],
      );

      expect(meal.primaryFoodName, 'Apple');
      expect(meal.additionalFoodCount, 2);
      expect(meal.itemCount, 3);
    });

    test('removes duplicate display names', () {
      final meal = Meal.fromEntity(
        createEntity([
          createItem(
            createFood(name: 'APPLE'),
          ),
          createItem(
            createFood(name: 'Apple'),
          ),
          createItem(
            createFood(name: 'apple'),
          ),
        ]),
      );

      expect(meal.foodNames, ['Apple']);

      // Original food item count is preserved.
      expect(meal.itemCount, 3);
      expect(meal.additionalFoodCount, 0);
    });

    test('normalizes unnecessary whitespace', () {
      final meal = Meal.fromEntity(
        createEntity([
          createItem(
            createFood(
              name: '  CHICKEN   BREAST  ',
            ),
          ),
        ]),
      );

      expect(
        meal.primaryFoodName,
        'Chicken Breast',
      );
    });

    test('preserves unfamiliar brand names', () {
      final meal = Meal.fromEntity(
        createEntity([
          createItem(
            createFood(
              name: 'ExampleBrand PRO',
            ),
          ),
        ]),
      );

      expect(
        meal.primaryFoodName,
        'ExampleBrand PRO',
      );
    });

    test('ignores blank food names', () {
      final meal = Meal.fromEntity(
        createEntity([
          createItem(
            createFood(name: '   '),
          ),
          createItem(
            createFood(name: 'Apple'),
          ),
        ]),
      );

      expect(meal.foodNames, ['Apple']);
      expect(meal.itemCount, 2);
    });

    // ==========================================
    // Image selection regression tests
    // ==========================================

    test('prefers valid remote image over local image', () {
      final meal = Meal.fromEntity(
        createEntity([
          createItem(
            createFood(
              name: 'Apples, raw',
              source: FoodSource.usda,
              dataType: 'SR Legacy',
              preparation: 'Raw',
              category: 'Fruits',
            ),
          ),
          createItem(
            createFood(
              name: 'Bananas, raw',
              source: FoodSource.usda,
              dataType: 'SR Legacy',
              preparation: 'Raw',
              category: 'Fruits',
              imageUrl: 'https://example.com/banana.jpg',
            ),
          ),
        ]),
      );

      expect(
        meal.imageUrl,
        'https://example.com/banana.jpg',
      );

      expect(
        meal.assetPath,
        'assets/images/foods/banana.webp',
      );

      expect(meal.displayEmoji, '🍌');
      expect(meal.isCommercialCover, isFalse);
    });

    test('uses available local food image', () {
      final meal = Meal.fromEntity(
        createEntity([
          createItem(
            createFood(
              name: 'Unknown Product',
            ),
          ),
          createItem(
            createFood(
              name: 'Bananas, raw',
              source: FoodSource.usda,
              dataType: 'SR Legacy',
              preparation: 'Raw',
              category: 'Fruits',
            ),
          ),
        ]),
      );

      expect(meal.imageUrl, isNull);

      expect(
        meal.assetPath,
        'assets/images/foods/banana.webp',
      );

      expect(meal.displayEmoji, '🍌');
      expect(meal.isCommercialCover, isFalse);
    });

    test('invalid remote URL does not override valid image', () {
      final meal = Meal.fromEntity(
        createEntity([
          createItem(
            createFood(
              name: 'Apple',
              imageUrl: 'http://example.com/apple.jpg',
            ),
          ),
          createItem(
            createFood(
              name: 'Banana',
              imageUrl: 'https://example.com/banana.jpg',
            ),
          ),
        ]),
      );

      expect(
        meal.imageUrl,
        'https://example.com/banana.jpg',
      );
    });

    test('unknown food uses neutral emoji fallback', () {
      final meal = Meal.fromEntity(
        createEntity([
          createItem(
            createFood(name: 'Unknown Product'),
          ),
        ]),
      );

      expect(meal.imageUrl, isNull);
      expect(meal.assetPath, isNull);
      expect(meal.displayEmoji, '🍽️');
    });

    // ==========================================
    // Legacy compatibility
    // ==========================================

    test('empty meal retains legacy presentation', () {
      final meal = Meal.fromEntity(
        createEntity([]),
      );

      expect(meal.hasFoodItems, isFalse);
      expect(meal.foodNames, isEmpty);
      expect(meal.itemCount, 0);
      expect(meal.displayName, 'Lunch');

      expect(meal.kcal, 0);
      expect(meal.protein, 0);
      expect(meal.carbs, 0);
      expect(meal.fat, 0);
    });

    // ==========================================
    // Nutrition calculation regression tests
    // ==========================================

    test('preserves exact nutrition totals', () {
      final entity = createEntity([
        createItem(
          createFood(
            name: 'Apple',
            calories: 52,
            protein: 0.3,
            carbs: 13.8,
            fat: 0.2,
          ),
          amount: 150,
        ),
        createItem(
          createFood(
            name: 'Chicken Breast',
            calories: 165,
            protein: 31,
            carbs: 0,
            fat: 3.6,
          ),
          amount: 200,
        ),
      ]);

      final meal = Meal.fromEntity(entity);

      expect(meal.kcal, 408);
      expect(meal.protein, closeTo(62.45, 0.001));
      expect(meal.carbs, closeTo(20.7, 0.001));
      expect(meal.fat, closeTo(7.5, 0.001));

      expect(meal.kcal, entity.totalCalories);

      expect(
        meal.protein,
        entity.exactTotalProtein,
      );
    });

    test('preserves nutrition totals for liquid foods', () {
      final entity = createEntity([
        createItem(
          createFood(
            name: 'Milk',
            servingUnit: ServingUnit.milliliters,
            calories: 60,
            protein: 3.2,
            carbs: 4.8,
            fat: 3.5,
          ),
          amount: 250,
        ),
      ]);

      final meal = Meal.fromEntity(entity);

      expect(meal.kcal, 150);
      expect(meal.protein, closeTo(8, 0.001));
      expect(meal.carbs, closeTo(12, 0.001));
      expect(meal.fat, closeTo(8.75, 0.001));

      expect(entity.totalServingMl, 250);
      expect(entity.totalServingGrams, 0);
    });

    test('generated food names cannot be mutated', () {
      final meal = Meal.fromEntity(
        createEntity([
          createItem(
            createFood(name: 'Apple'),
          ),
        ]),
      );

      expect(
            () => meal.foodNames.add('Banana'),
        throwsUnsupportedError,
      );
    });

    // ==========================================
    // Identity-aware image selection tests
    // ==========================================

    test('manual banana does not use an inferred image', () {
      final meal = Meal.fromEntity(
        createEntity([
          createItem(
            createFood(
              name: 'Banana',
              source: FoodSource.manual,
            ),
          ),
        ]),
      );

      expect(meal.imageUrl, isNull);
      expect(meal.assetPath, isNull);
      expect(meal.displayEmoji, '🍽️');
      expect(meal.isCommercialCover, isFalse);
    });

    test('ambiguous USDA banana uses neutral fallback', () {
      final meal = Meal.fromEntity(
        createEntity([
          createItem(
            createFood(
              name: 'Banana',
              source: FoodSource.usda,
            ),
          ),
        ]),
      );

      expect(meal.assetPath, isNull);
      expect(meal.displayEmoji, '🍽️');
    });

    test('USDA branded banana does not use fresh fruit image', () {
      final meal = Meal.fromEntity(
        createEntity([
          createItem(
            createFood(
              name: 'BANANA',
              source: FoodSource.usda,
              dataType: 'Branded',
              brandName: 'Example Brand',
            ),
          ),
        ]),
      );

      expect(meal.assetPath, isNull);
      expect(meal.displayEmoji, '📦');
      expect(meal.isCommercialCover, isTrue);
      expect(meal.primaryFoodName, 'BANANA');
    });

    test('branded product preserves its remote image', () {
      final meal = Meal.fromEntity(
        createEntity([
          createItem(
            createFood(
              name: 'BANANA',
              source: FoodSource.usda,
              dataType: 'Branded',
              brandName: 'Example Brand',
              imageUrl: 'https://example.com/product.jpg',
            ),
          ),
        ]),
      );

      expect(
        meal.imageUrl,
        'https://example.com/product.jpg',
      );

      expect(meal.assetPath, isNull);
      expect(meal.displayEmoji, '📦');
      expect(meal.isCommercialCover, isTrue);
    });

    test('Open Food Facts food uses commercial fallback', () {
      final meal = Meal.fromEntity(
        createEntity([
          createItem(
            createFood(
              name: 'Banana',
              source: FoodSource.openFoodFacts,
            ),
          ),
        ]),
      );

      expect(meal.assetPath, isNull);
      expect(meal.displayEmoji, '📦');
      expect(meal.isCommercialCover, isTrue);
    });

    test('Open Food Facts remote image is preserved', () {
      final meal = Meal.fromEntity(
        createEntity([
          createItem(
            createFood(
              name: 'Banana Drink',
              source: FoodSource.openFoodFacts,
              brandName: 'Example Drinks',
              imageUrl: 'https://example.com/drink.jpg',
              servingUnit: ServingUnit.milliliters,
            ),
          ),
        ]),
      );

      expect(
        meal.imageUrl,
        'https://example.com/drink.jpg',
      );

      expect(meal.assetPath, isNull);
      expect(meal.displayEmoji, '📦');
      expect(meal.isCommercialCover, isTrue);
    });

    test('dried banana does not use fresh banana image', () {
      final meal = Meal.fromEntity(
        createEntity([
          createItem(
            createFood(
              name: 'Bananas, dried',
              source: FoodSource.usda,
              dataType: 'SR Legacy',
              preparation: 'Dried',
              category: 'Fruits',
            ),
          ),
        ]),
      );

      expect(meal.assetPath, isNull);
      expect(meal.displayEmoji, '🍽️');
    });

    test('banana chips do not use fresh banana image', () {
      final meal = Meal.fromEntity(
        createEntity([
          createItem(
            createFood(
              name: 'Banana chips',
              source: FoodSource.usda,
              dataType: 'SR Legacy',
              category: 'Fruits',
            ),
          ),
        ]),
      );

      expect(meal.assetPath, isNull);
      expect(meal.displayEmoji, '🍽️');
    });

    test('mock banana retains its existing local image', () {
      final meal = Meal.fromEntity(
        createEntity([
          createItem(
            createFood(
              name: 'Banana',
              source: FoodSource.mock,
            ),
          ),
        ]),
      );

      expect(
        meal.assetPath,
        'assets/images/foods/banana.webp',
      );

      expect(meal.displayEmoji, '🍌');
      expect(meal.isCommercialCover, isFalse);
    });

    // ==========================================
    // Cover image priority tests
    // ==========================================

    test(
      'valid generic asset takes priority over commercial emoji',
          () {
        final meal = Meal.fromEntity(
          createEntity([
            createItem(
              createFood(
                name: 'BANANA',
                source: FoodSource.usda,
                dataType: 'Branded',
                brandName: 'Example Brand',
              ),
            ),
            createItem(
              createFood(
                name: 'Bananas, raw',
                source: FoodSource.usda,
                dataType: 'SR Legacy',
                preparation: 'Raw',
                category: 'Fruits',
              ),
            ),
          ]),
        );

        expect(
          meal.assetPath,
          'assets/images/foods/banana.webp',
        );

        expect(meal.displayEmoji, '🍌');
        expect(meal.isCommercialCover, isFalse);
        expect(meal.itemCount, 2);
      },
    );

    test(
      'commercial remote image takes priority over generic asset',
          () {
        final meal = Meal.fromEntity(
          createEntity([
            createItem(
              createFood(
                name: 'Bananas, raw',
                source: FoodSource.usda,
                dataType: 'SR Legacy',
                preparation: 'Raw',
                category: 'Fruits',
              ),
            ),
            createItem(
              createFood(
                name: 'Banana Drink',
                source: FoodSource.openFoodFacts,
                imageUrl: 'https://example.com/drink.jpg',
              ),
            ),
          ]),
        );

        expect(
          meal.imageUrl,
          'https://example.com/drink.jpg',
        );

        expect(meal.assetPath, isNull);
        expect(meal.displayEmoji, '📦');
        expect(meal.isCommercialCover, isTrue);
      },
    );

    // ==========================================
    // Image URL validation
    // ==========================================

    test('insecure commercial image is discarded', () {
      final meal = Meal.fromEntity(
        createEntity([
          createItem(
            createFood(
              name: 'Banana Drink',
              source: FoodSource.openFoodFacts,
              imageUrl: 'http://example.com/drink.jpg',
            ),
          ),
        ]),
      );

      expect(meal.imageUrl, isNull);
      expect(meal.assetPath, isNull);
      expect(meal.displayEmoji, '📦');
      expect(meal.isCommercialCover, isTrue);
    });

    test('valid remote image URL is trimmed', () {
      final meal = Meal.fromEntity(
        createEntity([
          createItem(
            createFood(
              name: 'Banana Drink',
              source: FoodSource.openFoodFacts,
              imageUrl: '  https://example.com/drink.jpg  ',
            ),
          ),
        ]),
      );

      expect(
        meal.imageUrl,
        'https://example.com/drink.jpg',
      );
    });

    // ==========================================
    // Additional compatibility tests
    // ==========================================

    test('empty meal has no commercial cover', () {
      final meal = Meal.fromEntity(
        createEntity([]),
      );

      expect(meal.isCommercialCover, isFalse);
      expect(meal.imageUrl, isNull);
      expect(meal.assetPath, isNull);
      expect(meal.displayEmoji, '🍎');
    });

    // ==========================================
    // Decimal nutrition and mixed serving units
    // ==========================================

    test('image selection preserves decimal nutrition totals', () {
      final entity = createEntity([
        createItem(
          createFood(
            name: 'Bananas, raw',
            source: FoodSource.usda,
            dataType: 'SR Legacy',
            preparation: 'Raw',
            category: 'Fruits',
            calories: 89,
            protein: 1.09,
            carbs: 22.84,
            fat: 0.33,
          ),
          amount: 75.5,
        ),
        createItem(
          createFood(
            name: 'Example Protein Drink',
            source: FoodSource.openFoodFacts,
            servingUnit: ServingUnit.milliliters,
            imageUrl: 'https://example.com/drink.jpg',
            calories: 80,
            protein: 10,
            carbs: 6,
            fat: 2,
          ),
          amount: 125.5,
        ),
      ]);

      final meal = Meal.fromEntity(entity);

      expect(meal.kcal, 168);
      expect(meal.protein, closeTo(13.37295, 0.0001));
      expect(meal.carbs, closeTo(24.7742, 0.0001));
      expect(meal.fat, closeTo(2.75915, 0.0001));

      expect(entity.totalServingGrams, 75.5);
      expect(entity.totalServingMl, 125.5);

      expect(meal.isCommercialCover, isTrue);
      expect(meal.itemCount, 2);
    });
  });
}
