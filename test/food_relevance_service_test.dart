
import 'package:flutter_test/flutter_test.dart';
import 'package:nutrivision/features/food_analysis/data/models/usda_food_model.dart';
import 'package:nutrivision/features/food_analysis/data/services/food_relevance_service.dart';
import 'package:nutrivision/features/food_analysis/domain/entities/food_item_entity.dart';

UsdaFoodModel makeFood({
  required String id,
  required String name,
  String preparation = '',
  String category = 'Fruits',
  String dataType = 'SR Legacy',
  String? brandName,
  double calories = 89,
}) {
  return UsdaFoodModel(
    id: 'usda_$id',
    externalId: id,
    name: name,
    preparation: preparation,
    emoji: '🍽️',
    category: category,
    servingLabel: '100g serving',
    defaultServingGrams: 100,
    detailServingGrams: 100,
    caloriesPer100g: calories,
    proteinPer100g: 1,
    carbsPer100g: 20,
    fatPer100g: 0.3,
    dataType: dataType,
    brandName: brandName,
  );
}

void main() {
  final rawBanana = makeFood(
    id: '1',
    name: 'Bananas, raw',
    preparation: 'Raw',
  );

  final brandedBanana = makeFood(
    id: '2',
    name: 'BANANA',
    dataType: 'Branded',
    brandName: 'Example Brand',
    calories: 312,
  );

  final driedBanana = makeFood(
    id: '3',
    name: 'Banana, dried',
    preparation: 'Dried',
    calories: 336,
  );

  final driedPeach = makeFood(
    id: '4',
    name: 'Peach, dried',
    preparation: 'Dried',
    calories: 239,
  );

  final bananaChips = makeFood(
    id: '5',
    name: 'Banana chips',
    calories: 519,
  );

  final foods = <FoodItemEntity>[
    brandedBanana,
    driedPeach,
    driedBanana,
    bananaChips,
    rawBanana,
  ];

  group('Food relevance filtering', () {
    test('excludes unrelated dried fruits', () {
      final results =
      FoodRelevanceService.filter(
        foods,
        query: 'dried banana',
      );

      expect(
        results.map((food) => food.id),
        ['usda_3'],
      );
    });

    test('matches singular and plural names', () {
      expect(
        FoodRelevanceService.matches(
          rawBanana,
          query: 'banana',
        ),
        isTrue,
      );
    });

    test('ignores case and extra spaces', () {
      expect(
        FoodRelevanceService.matches(
          rawBanana,
          query: '  BANANA   RAW  ',
        ),
        isTrue,
      );
    });

    test('supports reversed word order', () {
      expect(
        FoodRelevanceService.matches(
          driedBanana,
          query: 'dried banana',
        ),
        isTrue,
      );
    });

    test('supports known preparation synonyms', () {
      expect(
        FoodRelevanceService.matches(
          driedBanana,
          query: 'dehydrated banana',
        ),
        isTrue,
      );
    });

    test('does not match only preparation words', () {
      expect(
        FoodRelevanceService.matches(
          driedPeach,
          query: 'dried banana',
        ),
        isFalse,
      );
    });

    test('matches branded product searches', () {
      expect(
        FoodRelevanceService.matches(
          brandedBanana,
          query: 'Example Brand banana',
        ),
        isTrue,
      );
    });

    test('returns no foods for unknown queries', () {
      final results =
      FoodRelevanceService.filter(
        foods,
        query: 'unknown food',
      );

      expect(results, isEmpty);
    });
  });

  group('Food relevance ranking', () {
    test('ranks raw banana above branded banana', () {
      final results =
      FoodRelevanceService.rank(
        foods,
        query: 'banana',
      );

      expect(results.first.id, 'usda_1');
    });

    test('ranks dried banana for explicit query', () {
      final results =
      FoodRelevanceService.rank(
        foods,
        query: 'dried banana',
      );

      expect(results.first.id, 'usda_3');
    });

    test('ranks banana chips for explicit query', () {
      final results =
      FoodRelevanceService.rank(
        foods,
        query: 'banana chips',
      );

      expect(results.first.id, 'usda_5');
    });

    test('ranks requested branded products first', () {
      final results =
      FoodRelevanceService.rank(
        foods,
        query: 'Example Brand banana',
      );

      expect(results.first.id, 'usda_2');
    });

    test('prefers fresh fruit over ambiguous names', () {
      final ambiguousBanana = makeFood(
        id: '6',
        name: 'BANANA',
        dataType: 'Unknown',
        calories: 336,
      );

      final results =
      FoodRelevanceService.rank(
        [
          ambiguousBanana,
          rawBanana,
        ],
        query: 'banana',
      );

      expect(results.first.id, 'usda_1');
    });

    test('does not modify input or nutrition', () {
      final originalIds =
      foods.map((food) => food.id).toList();

      final results =
      FoodRelevanceService.rank(
        foods,
        query: 'banana',
      );

      expect(
        foods.map((food) => food.id),
        originalIds,
      );

      expect(results.length, foods.length);

      expect(
        results
            .firstWhere(
              (food) => food.id == 'usda_2',
        )
            .caloriesPer100g,
        312,
      );
    });

    test('preserves result order for empty query', () {
      final results =
      FoodRelevanceService.rank(
        foods,
        query: '',
      );

      expect(results, orderedEquals(foods));
    });

    test('preserves API order for equal scores', () {
      final first = makeFood(
        id: '10',
        name: 'Banana, raw',
        preparation: 'Raw',
      );

      final second = makeFood(
        id: '11',
        name: 'Banana, raw',
        preparation: 'Raw',
      );

      final results =
      FoodRelevanceService.rank(
        [second, first],
        query: 'banana',
      );

      expect(
        results.map((food) => food.id),
        ['usda_11', 'usda_10'],
      );
    });
  });

  group('Food fallback queries', () {
    test('extracts main ingredient from dried banana', () {
      expect(
        FoodRelevanceService.fallbackQuery(
          'dried banana',
        ),
        'banana',
      );
    });

    test('extracts chicken breast from grilled query', () {
      expect(
        FoodRelevanceService.fallbackQuery(
          'grilled chicken breast',
        ),
        'chicken breast',
      );
    });

    test('preserves plain ingredient query', () {
      expect(
        FoodRelevanceService.fallbackQuery(
          'banana',
        ),
        'banana',
      );
    });

    test('avoids preparation-only fallback requests', () {
      expect(
        FoodRelevanceService.fallbackQuery(
          'dried',
        ),
        isEmpty,
      );
    });
  });
}
