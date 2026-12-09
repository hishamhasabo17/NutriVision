
import 'package:flutter_test/flutter_test.dart';

import 'package:nutrivision/core/services/food_image_service.dart';

import 'package:nutrivision/features/food_analysis/data/services/featured_foods_catalog.dart';

import 'package:nutrivision/features/food_analysis/domain/entities/food_item_entity.dart';

FoodItemEntity makeFood({
  required int fdcId,
  required String name,
  String preparation = '',
  FoodSource source = FoodSource.usda,
  String? dataType = 'SR Legacy',
  String? brandName,
  String? brandOwner,
  String? barcode,
  String? id,
  String? externalId,
  ServingUnit servingUnit = ServingUnit.grams,
}) {
  return FoodItemEntity(
    id: id ?? 'usda_$fdcId',
    externalId: externalId ?? fdcId.toString(),
    name: name,
    preparation: preparation,
    emoji: '🍽️',
    category: FoodImageService.categoryFor(name),
    servingLabel: '100g serving',
    servingUnit: servingUnit,
    defaultServingGrams: 100,
    detailServingGrams: 100,
    caloriesPer100g: 100,
    proteinPer100g: 10,
    carbsPer100g: 10,
    fatPer100g: 2,
    source: source,
    dataType: dataType,
    brandName: brandName,
    brandOwner: brandOwner,
    barcode: barcode,
  );
}

const basePath = 'assets/images/foods';

