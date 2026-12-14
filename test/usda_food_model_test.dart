
import 'package:flutter_test/flutter_test.dart';

import 'package:nutrivision/features/food_analysis/data/models/usda_food_model.dart';
import 'package:nutrivision/features/food_analysis/domain/entities/food_item_entity.dart';

Map<String, dynamic> nutrient(
    int id,
    String unit,
    Object? value,
    ) {
  return {
    'nutrientId': id,
    'unitName': unit,
    'value': value,
  };
}

Map<String, dynamic> nestedNutrient(
    int id,
    String unit,
    Object? amount,
    ) {
  return {
    'nutrient': {
      'id': id,
      'unitName': unit,
    },
    'amount': amount,
  };
}

List<Map<String, dynamic>> basicNutrients() {
  return [
    nutrient(1008, 'KCAL', 89),
    nutrient(1003, 'G', 1.09),
    nutrient(1005, 'G', 22.84),
    nutrient(1004, 'G', 0.33),
  ];
}

Map<String, dynamic> foodJson({
  Object? id = 123456,
  String description = 'Bananas, raw',
  String dataType = 'SR Legacy',
  List<Map<String, dynamic>>? nutrients,
  Map<String, dynamic> extra = const {},
}) {
  return {
    'fdcId': id,
    'description': description,
    'dataType': dataType,
    'foodNutrients': nutrients ?? basicNutrients(),
    ...extra,
  };
}

