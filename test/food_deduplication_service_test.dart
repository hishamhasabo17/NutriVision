
import 'package:flutter_test/flutter_test.dart';

import 'package:nutrivision/features/food_analysis/data/models/usda_food_model.dart';
import 'package:nutrivision/features/food_analysis/data/services/food_deduplication_service.dart';
import 'package:nutrivision/features/food_analysis/domain/entities/food_item_entity.dart';

UsdaFoodModel makeFood({
  required String id,
  String name = 'Banana, raw',
  String preparation = 'Raw',
  String category = 'Fruits',
  String? dataType = 'SR Legacy',
  String? brandName,
  String? brandOwner,
  String? barcode,
  double calories = 89,
  double protein = 1.09,
  double carbs = 22.84,
  double fat = 0.33,
  double? fiber = 2.6,
  double? sugar = 12.23,
  ServingUnit servingUnit = ServingUnit.grams,
  double servingAmount = 100,
}) {
  return UsdaFoodModel(
    id: 'usda_$id',
    externalId: id,
    name: name,
    preparation: preparation,
    emoji: '🍌',
    category: category,
    servingLabel: '100 serving',
    servingUnit: servingUnit,
    defaultServingGrams: servingAmount,
    detailServingGrams: servingAmount,
    caloriesPer100g: calories,
    proteinPer100g: protein,
    carbsPer100g: carbs,
    fatPer100g: fat,
    fiberPer100g: fiber,
    sugarPer100g: sugar,
    hasFiberData: fiber != null,
    hasSugarData: sugar != null,
    dataType: dataType,
    brandName: brandName,
    brandOwner: brandOwner,
    barcode: barcode,
  );
}

