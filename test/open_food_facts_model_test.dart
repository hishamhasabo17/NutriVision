
import 'package:flutter_test/flutter_test.dart';
import 'package:nutrivision/features/food_analysis/data/models/open_food_facts_model.dart';
import 'package:nutrivision/features/food_analysis/domain/entities/food_item_entity.dart';

void main() {
  const imageUrl = 'https://images.example.com/nutella.jpg';

  final productJson = <String, dynamic>{
    'code': '3017620422003',
    'product_name': 'Nutella',
    'brands': 'Ferrero',
    'image_front_url': imageUrl,
    'product_quantity_unit': 'g',
    'nutriments': {
      'energy-kcal_100g': 539,
      'proteins_100g': 6.3,
      'carbohydrates_100g': 57.5,
      'fat_100g': 30.9,
      'fiber_100g': 3.4,
      'sugars_100g': 56.3,
    },
  };

  group('OpenFoodFactsModel', () {
    test('maps product identity correctly', () {
      final food =
      OpenFoodFactsModel.fromJson(productJson);

      expect(food.id, 'off_3017620422003');
      expect(food.externalId, '3017620422003');
      expect(food.barcode, '3017620422003');
      expect(food.name, 'Nutella');
      expect(food.brand, 'Ferrero');
      expect(food.source, FoodSource.openFoodFacts);
    });

    test('maps nutrition per 100 grams', () {
      final food =
      OpenFoodFactsModel.fromJson(productJson);

      expect(food.caloriesPer100g, 539);
      expect(food.proteinPer100g, 6.3);
      expect(food.carbsPer100g, 57.5);
      expect(food.fatPer100g, 30.9);
      expect(food.fiberPer100g, 3.4);
      expect(food.sugarPer100g, 56.3);
      expect(food.defaultServingGrams, 100);

      expect(food.hasFiberData, isTrue);
      expect(food.hasSugarData, isTrue);
    });

    test('maps product image URL', () {
      final food =
      OpenFoodFactsModel.fromJson(productJson);

      expect(food.imageUrl, imageUrl);
    });

    test('calculates custom serving nutrition', () {
      final food =
      OpenFoodFactsModel.fromJson(productJson);

      expect(food.caloriesForGrams(50), 270);
      expect(food.proteinForGrams(200), 13);
      expect(food.carbsForGrams(200), 115);
      expect(food.fatForGrams(200), 62);
    });

    test('converts kilojoules to kilocalories', () {
      final food = OpenFoodFactsModel.fromJson({
        ...productJson,
        'nutriments': {
          'energy-kj_100g': 418.4,
          'proteins_100g': 5,
          'carbohydrates_100g': 10,
          'fat_100g': 5,
        },
      });

      expect(
        food.caloriesPer100g,
        closeTo(100, 0.001),
      );
    });

    test('supports numeric string nutrition values', () {
      final food = OpenFoodFactsModel.fromJson({
        ...productJson,
        'nutriments': {
          'energy-kcal_100g': '539',
          'proteins_100g': '6.3',
          'carbohydrates_100g': '57.5',
          'fat_100g': '30.9',
        },
      });

      expect(food.caloriesPer100g, 539);
      expect(food.proteinPer100g, 6.3);
      expect(food.carbsPer100g, 57.5);
      expect(food.fatPer100g, 30.9);
    });

    test('rejects missing product barcode', () {
      final json =
      Map<String, dynamic>.from(productJson)
        ..remove('code');

      expect(
            () => OpenFoodFactsModel.fromJson(json),
        throwsFormatException,
      );
    });

    test('rejects missing product name', () {
      final json =
      Map<String, dynamic>.from(productJson)
        ..remove('product_name');

      expect(
            () => OpenFoodFactsModel.fromJson(json),
        throwsFormatException,
      );
    });

    test('rejects missing required nutrients', () {
      expect(
            () => OpenFoodFactsModel.fromJson({
          ...productJson,
          'nutriments': {
            'energy-kcal_100g': 539,
          },
        }),
        throwsFormatException,
      );
    });

    test('rejects negative nutrition values', () {
      expect(
            () => OpenFoodFactsModel.fromJson({
          ...productJson,
          'nutriments': {
            'energy-kcal_100g': 539,
            'proteins_100g': -6,
            'carbohydrates_100g': 57,
            'fat_100g': 30,
          },
        }),
        throwsFormatException,
      );
    });


    test('supports volume-based products', () {
      final food = OpenFoodFactsModel.fromJson({
        ...productJson,
        'product_name': 'Orange Juice',
        'product_quantity_unit': 'ml',
        'nutriments': {
          'energy-kcal_100g': 45,
          'proteins_100g': 0.7,
          'carbohydrates_100g': 10.4,
          'fat_100g': 0.2,
        },
      });

      expect(food.isLiquid, isTrue);
      expect(food.servingUnit, ServingUnit.milliliters);
      expect(food.servingUnitSymbol, 'ml');
      expect(food.defaultServingAmount, 100);

      expect(food.caloriesForGrams(250), 113);
      expect(food.carbsForGrams(250), 26);
    });


    test('detects liquids from package quantity', () {
      final json = Map<String, dynamic>.from(
        productJson,
      )..remove('product_quantity_unit');

      final food = OpenFoodFactsModel.fromJson({
        ...json,
        'product_name': 'Water',
        'quantity': '600 ml',
      });

      expect(food.isLiquid, isTrue);
      expect(food.servingUnitSymbol, 'ml');
    });

    test('detects liquids measured in liters', () {
      final food = OpenFoodFactsModel.fromJson({
        ...productJson,
        'product_quantity_unit': 'l',
        'quantity': '1.5 L',
      });

      expect(food.servingUnit, ServingUnit.milliliters);
      expect(food.defaultServingAmount, 100);
    });

    test('preserves grams for solid foods', () {
      final food = OpenFoodFactsModel.fromJson(
        productJson,
      );

      expect(food.isLiquid, isFalse);
      expect(food.servingUnit, ServingUnit.grams);
      expect(food.servingUnitSymbol, 'g');
    });

    test('rejects conflicting serving units', () {
      expect(
            () => OpenFoodFactsModel.fromJson({
          ...productJson,
          'product_quantity_unit': 'ml',
          'serving_quantity_unit': 'g',
        }),
        throwsFormatException,
      );
    });

    test('calculates zero calorie liquid servings', () {
      final food = OpenFoodFactsModel.fromJson({
        ...productJson,
        'product_name': 'Water',
        'product_quantity_unit': 'ml',
        'nutriments': {
          'energy-kcal_100g': 0,
          'proteins_100g': 0,
          'carbohydrates_100g': 0,
          'fat_100g': 0,
        },
      });

      expect(food.isLiquid, isTrue);
      expect(food.caloriesForGrams(500), 0);
      expect(food.proteinForGrams(500), 0);
      expect(food.carbsForGrams(500), 0);
      expect(food.fatForGrams(500), 0);
    });

    test('serializes liquid serving unit', () {
      final food = OpenFoodFactsModel.fromJson({
        ...productJson,
        'product_quantity_unit': 'ml',
      });

      final json = food.toJson();

      expect(json['servingUnit'], 'milliliters');
      expect(json['servingLabel'], '100 ml serving');
      expect(json['defaultServingGrams'], 100);
    });



    test('supports products without an image', () {
      final json =
      Map<String, dynamic>.from(productJson)
        ..remove('image_front_url');

      final food =
      OpenFoodFactsModel.fromJson(json);

      expect(food.imageUrl, isNull);
      expect(food.name, 'Nutella');
    });

    test('ignores invalid image URLs', () {
      final food = OpenFoodFactsModel.fromJson({
        ...productJson,
        'image_front_url': 'invalid-url',
      });

      expect(food.imageUrl, isNull);
    });

    test('preserves product data during serialization', () {
      final food =
      OpenFoodFactsModel.fromJson(productJson);

      final json = food.toJson();

      expect(json['source'], 'openFoodFacts');
      expect(json['barcode'], '3017620422003');
      expect(json['externalId'], '3017620422003');
      expect(json['brand'], 'Ferrero');
      expect(json['imageUrl'], imageUrl);
    });

    // ==========================================
    // Nutrition Availability Tests
    // ==========================================

    test(
      'distinguishes missing optional nutrients from zero',
          () {
        final food = OpenFoodFactsModel.fromJson({
          ...productJson,
          'nutriments': {
            'energy-kcal_100g': 539,
            'proteins_100g': 6.3,
            'carbohydrates_100g': 57.5,
            'fat_100g': 30.9,
          },
        });

        expect(food.hasFiberData, isFalse);
        expect(food.hasSugarData, isFalse);

        expect(
          food.availableFiberForGrams(100),
          isNull,
        );

        expect(
          food.availableSugarForGrams(100),
          isNull,
        );
      },
    );

    test('preserves real zero nutrient values', () {
      final food = OpenFoodFactsModel.fromJson({
        ...productJson,
        'nutriments': {
          'energy-kcal_100g': 0,
          'proteins_100g': 0,
          'carbohydrates_100g': 0,
          'fat_100g': 0,
          'fiber_100g': 0,
          'sugars_100g': 0,
        },
      });

      expect(food.hasFiberData, isTrue);
      expect(food.hasSugarData, isTrue);

      expect(food.availableFiberForGrams(100), 0);
      expect(food.availableSugarForGrams(100), 0);
    });

    test('handles partial optional nutrition data', () {
      final food = OpenFoodFactsModel.fromJson({
        ...productJson,
        'nutriments': {
          'energy-kcal_100g': 539,
          'proteins_100g': 6.3,
          'carbohydrates_100g': 57.5,
          'fat_100g': 30.9,
          'sugars_100g': 56.3,
        },
      });

      expect(food.hasFiberData, isFalse);
      expect(food.hasSugarData, isTrue);

      expect(
        food.availableFiberForGrams(50),
        isNull,
      );

      expect(
        food.availableSugarForGrams(50),
        28,
      );
    });

    test('serializes nutrient availability metadata', () {
      final food = OpenFoodFactsModel.fromJson({
        ...productJson,
        'nutriments': {
          'energy-kcal_100g': 539,
          'proteins_100g': 6.3,
          'carbohydrates_100g': 57.5,
          'fat_100g': 30.9,
          'sugars_100g': 0,
        },
      });

      final json = food.toJson();

      expect(json['hasFiberData'], isFalse);
      expect(json['hasSugarData'], isTrue);
      expect(json['sugarPer100g'], 0);
    });
  });

  group('Open Food Facts quantity unit formats', () {
    final examples = <String, ServingUnit>{
      '500 ml': ServingUnit.milliliters,
      '1.5 litres': ServingUnit.milliliters,
      '250 milliliters': ServingUnit.milliliters,
      '12 fl. oz.': ServingUnit.milliliters,
      '٣٣٠ مل': ServingUnit.milliliters,
      '١٫٥ لتر': ServingUnit.milliliters,
      '500 grams': ServingUnit.grams,
      '2 kilograms': ServingUnit.grams,
      '100 milligrams': ServingUnit.grams,
      '250 جرام': ServingUnit.grams,
    };

    for (final entry in examples.entries) {
      test('detects quantity unit: ${entry.key}', () {
        final json = Map<String, dynamic>.from(
          productJson,
        )..remove('product_quantity_unit');

        final food = OpenFoodFactsModel.fromJson({
          ...json,
          'quantity': entry.key,
        });

        expect(food.servingUnit, entry.value);

        expect(food.defaultServingAmount, 100);
      });
    }

    test('does not rescale normalized per 100 nutrition', () {
      final food = OpenFoodFactsModel.fromJson({
        ...productJson,
        'nutrition_data_per': 'serving',
        'serving_quantity': 20,
        'serving_quantity_unit': 'g',
        'nutriments': {
          'energy-kcal_100g': 500,
          'energy-kcal_serving': 100,
          'proteins_100g': 10,
          'carbohydrates_100g': 50,
          'fat_100g': 30,
        },
      });

      expect(food.caloriesPer100g, 500);
      expect(food.caloriesForGrams(20), 100);
    });

    test('rejects ambiguous mass and volume descriptions', () {
      final json = Map<String, dynamic>.from(
        productJson,
      )..remove('product_quantity_unit');

      expect(
            () => OpenFoodFactsModel.fromJson({
          ...json,
          'quantity': '500 ml / 520 g',
        }),
        throwsFormatException,
      );
    });
  });

}