void main() {
  legacyUsdaFoodModelTests();
  group('USDA nutrition parsing', () {
    test('parses flat search response nutrients', () {
      final food = UsdaFoodModel.fromJson(
        foodJson(),
      );

      expect(food.id, 'usda_123456');
      expect(food.externalId, '123456');
      expect(food.source, FoodSource.usda);

      expect(food.caloriesPer100g, 89);
      expect(food.proteinPer100g, 1.09);
      expect(food.carbsPer100g, 22.84);
      expect(food.fatPer100g, 0.33);

      expect(food.servingUnit, ServingUnit.grams);
      expect(food.defaultServingGrams, 100);
      expect(food.detailServingGrams, 100);
    });

    test('parses nested food details nutrients', () {
      final food = UsdaFoodModel.fromJson(
        foodJson(
          nutrients: [
            nestedNutrient(1008, 'kcal', 89),
            nestedNutrient(1003, 'g', 1.09),
            nestedNutrient(1005, 'g', 22.84),
            nestedNutrient(1004, 'g', 0.33),
          ],
        ),
      );

      expect(food.caloriesPer100g, 89);
      expect(food.proteinPer100g, 1.09);
      expect(food.carbsPer100g, 22.84);
      expect(food.fatPer100g, 0.33);
    });

    test('preserves exact nutrition for 150 grams', () {
      final food = UsdaFoodModel.fromJson(
        foodJson(),
      );

      expect(
        food.exactCaloriesForGrams(150),
        closeTo(133.5, 0.0001),
      );

      expect(
        food.exactProteinForGrams(150),
        closeTo(1.635, 0.0001),
      );

      expect(
        food.exactCarbsForGrams(150),
        closeTo(34.26, 0.0001),
      );

      expect(
        food.exactFatForGrams(150),
        closeTo(0.495, 0.0001),
      );
    });

    test('prefers kcal over kilojoules', () {
      final food = UsdaFoodModel.fromJson(
        foodJson(
          nutrients: [
            nutrient(1062, 'KJ', 418.4),
            ...basicNutrients(),
          ],
        ),
      );

      expect(food.caloriesPer100g, 89);
    });

    test('converts kilojoules when kcal is missing', () {
      final nutrients = basicNutrients()
        ..removeAt(0)
        ..add(nutrient(1062, 'KJ', 418.4));

      final food = UsdaFoodModel.fromJson(
        foodJson(nutrients: nutrients),
      );

      expect(
        food.caloriesPer100g,
        closeTo(100, 0.0001),
      );
    });

    test('prefers specific Atwater for Foundation Foods', () {
      final food = UsdaFoodModel.fromJson(
        foodJson(
          dataType: 'Foundation',
          nutrients: [
            ...basicNutrients(),
            nutrient(2047, 'KCAL', 92),
            nutrient(2048, 'KCAL', 87),
          ],
        ),
      );

      expect(food.caloriesPer100g, 87);
    });

    test('uses general Atwater when specific is unavailable', () {
      final nutrients = basicNutrients()
        ..removeAt(0)
        ..add(nutrient(2047, 'KCAL', 92));

      final food = UsdaFoodModel.fromJson(
        foodJson(
          dataType: 'Foundation',
          nutrients: nutrients,
        ),
      );

      expect(food.caloriesPer100g, 92);
    });

    test('accepts numeric nutrient strings', () {
      final food = UsdaFoodModel.fromJson(
        foodJson(
          nutrients: [
            nutrient(1008, 'KCAL', '89'),
            nutrient(1003, 'G', '1.09'),
            nutrient(1005, 'G', '22.84'),
            nutrient(1004, 'G', '0.33'),
          ],
        ),
      );

      expect(food.caloriesPer100g, 89);
      expect(food.proteinPer100g, 1.09);
    });
  });

  group('Missing and invalid nutrition', () {
    test('missing fiber and sugar are unavailable', () {
      final food = UsdaFoodModel.fromJson(
        foodJson(),
      );

      expect(food.hasFiberData, isFalse);
      expect(food.hasSugarData, isFalse);
    });

    test('reported zero fiber and sugar are available', () {
      final food = UsdaFoodModel.fromJson(
        foodJson(
          nutrients: [
            ...basicNutrients(),
            nutrient(1079, 'G', 0),
            nutrient(2000, 'G', 0),
          ],
        ),
      );

      expect(food.fiberPer100g, 0);
      expect(food.sugarPer100g, 0);

      expect(food.hasFiberData, isTrue);
      expect(food.hasSugarData, isTrue);
    });

    test('preserves reported fiber and sugar', () {
      final food = UsdaFoodModel.fromJson(
        foodJson(
          nutrients: [
            ...basicNutrients(),
            nutrient(1079, 'G', 2.6),
            nutrient(2000, 'G', 12.23),
          ],
        ),
      );

      expect(food.fiberPer100g, 2.6);
      expect(food.sugarPer100g, 12.23);

      expect(food.hasFiberData, isTrue);
      expect(food.hasSugarData, isTrue);
    });

    test('rejects negative required nutrients', () {
      final nutrients = basicNutrients()
        ..[1] = nutrient(1003, 'G', -5);

      expect(
            () => UsdaFoodModel.fromJson(
          foodJson(nutrients: nutrients),
        ),
        throwsFormatException,
      );
    });

    test('rejects non-finite required nutrients', () {
      final nutrients = basicNutrients()
        ..[1] = nutrient(
          1003,
          'G',
          double.infinity,
        );

      expect(
            () => UsdaFoodModel.fromJson(
          foodJson(nutrients: nutrients),
        ),
        throwsFormatException,
      );
    });

    test('rejects missing required nutrients', () {
      final nutrients = basicNutrients()
        ..removeAt(3);

      expect(
            () => UsdaFoodModel.fromJson(
          foodJson(nutrients: nutrients),
        ),
        throwsFormatException,
      );
    });

    test('does not confuse milligrams with grams', () {
      final nutrients = basicNutrients()
        ..[1] = nutrient(1003, 'MG', 1090);

      expect(
            () => UsdaFoodModel.fromJson(
          foodJson(nutrients: nutrients),
        ),
        throwsFormatException,
      );
    });

    test('invalid optional nutrients remain unavailable', () {
      final food = UsdaFoodModel.fromJson(
        foodJson(
          nutrients: [
            ...basicNutrients(),
            nutrient(1079, 'G', -2),
            nutrient(2000, 'G', double.nan),
          ],
        ),
      );

      expect(food.hasFiberData, isFalse);
      expect(food.hasSugarData, isFalse);
    });
  });

  group('USDA metadata and identity', () {
    test('rejects invalid FDC identifiers', () {
      for (final id in [
        null,
        '',
        'invalid',
        -1,
        0,
      ]) {
        expect(
              () => UsdaFoodModel.fromJson(
            foodJson(id: id),
          ),
          throwsFormatException,
        );
      }
    });

    test('rejects an empty food description', () {
      expect(
            () => UsdaFoodModel.fromJson(
          foodJson(description: '   '),
        ),
        throwsFormatException,
      );
    });

    test('preserves branded food identity', () {
      final food = UsdaFoodModel.fromJson(
        foodJson(
          dataType: 'Branded',
          description: 'Banana snack',
          extra: {
            'brandName': 'Example Brand',
            'brandOwner': 'Example Company',
            'gtinUpc': '0123456789012',
          },
        ),
      );

      expect(food.isBranded, isTrue);
      expect(food.dataType, 'Branded');
      expect(food.brand, 'Example Brand');
      expect(food.brandOwner, 'Example Company');
      expect(food.barcode, '0123456789012');
    });

    test('identifies a non-branded food', () {
      final food = UsdaFoodModel.fromJson(
        foodJson(),
      );

      expect(food.isBranded, isFalse);
      expect(food.brand, isNull);
    });

    test('serializes USDA metadata', () {
      final food = UsdaFoodModel.fromJson(
        foodJson(
          dataType: 'Branded',
          extra: {
            'brandName': 'Example Brand',
            'brandOwner': 'Example Company',
          },
        ),
      );

      final json = food.toJson();

      expect(json['dataType'], 'Branded');
      expect(json['brandName'], 'Example Brand');
      expect(json['brandOwner'], 'Example Company');
      expect(json['source'], 'usda');
    });
  });

  group('USDA preparation detection', () {
    final examples = <String, String>{
      'Bananas, raw': 'Raw',
      'Bananas, fresh': 'Fresh',
      'Bananas, dried': 'Dried',
      'Bananas, dehydrated': 'Dehydrated',
      'Bananas, freeze-dried': 'Freeze-dried',
      'Bananas, freeze dried': 'Freeze-dried',
      'Chicken breast, grilled': 'Grilled',
      'Rice, uncooked': 'Uncooked',
      'Rice, cooked': 'Cooked',
      'Tuna, canned': 'Canned',
      'Strawberries, frozen': 'Frozen',
    };

    for (final entry in examples.entries) {
      test('detects ${entry.value}: ${entry.key}', () {
        final food = UsdaFoodModel.fromJson(
          foodJson(description: entry.key),
        );

        expect(food.preparation, entry.value);
      });
    }

    test('keeps fresh and dried nutrition distinct', () {
      final fresh = UsdaFoodModel.fromJson(
        foodJson(
          id: 101,
          description: 'Bananas, raw',
        ),
      );

      final driedNutrients = basicNutrients()
        ..[0] = nutrient(1008, 'KCAL', 336)
        ..[2] = nutrient(1005, 'G', 79);

      final dried = UsdaFoodModel.fromJson(
        foodJson(
          id: 102,
          description: 'Bananas, dried',
          nutrients: driedNutrients,
        ),
      );

      expect(fresh.id, isNot(dried.id));
      expect(fresh.preparation, 'Raw');
      expect(dried.preparation, 'Dried');

      expect(fresh.caloriesPer100g, 89);
      expect(dried.caloriesPer100g, 336);
    });
  });
}