void main() {
  group('Featured USDA food images', () {
    final featuredFoods = [
      (
      id: 171477,
      name: 'Chicken, broilers or fryers, breast, '
          'meat only, cooked, roasted',
      preparation: 'Roasted',
      asset: null,
      emoji: '🍗',
      ),
      (
      id: 173424,
      name: 'Egg, whole, cooked, hard-boiled',
      preparation: 'Boiled',
      asset: '$basePath/boiled_egg.webp',
      emoji: '🍳',
      ),
      (
      id: 171986,
      name: 'Fish, tuna, light, canned in water, '
          'without salt, drained solids',
      preparation: 'Canned',
      asset: '$basePath/tuna.webp',
      emoji: '🐟',
      ),
      (
      id: 168878,
      name: 'Rice, white, long-grain, regular, '
          'cooked, enriched',
      preparation: 'Cooked',
      asset: '$basePath/white_rice.webp',
      emoji: '🍚',
      ),
      (
      id: 173905,
      name: 'Cereals, oats, regular and quick, '
          'cooked with water, without salt',
      preparation: 'Cooked',
      asset: '$basePath/oatmeal.webp',
      emoji: '🥣',
      ),
      (
      id: 173944,
      name: 'Bananas, raw',
      preparation: 'Raw',
      asset: '$basePath/banana.webp',
      emoji: '🍌',
      ),
      (
      id: 171688,
      name: 'Apples, raw, with skin',
      preparation: 'Raw',
      asset: '$basePath/apple.webp',
      emoji: '🍎',
      ),
      (
      id: 170093,
      name: 'Potatoes, baked, flesh and skin, '
          'without salt',
      preparation: 'Baked',
      asset: null,
      emoji: '🥔',
      ),
      (
      id: 169967,
      name: 'Broccoli, cooked, boiled, '
          'drained, without salt',
      preparation: 'Boiled',
      asset: null,
      emoji: '🥦',
      ),
    ];

    for (final fixture in featuredFoods) {
      test(
        'maps featured USDA food ${fixture.id}',
            () {
          final food = makeFood(
            fdcId: fixture.id,
            name: fixture.name,
            preparation: fixture.preparation,
          );

          expect(
            FoodImageService.assetForFood(food),
            fixture.asset,
          );

          expect(
            FoodImageService.emojiForFood(food),
            fixture.emoji,
          );
        },
      );
    }

    test('image fixtures cover the entire featured catalog', () {
      expect(
        featuredFoods.map((food) => food.id).toList(),
        FeaturedFoodsCatalog.foods
            .map((definition) => definition.fdcId)
            .toList(),
      );
    });

    test('featured names satisfy catalog validation', () {
      for (final fixture in featuredFoods) {
        final definition =
        FeaturedFoodsCatalog.foods.firstWhere(
              (food) => food.fdcId == fixture.id,
        );

        expect(
          definition.matchesName(fixture.name),
          isTrue,
          reason: 'Invalid fixture for ${fixture.id}',
        );
      }
    });

    test('supports case and punctuation normalization', () {
      final food = makeFood(
        fdcId: 173424,
        name: 'EGG, WHOLE, COOKED, HARD-BOILED',
        preparation: 'BOILED',
      );

      expect(
        FoodImageService.assetForFood(food),
        '$basePath/boiled_egg.webp',
      );
    });
  });

  group('Featured food image safety', () {
    test('rejects incorrect food description', () {
      final food = makeFood(
        fdcId: 171688,
        name: 'Apple juice',
      );

      expect(
        FoodImageService.assetForFood(food),
        isNull,
      );

      expect(
        FoodImageService.emojiForFood(food),
        '🍽️',
      );
    });

    test('rejects incorrect internal food ID', () {
      final food = makeFood(
        fdcId: 171688,
        id: 'usda_999999',
        name: 'Apples, raw, with skin',
        preparation: 'Raw',
      );

      expect(
        FoodImageService.assetForFood(food),
        isNull,
      );

      expect(
        FoodImageService.emojiForFood(food),
        '🍽️',
      );
    });

    test('rejects incompatible preparation', () {
      final food = makeFood(
        fdcId: 171688,
        name: 'Apples, raw, with skin',
        preparation: 'Baked',
      );

      expect(
        FoodImageService.assetForFood(food),
        isNull,
      );
    });

    test('rejects contradictory food description', () {
      final food = makeFood(
        fdcId: 171688,
        name: 'Apples, raw, with skin, juice',
        preparation: 'Raw',
      );

      expect(
        FoodImageService.assetForFood(food),
        isNull,
      );
    });

    test('rejects tuna containing oil', () {
      final food = makeFood(
        fdcId: 171986,
        name: 'Fish, tuna, light, canned in water, '
            'without salt, drained solids, oil',
        preparation: 'Canned',
      );

      expect(
        FoodImageService.assetForFood(food),
        isNull,
      );
    });

    test('rejects oats prepared with milk', () {
      final food = makeFood(
        fdcId: 173905,
        name: 'Cereals, oats, cooked with water, '
            'without salt, milk',
        preparation: 'Cooked',
      );

      expect(
        FoodImageService.assetForFood(food),
        isNull,
      );
    });

    test('rejects branded USDA products', () {
      final food = makeFood(
        fdcId: 173944,
        name: 'Bananas, raw',
        preparation: 'Raw',
        dataType: 'Branded',
      );

      expect(
        FoodImageService.assetForFood(food),
        isNull,
      );

      expect(
        FoodImageService.emojiForFood(food),
        '📦',
      );
    });

    test('rejects foods with commercial brand names', () {
      final food = makeFood(
        fdcId: 173944,
        name: 'Bananas, raw',
        preparation: 'Raw',
        brandName: 'Commercial Brand',
      );

      expect(
        FoodImageService.assetForFood(food),
        isNull,
      );

      expect(
        FoodImageService.emojiForFood(food),
        '📦',
      );
    });

    test('rejects foods with commercial brand owners', () {
      final food = makeFood(
        fdcId: 173944,
        name: 'Bananas, raw',
        preparation: 'Raw',
        brandOwner: 'Commercial Company',
      );

      expect(
        FoodImageService.assetForFood(food),
        isNull,
      );
    });

    test('rejects foods with commercial barcodes', () {
      final food = makeFood(
        fdcId: 173944,
        name: 'Bananas, raw',
        preparation: 'Raw',
        barcode: '1234567890123',
      );

      expect(
        FoodImageService.assetForFood(food),
        isNull,
      );

      expect(
        FoodImageService.emojiForFood(food),
        '📦',
      );
    });

    test('rejects unsupported USDA data types', () {
      final food = makeFood(
        fdcId: 171688,
        name: 'Apples, raw, with skin',
        preparation: 'Raw',
        dataType: 'Unknown',
      );

      expect(
        FoodImageService.assetForFood(food),
        isNull,
      );

      expect(
        FoodImageService.emojiForFood(food),
        '🍽️',
      );
    });

    test('rejects missing USDA data type', () {
      final food = makeFood(
        fdcId: 171688,
        name: 'Apples, raw, with skin',
        preparation: 'Raw',
        dataType: null,
      );

      expect(
        FoodImageService.assetForFood(food),
        isNull,
      );
    });

    test('rejects incompatible serving units', () {
      final food = makeFood(
        fdcId: 171688,
        name: 'Apples, raw, with skin',
        preparation: 'Raw',
        servingUnit: ServingUnit.milliliters,
      );

      expect(
        FoodImageService.assetForFood(food),
        isNull,
      );
    });

    test('rejects malformed external IDs', () {
      final food = makeFood(
        fdcId: 171688,
        name: 'Apples, raw, with skin',
        preparation: 'Raw',
        externalId: 'invalid',
      );

      expect(
        FoodImageService.assetForFood(food),
        isNull,
      );
    });

    test('rejects noncanonical external IDs', () {
      final food = makeFood(
        fdcId: 171688,
        name: 'Apples, raw, with skin',
        preparation: 'Raw',
        externalId: '0171688',
      );

      expect(
        FoodImageService.assetForFood(food),
        isNull,
      );
    });

    test('manual foods cannot use featured USDA mappings', () {
      final food = makeFood(
        fdcId: 171688,
        name: 'Apples, raw, with skin',
        preparation: 'Raw',
        source: FoodSource.manual,
      );

      expect(
        FoodImageService.assetForFood(food),
        isNull,
      );

      expect(
        FoodImageService.emojiForFood(food),
        '🍽️',
      );
    });

    test('Open Food Facts products use commercial fallback', () {
      final food = makeFood(
        fdcId: 171688,
        name: 'Apples, raw, with skin',
        preparation: 'Raw',
        source: FoodSource.openFoodFacts,
      );

      expect(
        FoodImageService.assetForFood(food),
        isNull,
      );

      expect(
        FoodImageService.emojiForFood(food),
        '📦',
      );
    });
  });

  group('Existing food image compatibility', () {
    test('legacy mock chicken keeps its original image', () {
      final food = makeFood(
        fdcId: 171477,
        id: 'food_chicken_breast',
        name: 'Chicken Breast',
        preparation: 'Grilled',
        source: FoodSource.mock,
      );

      expect(
        FoodImageService.assetForFood(food),
        '$basePath/chicken_breast.webp',
      );
    });

    test('legacy mock banana keeps its original image', () {
      final food = makeFood(
        fdcId: 173944,
        id: 'food_banana',
        name: 'Banana',
        preparation: 'Fresh',
        source: FoodSource.mock,
      );

      expect(
        FoodImageService.assetForFood(food),
        '$basePath/banana.webp',
      );

      expect(
        FoodImageService.emojiForFood(food),
        '🍌',
      );
    });

    test('ordinary USDA foods retain safe image matching', () {
      final food = makeFood(
        fdcId: 999999,
        name: 'Grilled chicken breast',
        preparation: 'Grilled',
      );

      expect(
        FoodImageService.assetForFood(food),
        '$basePath/chicken_breast.webp',
      );
    });

    test('unknown composite foods receive no guessed image', () {
      final food = makeFood(
        fdcId: 999999,
        name: 'Chicken and rice casserole',
        preparation: 'Cooked',
      );

      expect(
        FoodImageService.assetForFood(food),
        isNull,
      );

      expect(
        FoodImageService.emojiForFood(food),
        '🍽️',
      );
    });

    test('legacy mock favorites retain local images', () {
      expect(
        FoodImageService.assetForLegacyFavorite(
          id: 'food_banana',
          name: 'Banana',
        ),
        '$basePath/banana.webp',
      );
    });

    test('legacy USDA favorites do not guess images', () {
      expect(
        FoodImageService.assetForLegacyFavorite(
          id: 'usda_173944',
          name: 'Banana',
        ),
        isNull,
      );
    });

    test('legacy barcode favorites use package emoji', () {
      expect(
        FoodImageService.emojiForLegacyFavorite(
          id: 'off_123456789',
          name: 'Commercial Product',
          fallback: '🍎',
        ),
        '📦',
      );
    });

    test('legacy mock favorites retain food emojis', () {
      expect(
        FoodImageService.emojiForLegacyFavorite(
          id: 'food_banana',
          name: 'Banana',
          fallback: '🍽️',
        ),
        '🍌',
      );
    });
  });
}
