
import 'package:flutter_test/flutter_test.dart';
import 'package:nutrivision/core/services/food_image_service.dart';
import 'package:nutrivision/features/food_analysis/domain/entities/food_item_entity.dart';

FoodItemEntity makeFood({
  required String name,
  String id = 'usda_123',
  String preparation = '',
  FoodSource source = FoodSource.usda,
  String? dataType = 'SR Legacy',
  String? brandName,
  String? barcode,
  String? imageUrl,
}) {
  return FoodItemEntity(
    id: id,
    name: name,
    preparation: preparation,
    emoji: '🍌',
    category: 'Fruits',
    servingLabel: '100g',
    defaultServingGrams: 100,
    caloriesPer100g: 89,
    proteinPer100g: 1,
    carbsPer100g: 23,
    fatPer100g: 0.3,
    source: source,
    dataType: dataType,
    brandName: brandName,
    barcode: barcode,
    imageUrl: imageUrl,
  );
}

void main() {
  const bananaAsset =
      'assets/images/foods/banana.webp';

  group('Food image accuracy', () {
    test('uses local image for explicitly raw banana', () {
      final food = makeFood(
        name: 'Bananas, raw',
        preparation: 'Raw',
      );

      expect(
        FoodImageService.assetForFood(food),
        bananaAsset,
      );

      expect(
        FoodImageService.emojiForFood(food),
        '🍌',
      );
    });

    test('supports fresh preparation metadata', () {
      final food = makeFood(
        name: 'Banana',
        preparation: 'Fresh',
      );

      expect(
        FoodImageService.assetForFood(food),
        bananaAsset,
      );
    });

    test('rejects ambiguous generic banana', () {
      final food = makeFood(
        name: 'Banana',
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

    test('rejects fresh fruit image for dried banana', () {
      final food = makeFood(
        name: 'Banana, dried',
        preparation: 'Dried',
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

    test('rejects conflicting preparation metadata', () {
      final food = makeFood(
        name: 'Bananas, raw',
        preparation: 'Dehydrated',
      );

      expect(
        FoodImageService.assetForFood(food),
        isNull,
      );
    });

    test('rejects fresh fruit image for banana chips', () {
      final food = makeFood(
        name: 'Banana chips',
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

    test('rejects ingredient image for composite food', () {
      final food = makeFood(
        name: 'Babyfood with banana',
      );

      expect(
        FoodImageService.assetForFood(food),
        isNull,
      );
    });

    test('branded food uses neutral package fallback', () {
      final food = makeFood(
        name: 'BANANA',
        dataType: 'Branded',
        brandName: 'Example Brand',
      );

      expect(
        FoodImageService.isCommercialFood(food),
        isTrue,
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

    test('brand metadata prevents generic photographs', () {
      final food = makeFood(
        name: 'Bananas, raw',
        brandName: 'Example Brand',
      );

      expect(
        FoodImageService.assetForFood(food),
        isNull,
      );
    });

    test('unknown USDA record type avoids guessed image', () {
      final food = makeFood(
        name: 'Bananas, raw',
        dataType: null,
      );

      expect(
        FoodImageService.assetForFood(food),
        isNull,
      );
    });

    test('OFF products use neutral fallback', () {
      final food = makeFood(
        id: 'off_12345678',
        name: 'Banana',
        source: FoodSource.openFoodFacts,
        dataType: null,
      );

      expect(
        FoodImageService.isCommercialFood(food),
        isTrue,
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

    test('preserves existing mock food assets', () {
      final food = makeFood(
        id: 'food_banana',
        name: 'Banana',
        source: FoodSource.mock,
        dataType: null,
      );

      expect(
        FoodImageService.assetForFood(food),
        bananaAsset,
      );
    });

    test('legacy USDA favorites avoid guessed images', () {
      expect(
        FoodImageService.assetForLegacyFavorite(
          id: 'usda_123',
          name: 'BANANA',
        ),
        isNull,
      );

      expect(
        FoodImageService.emojiForLegacyFavorite(
          id: 'usda_123',
          name: 'BANANA',
          fallback: '🍌',
        ),
        '🍽️',
      );
    });

    test('legacy OFF favorites use package fallback', () {
      expect(
        FoodImageService.assetForLegacyFavorite(
          id: 'off_12345678',
          name: 'Banana',
        ),
        isNull,
      );

      expect(
        FoodImageService.emojiForLegacyFavorite(
          id: 'off_12345678',
          name: 'Banana',
          fallback: '🍌',
        ),
        '📦',
      );
    });

    test('legacy mock favorite preserves local image', () {
      expect(
        FoodImageService.assetForLegacyFavorite(
          id: 'food_banana',
          name: 'Banana',
        ),
        bananaAsset,
      );
    });
  });
}
