

import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:nutrivision/features/food_analysis/data/datasources/featured_foods_local_datasource.dart';
import 'package:nutrivision/features/food_analysis/data/models/food_item_model.dart';
import 'package:nutrivision/features/food_analysis/domain/entities/food_item_entity.dart';

FoodItemModel makeFeaturedFood({
  String id = 'usda_1001',
  String? externalId = '1001',
  String name = 'Bananas, raw',
  String category = 'Fruits',
  String? brandName,
  FoodSource source = FoodSource.usda,
  ServingUnit servingUnit =
      ServingUnit.grams,
  double calories = 89,
  double protein = 1.09,
  double serving = 100,
}) {
  return FoodItemModel(
    id: id,
    externalId: externalId,
    name: name,
    preparation: 'Raw',
    emoji: '🍌',
    category: category,
    servingLabel: '100 g',
    servingUnit: servingUnit,
    defaultServingGrams: serving,
    detailServingGrams: serving,
    caloriesPer100g: calories,
    proteinPer100g: protein,
    carbsPer100g: 22.84,
    fatPer100g: 0.33,
    fiberPer100g: 2.6,
    sugarPer100g: 12.23,
    hasFiberData: true,
    hasSugarData: true,
    source: source,
    dataType: 'SR Legacy',
    brandName: brandName,
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late SharedPreferences preferences;

  late FeaturedFoodsLocalDataSource dataSource;

  final fetchedAt = DateTime.utc(
    2026,
    12,
    9,
    8,
  );

  final banana = makeFeaturedFood();

  final apple = makeFeaturedFood(
    id: 'usda_1002',
    externalId: '1002',
    name: 'Apples, raw',
    calories: 52,
    protein: 0.26,
  );

  setUp(() async {
    SharedPreferences.setMockInitialValues(
      {},
    );

    preferences =
    await SharedPreferences.getInstance();

    dataSource = FeaturedFoodsLocalDataSource(
      preferences: preferences,
    );
  });

  Future<void> saveValidCache() async {
    await dataSource.write(
      foods: [
        banana,
        apple,
      ],
      fetchedAt: fetchedAt,
    );
  }

  Future<void> saveRawPayload(
      Map<String, dynamic> payload,
      ) async {
    await preferences.setString(
      FeaturedFoodsLocalDataSource.cacheKey,
      jsonEncode(payload),
    );
  }

  Map<String, dynamic> validPayload() {
    return {
      'schemaVersion': 1,
      'fetchedAt':
      fetchedAt.toIso8601String(),
      'foods': [
        banana.toJson(),
        apple.toJson(),
      ],
    };
  }

  group('Featured foods cache persistence', () {
    // TEST 1
    test('returns null when cache is missing', () async {
      final cache = await dataSource.read();

      expect(cache, isNull);
    });

    // TEST 2
    test('saves and restores featured foods', () async {
      await saveValidCache();

      final cache = await dataSource.read();

      expect(cache, isNotNull);
      expect(cache!.foods.length, 2);

      expect(
        cache.foods.map((food) => food.id),
        [
          'usda_1001',
          'usda_1002',
        ],
      );

      expect(cache.fetchedAt, fetchedAt);
    });

    // TEST 3
    test('preserves complete nutritional data', () async {
      await saveValidCache();

      final cache = await dataSource.read();

      final restored = cache!.foods.first;

      expect(
        restored.toJson(),
        banana.toJson(),
      );

      expect(
        restored.proteinPer100g,
        1.09,
      );

      expect(
        restored.carbsPer100g,
        22.84,
      );

      expect(
        restored.hasFiberData,
        isTrue,
      );

      expect(
        restored.hasSugarData,
        isTrue,
      );

      expect(
        restored.source,
        FoodSource.usda,
      );

      expect(
        restored.dataType,
        'SR Legacy',
      );
    });

    // TEST 4
    test('cache is available to a new data source', () async {
      await saveValidCache();

      final anotherDataSource =
      FeaturedFoodsLocalDataSource(
        preferences: preferences,
      );

      final cache =
      await anotherDataSource.read();

      expect(cache, isNotNull);

      expect(
        cache!.foods.length,
        2,
      );
    });

    // TEST 5
    test('cached food list is immutable', () async {
      await saveValidCache();

      final cache = await dataSource.read();

      expect(
            () => cache!.foods.add(banana),
        throwsUnsupportedError,
      );
    });

    // TEST 6
    test('clear removes only featured foods', () async {
      await saveValidCache();

      await preferences.setString(
        'nutrivision_language',
        'ar',
      );

      await dataSource.clear();

      expect(
        await dataSource.read(),
        isNull,
      );

      expect(
        preferences.getString(
          'nutrivision_language',
        ),
        'ar',
      );
    });
  });

  group('Featured foods cache freshness', () {
    // TEST 7
    test('cache younger than 24 hours is fresh', () async {
      await saveValidCache();

      final cache = await dataSource.read();

      expect(
        cache!.isFresh(
          now: fetchedAt.add(
            const Duration(hours: 23),
          ),
          maxAge:
          const Duration(hours: 24),
        ),
        isTrue,
      );
    });

    // TEST 8
    test('cache expires exactly at 24 hours', () async {
      await saveValidCache();

      final cache = await dataSource.read();

      expect(
        cache!.isFresh(
          now: fetchedAt.add(
            const Duration(hours: 24),
          ),
          maxAge:
          const Duration(hours: 24),
        ),
        isFalse,
      );
    });

    // TEST 9
    test('expired cache remains available', () async {
      await saveValidCache();

      final cache = await dataSource.read();

      expect(
        cache!.isFresh(
          now: fetchedAt.add(
            const Duration(days: 7),
          ),
          maxAge:
          const Duration(hours: 24),
        ),
        isFalse,
      );

      expect(cache.foods.length, 2);
    });

    // TEST 10
    test('future timestamp is not considered fresh', () async {
      await saveValidCache();

      final cache = await dataSource.read();

      expect(
        cache!.isFresh(
          now: fetchedAt.subtract(
            const Duration(hours: 1),
          ),
          maxAge:
          const Duration(hours: 24),
        ),
        isFalse,
      );
    });
  });

  group('Corrupted cache handling', () {
    // TEST 11
    test('malformed JSON returns null', () async {
      await preferences.setString(
        FeaturedFoodsLocalDataSource.cacheKey,
        '{invalid-json',
      );

      expect(
        await dataSource.read(),
        isNull,
      );
    });

    // TEST 12
    test('unsupported schema returns null', () async {
      final payload = validPayload();

      payload['schemaVersion'] = 999;

      await saveRawPayload(payload);

      expect(
        await dataSource.read(),
        isNull,
      );
    });

    // TEST 13
    test('invalid timestamp returns null', () async {
      final payload = validPayload();

      payload['fetchedAt'] =
      'invalid-date';

      await saveRawPayload(payload);

      expect(
        await dataSource.read(),
        isNull,
      );
    });

    // TEST 14
    test('empty cached food list returns null', () async {
      final payload = validPayload();

      payload['foods'] = [];

      await saveRawPayload(payload);

      expect(
        await dataSource.read(),
        isNull,
      );
    });

    // TEST 15
    test('cached mock food is rejected', () async {
      final mockFood = makeFeaturedFood(
        source: FoodSource.mock,
      );

      final payload = validPayload();

      payload['foods'] = [
        mockFood.toJson(),
      ];

      await saveRawPayload(payload);

      expect(
        await dataSource.read(),
        isNull,
      );
    });
  });

  group('Cache write validation', () {
    // TEST 16
    test('empty write cannot overwrite valid cache', () async {
      await saveValidCache();

      await expectLater(
        dataSource.write(
          foods: const [],
          fetchedAt: fetchedAt,
        ),
        throwsArgumentError,
      );

      final cache = await dataSource.read();

      expect(cache!.foods.length, 2);
    });

    // TEST 17
    test('rejects duplicate food identities', () async {
      await expectLater(
        dataSource.write(
          foods: [
            banana,
            banana,
          ],
          fetchedAt: fetchedAt,
        ),
        throwsArgumentError,
      );

      expect(
        await dataSource.read(),
        isNull,
      );
    });

    // TEST 18
    test('rejects branded USDA foods', () async {
      final brandedFood =
      makeFeaturedFood(
        brandName: 'Example Brand',
      );

      await expectLater(
        dataSource.write(
          foods: [brandedFood],
          fetchedAt: fetchedAt,
        ),
        throwsArgumentError,
      );
    });

    // TEST 19
    test('rejects invalid USDA identity', () async {
      final wrongIdentity =
      makeFeaturedFood(
        id: 'usda_9999',
        externalId: '1001',
      );

      await expectLater(
        dataSource.write(
          foods: [wrongIdentity],
          fetchedAt: fetchedAt,
        ),
        throwsArgumentError,
      );
    });

    // TEST 20
    test('rejects invalid nutritional values', () async {
      final invalidFoods = [
        makeFeaturedFood(
          calories: -1,
        ),
        makeFeaturedFood(
          protein: double.nan,
        ),
        makeFeaturedFood(
          calories: double.infinity,
        ),
        makeFeaturedFood(
          serving: 0,
        ),
      ];

      for (final food in invalidFoods) {
        await expectLater(
          dataSource.write(
            foods: [food],
            fetchedAt: fetchedAt,
          ),
          throwsArgumentError,
        );
      }

      expect(
        await dataSource.read(),
        isNull,
      );
    });
  });
}
