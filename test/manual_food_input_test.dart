

import 'package:flutter_test/flutter_test.dart';

import 'package:nutrivision/features/food_analysis/domain/entities/food_item_entity.dart';
import 'package:nutrivision/features/food_analysis/domain/entities/manual_food_input.dart';

ManualFoodInput createInput({
  String name = 'Homemade sandwich',
  String category = 'Other',
  double servingAmount = 150,
  ServingUnit servingUnit = ServingUnit.grams,
  double calories = 350,
  double protein = 25,
  double carbs = 40,
  double fat = 10,
  double? fiber,
  double? sugar,
}) {
  return ManualFoodInput(
    name: name,
    category: category,
    servingAmount: servingAmount,
    servingUnit: servingUnit,
    calories: calories,
    protein: protein,
    carbs: carbs,
    fat: fat,
    fiber: fiber,
    sugar: sugar,
  );
}

void main() {
  group('Manual Food Validation', () {
    test('accepts valid manual food', () {
      final input = createInput();

      expect(input.isValid, isTrue);
      expect(input.validate(), isEmpty);
    });

    test('rejects empty food name', () {
      final input = createInput(name: '');

      expect(
        input.validate(),
        contains(
          ManualFoodValidationError.invalidName,
        ),
      );
    });

    test('rejects whitespace-only food name', () {
      final input = createInput(name: '   ');

      expect(input.isValid, isFalse);
    });

    test('rejects names longer than 120 characters', () {
      final input = createInput(
        name: List.filled(121, 'a').join(),
      );

      expect(
        input.validate(),
        contains(
          ManualFoodValidationError.invalidName,
        ),
      );
    });

    test('accepts Arabic food names', () {
      final input = createInput(
        name: 'ساندوتش دجاج منزلي',
      );

      expect(input.isValid, isTrue);
    });

    test('rejects zero serving amount', () {
      final input = createInput(
        servingAmount: 0,
      );

      expect(
        input.validate(),
        contains(
          ManualFoodValidationError.invalidServingAmount,
        ),
      );
    });

    test('rejects negative serving amount', () {
      final input = createInput(
        servingAmount: -100,
      );

      expect(input.isValid, isFalse);
    });

    test('rejects infinite serving amount', () {
      final input = createInput(
        servingAmount: double.infinity,
      );

      expect(input.isValid, isFalse);
    });

    test('rejects NaN serving amount', () {
      final input = createInput(
        servingAmount: double.nan,
      );

      expect(input.isValid, isFalse);
    });

    test('rejects negative calories', () {
      final input = createInput(calories: -1);

      expect(
        input.validate(),
        contains(
          ManualFoodValidationError.invalidCalories,
        ),
      );
    });

    test('rejects negative protein', () {
      final input = createInput(protein: -1);

      expect(
        input.validate(),
        contains(
          ManualFoodValidationError.invalidProtein,
        ),
      );
    });

    test('rejects negative carbohydrates', () {
      final input = createInput(carbs: -1);

      expect(
        input.validate(),
        contains(
          ManualFoodValidationError.invalidCarbs,
        ),
      );
    });

    test('rejects negative fat', () {
      final input = createInput(fat: -1);

      expect(
        input.validate(),
        contains(
          ManualFoodValidationError.invalidFat,
        ),
      );
    });

    test('rejects negative fiber', () {
      final input = createInput(fiber: -1);

      expect(
        input.validate(),
        contains(
          ManualFoodValidationError.invalidFiber,
        ),
      );
    });

    test('rejects negative sugar', () {
      final input = createInput(sugar: -1);

      expect(
        input.validate(),
        contains(
          ManualFoodValidationError.invalidSugar,
        ),
      );
    });

    test('rejects non-finite nutrition values', () {
      final input = createInput(
        calories: double.infinity,
        protein: double.nan,
        carbs: double.infinity,
        fat: double.nan,
      );

      expect(input.validate(), hasLength(4));
    });

    test('accepts zero nutrition values', () {
      final input = createInput(
        calories: 0,
        protein: 0,
        carbs: 0,
        fat: 0,
      );

      expect(input.isValid, isTrue);
    });

    test('accepts decimal nutrition values', () {
      final input = createInput(
        servingAmount: 125.5,
        calories: 225.75,
        protein: 12.25,
        carbs: 20.5,
        fat: 8.75,
      );

      expect(input.isValid, isTrue);
    });

    test('rejects normalization overflow', () {
      final input = createInput(
        servingAmount: 10,
        calories: 1e308,
      );

      expect(
        input.validate(),
        contains(
          ManualFoodValidationError
              .invalidNormalizedNutrition,
        ),
      );
    });


    test('rejects serving below supported minimum', () {
      final input = createInput(
        servingAmount: 9.99,
      );

      expect(
        input.validate(),
        contains(
          ManualFoodValidationError.invalidServingAmount,
        ),
      );
    });

    test('rejects serving above supported maximum', () {
      final input = createInput(
        servingAmount: 1500.01,
      );

      expect(
        input.validate(),
        contains(
          ManualFoodValidationError.invalidServingAmount,
        ),
      );
    });

    test('rejects unsupported serving precision', () {
      final input = createInput(
        servingAmount: 125.755,
      );

      expect(
        input.validate(),
        contains(
          ManualFoodValidationError.invalidServingAmount,
        ),
      );
    });

    test('accepts two decimal serving precision', () {
      final input = createInput(
        servingAmount: 125.75,
      );

      expect(input.isValid, isTrue);
    });

  });

  group('Manual Food Nutrition Normalization', () {
    test('normalizes calories per 100 grams', () {
      final food = createInput().toEntity(
        id: 'manual_test',
      );

      expect(
        food.caloriesPer100g,
        closeTo(233.3333333333, 0.000001),
      );
    });

    test('normalizes protein per 100 grams', () {
      final food = createInput().toEntity(
        id: 'manual_test',
      );

      expect(
        food.proteinPer100g,
        closeTo(16.6666666667, 0.000001),
      );
    });

    test('normalizes carbohydrates per 100 grams', () {
      final food = createInput().toEntity(
        id: 'manual_test',
      );

      expect(
        food.carbsPer100g,
        closeTo(26.6666666667, 0.000001),
      );
    });

    test('normalizes fat per 100 grams', () {
      final food = createInput().toEntity(
        id: 'manual_test',
      );

      expect(
        food.fatPer100g,
        closeTo(6.6666666667, 0.000001),
      );
    });

    test('reconstructs original serving nutrition', () {
      final food = createInput().toEntity(
        id: 'manual_test',
      );

      expect(
        food.exactCaloriesForGrams(150),
        closeTo(350, 0.000001),
      );

      expect(
        food.exactProteinForGrams(150),
        closeTo(25, 0.000001),
      );

      expect(
        food.exactCarbsForGrams(150),
        closeTo(40, 0.000001),
      );

      expect(
        food.exactFatForGrams(150),
        closeTo(10, 0.000001),
      );
    });

    test('calculates nutrition for a different serving', () {
      final food = createInput().toEntity(
        id: 'manual_test',
      );

      expect(
        food.exactCaloriesForGrams(300),
        closeTo(700, 0.000001),
      );

      expect(
        food.exactProteinForGrams(300),
        closeTo(50, 0.000001),
      );
    });

    test('supports nutrition per 100 milliliters', () {
      final food = createInput(
        servingAmount: 250,
        servingUnit: ServingUnit.milliliters,
        calories: 150,
      ).toEntity(
        id: 'manual_drink',
      );

      expect(
        food.servingUnit,
        ServingUnit.milliliters,
      );

      expect(food.isLiquid, isTrue);
      expect(food.servingUnitSymbol, 'ml');
      expect(food.caloriesPer100g, 60);
      expect(food.defaultServingAmount, 250);
    });
  });

  group('Manual Food Optional Nutrients', () {
    test('preserves unavailable fiber and sugar', () {
      final food = createInput().toEntity(
        id: 'manual_test',
      );

      expect(food.hasFiberData, isFalse);
      expect(food.hasSugarData, isFalse);

      expect(
        food.availableFiberForGrams(150),
        isNull,
      );

      expect(
        food.availableSugarForGrams(150),
        isNull,
      );
    });

    test('distinguishes explicit zero from unknown', () {
      final food = createInput(
        fiber: 0,
        sugar: 0,
      ).toEntity(
        id: 'manual_test',
      );

      expect(food.hasFiberData, isTrue);
      expect(food.hasSugarData, isTrue);

      expect(
        food.availableFiberForGrams(150),
        0,
      );

      expect(
        food.availableSugarForGrams(150),
        0,
      );
    });

    test('normalizes optional nutrients correctly', () {
      final food = createInput(
        fiber: 3,
        sugar: 6,
      ).toEntity(
        id: 'manual_test',
      );

      expect(
        food.fiberPer100g,
        closeTo(2, 0.000001),
      );

      expect(
        food.sugarPer100g,
        closeTo(4, 0.000001),
      );
    });
  });

  group('Manual Food Identity', () {
    test('assigns manual food source', () {
      final food = createInput().toEntity(
        id: 'manual_test',
      );

      expect(food.source, FoodSource.manual);
      expect(food.id, 'manual_test');
    });

    test('trims food name', () {
      final food = createInput(
        name: '  Homemade soup  ',
      ).toEntity(
        id: 'manual_soup',
      );

      expect(food.name, 'Homemade soup');
    });

    test('uses default category for empty category', () {
      final food = createInput(
        category: '  ',
      ).toEntity(
        id: 'manual_test',
      );

      expect(food.category, 'Other');
    });

    test('preserves serving amount and label', () {
      final food = createInput(
        servingAmount: 125.5,
      ).toEntity(
        id: 'manual_test',
      );

      expect(food.defaultServingAmount, 125.5);
      expect(food.detailServingAmount, 125.5);
      expect(food.servingLabel, '125.5 g');
    });

    test('does not assign external product metadata', () {
      final food = createInput().toEntity(
        id: 'manual_test',
      );

      expect(food.externalId, isNull);
      expect(food.imageUrl, isNull);
      expect(food.barcode, isNull);
      expect(food.isBranded, isFalse);
    });

    test('rejects non-manual identifiers', () {
      expect(
            () => createInput().toEntity(
          id: 'usda_123',
        ),
        throwsArgumentError,
      );
    });

    test('rejects empty manual identifier suffix', () {
      expect(
            () => createInput().toEntity(
          id: 'manual_',
        ),
        throwsArgumentError,
      );
    });

    test('rejects conversion of invalid input', () {
      expect(
            () => createInput(
          servingAmount: 0,
        ).toEntity(
          id: 'manual_test',
        ),
        throwsArgumentError,
      );
    });
  });
}