void main() {
  group('FoodDeduplicationService', () {
    test('returns empty results for empty input', () {
      expect(
        FoodDeduplicationService.deduplicate([]),
        isEmpty,
      );
    });

    test('removes duplicate USDA identifiers', () {
      final food = makeFood(id: '1');

      final results =
      FoodDeduplicationService.deduplicate([
        food,
        food,
      ]);

      expect(results, hasLength(1));
      expect(results.first.id, 'usda_1');
    });

    test('removes identical content with different IDs', () {
      final results =
      FoodDeduplicationService.deduplicate([
        makeFood(id: '1'),
        makeFood(id: '2'),
      ]);

      expect(results, hasLength(1));
      expect(results.first.id, 'usda_1');
    });

    test('ignores case and extra whitespace', () {
      final results =
      FoodDeduplicationService.deduplicate([
        makeFood(
          id: '1',
          name: 'Banana, raw',
        ),
        makeFood(
          id: '2',
          name: '  BANANA,   RAW  ',
        ),
      ]);

      expect(results, hasLength(1));
    });

    test('normalizes known plural food names', () {
      final results =
      FoodDeduplicationService.deduplicate([
        makeFood(
          id: '1',
          name: 'Banana, raw',
        ),
        makeFood(
          id: '2',
          name: 'Bananas, raw',
        ),
      ]);

      expect(results, hasLength(1));
    });

    test('preserves fresh and dried food variants', () {
      final results =
      FoodDeduplicationService.deduplicate([
        makeFood(id: '1'),
        makeFood(
          id: '2',
          name: 'Banana, dried',
          preparation: 'Dried',
          calories: 336,
          carbs: 79,
        ),
      ]);

      expect(results, hasLength(2));
    });

    test('preserves different nutrition values', () {
      final results =
      FoodDeduplicationService.deduplicate([
        makeFood(id: '1', calories: 89),
        makeFood(id: '2', calories: 110),
      ]);

      expect(results, hasLength(2));
    });

    test('preserves different preparation methods', () {
      final results =
      FoodDeduplicationService.deduplicate([
        makeFood(id: '1', preparation: 'Raw'),
        makeFood(id: '2', preparation: 'Cooked'),
      ]);

      expect(results, hasLength(2));
    });

    test('preserves different branded products', () {
      final results =
      FoodDeduplicationService.deduplicate([
        makeFood(
          id: '1',
          dataType: 'Branded',
          brandName: 'Brand A',
          barcode: '12345678',
        ),
        makeFood(
          id: '2',
          dataType: 'Branded',
          brandName: 'Brand B',
          barcode: '87654321',
        ),
      ]);

      expect(results, hasLength(2));
    });

    test('removes identical branded product records', () {
      final results =
      FoodDeduplicationService.deduplicate([
        makeFood(
          id: '1',
          dataType: 'Branded',
          brandName: 'Brand A',
          barcode: '12345678',
        ),
        makeFood(
          id: '2',
          dataType: 'Branded',
          brandName: 'Brand A',
          barcode: '12345678',
        ),
      ]);

      expect(results, hasLength(1));
    });

    test('preserves products with different barcodes', () {
      final results =
      FoodDeduplicationService.deduplicate([
        makeFood(
          id: '1',
          dataType: 'Branded',
          brandName: 'Brand A',
          barcode: '12345678',
        ),
        makeFood(
          id: '2',
          dataType: 'Branded',
          brandName: 'Brand A',
          barcode: '87654321',
        ),
      ]);

      expect(results, hasLength(2));
    });

    test('preserves branded records without barcode', () {
      final results =
      FoodDeduplicationService.deduplicate([
        makeFood(
          id: '1',
          dataType: 'Branded',
          brandName: 'Brand A',
        ),
        makeFood(
          id: '2',
          dataType: 'Branded',
          brandName: 'Brand A',
        ),
      ]);

      expect(results, hasLength(2));
    });

    test('preserves different USDA data types', () {
      final results =
      FoodDeduplicationService.deduplicate([
        makeFood(
          id: '1',
          dataType: 'Foundation',
        ),
        makeFood(
          id: '2',
          dataType: 'SR Legacy',
        ),
      ]);

      expect(results, hasLength(2));
    });

    test('preserves records with unknown data type', () {
      final results =
      FoodDeduplicationService.deduplicate([
        makeFood(id: '1', dataType: null),
        makeFood(id: '2', dataType: null),
      ]);

      expect(results, hasLength(2));
    });

    test('distinguishes missing fiber from real zero', () {
      final results =
      FoodDeduplicationService.deduplicate([
        makeFood(id: '1', fiber: null),
        makeFood(id: '2', fiber: 0),
      ]);

      expect(results, hasLength(2));
    });

    test('distinguishes missing sugar from real zero', () {
      final results =
      FoodDeduplicationService.deduplicate([
        makeFood(id: '1', sugar: null),
        makeFood(id: '2', sugar: 0),
      ]);

      expect(results, hasLength(2));
    });

    test('preserves mass and volume based records', () {
      final results =
      FoodDeduplicationService.deduplicate([
        makeFood(
          id: '1',
          servingUnit: ServingUnit.grams,
        ),
        makeFood(
          id: '2',
          servingUnit: ServingUnit.milliliters,
        ),
      ]);

      expect(results, hasLength(2));
    });

    test('preserves different default serving amounts', () {
      final results =
      FoodDeduplicationService.deduplicate([
        makeFood(id: '1', servingAmount: 100),
        makeFood(id: '2', servingAmount: 200),
      ]);

      expect(results, hasLength(2));
    });

    test('preserves original result order', () {
      final foods = [
        makeFood(id: '3', name: 'Apple, raw'),
        makeFood(id: '1'),
        makeFood(id: '2'),
        makeFood(id: '4', name: 'Orange, raw'),
      ];

      final results =
      FoodDeduplicationService.deduplicate(
        foods,
      );

      expect(
        results.map((food) => food.id).toList(),
        ['usda_3', 'usda_1', 'usda_4'],
      );

      expect(foods, hasLength(4));
    });
  });
}