void legacyUsdaFoodModelTests() {
  final searchJson = <String, dynamic>{
    'fdcId': 123456,
    'description': 'Chicken breast, grilled',
    'foodNutrients': [
      {
        'nutrientId': 1008,
        'unitName': 'KCAL',
        'value': 165,
      },
      {
        'nutrientId': 1003,
        'unitName': 'G',
        'value': 31,
      },
      {
        'nutrientId': 1005,
        'unitName': 'G',
        'value': 0,
      },
      {
        'nutrientId': 1004,
        'unitName': 'G',
        'value': 3.5,
      },
    ],
  };

  group('UsdaFoodModel legacy regression tests', () {
    test('maps USDA search response correctly', () {
      final food = UsdaFoodModel.fromJson(searchJson);

      expect(food.id, 'usda_123456');
      expect(food.externalId, '123456');
      expect(food.source, FoodSource.usda);
      expect(food.name, 'Chicken breast, grilled');
      expect(food.category, 'Chicken');
      expect(food.preparation, 'Grilled');
      expect(food.caloriesPer100g, 165);
      expect(food.proteinPer100g, 31);
      expect(food.carbsPer100g, 0);
      expect(food.fatPer100g, 3.5);
      expect(food.defaultServingGrams, 100);
    });

    test('maps USDA details response correctly', () {
      final food = UsdaFoodModel.fromJson({
        'fdcId': 789123,
        'description': 'Banana, raw',
        'foodNutrients': [
          {
            'nutrient': {
              'id': 1008,
              'unitName': 'kcal',
            },
            'amount': 89,
          },
          {
            'nutrient': {
              'id': 1003,
              'unitName': 'g',
            },
            'amount': 1.1,
          },
          {
            'nutrient': {
              'id': 1005,
              'unitName': 'g',
            },
            'amount': 22.8,
          },
          {
            'nutrient': {
              'id': 1004,
              'unitName': 'g',
            },
            'amount': 0.3,
          },
          {
            'nutrient': {
              'id': 1079,
              'unitName': 'g',
            },
            'amount': 2.6,
          },
          {
            'nutrient': {
              'id': 2000,
              'unitName': 'g',
            },
            'amount': 12.2,
          },
        ],
      });

      expect(food.id, 'usda_789123');
      expect(food.category, 'Fruits');
      expect(food.preparation, 'Raw');
      expect(food.caloriesPer100g, 89);
      expect(food.proteinPer100g, 1.1);
      expect(food.carbsPer100g, 22.8);
      expect(food.fatPer100g, 0.3);
      expect(food.fiberPer100g, 2.6);
      expect(food.sugarPer100g, 12.2);
    });

    test('calculates nutrition for custom serving size', () {
      final food = UsdaFoodModel.fromJson(searchJson);

      expect(food.caloriesForGrams(200), 330);
      expect(food.proteinForGrams(200), 62);
      expect(food.fatForGrams(200), 7);
      expect(food.caloriesForGrams(50), 83);
    });

    test('rejects missing food id', () {
      final json = Map<String, dynamic>.from(searchJson)
        ..remove('fdcId');

      expect(
            () => UsdaFoodModel.fromJson(json),
        throwsFormatException,
      );
    });

    test('rejects missing food description', () {
      final json = Map<String, dynamic>.from(searchJson)
        ..remove('description');

      expect(
            () => UsdaFoodModel.fromJson(json),
        throwsFormatException,
      );
    });

    test('rejects incomplete nutrition data', () {
      expect(
            () => UsdaFoodModel.fromJson({
          'fdcId': 123456,
          'description': 'Chicken',
          'foodNutrients': [],
        }),
        throwsFormatException,
      );
    });

    test('supports alternative energy nutrient ids', () {
      final food = UsdaFoodModel.fromJson({
        ...searchJson,
        'foodNutrients': [
          {
            'nutrientId': 2048,
            'unitName': 'kcal',
            'value': 165,
          },
          {
            'nutrientId': 1003,
            'unitName': 'g',
            'value': 31,
          },
          {
            'nutrientId': 1005,
            'unitName': 'g',
            'value': 0,
          },
          {
            'nutrientId': 1004,
            'unitName': 'g',
            'value': 3.5,
          },
        ],
      });

      expect(food.caloriesPer100g, 165);
    });

    test('preserves USDA source during serialization', () {
      final food = UsdaFoodModel.fromJson(searchJson);
      final json = food.toJson();

      expect(json['source'], 'usda');
      expect(json['externalId'], '123456');
      expect(json['id'], 'usda_123456');
      expect(json['caloriesPer100g'], 165);
    });
  });
}
