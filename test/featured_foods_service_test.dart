
import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nutrivision/features/food_analysis/domain/entities/food_item_entity.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:nutrivision/core/network/dio_client.dart';
import 'package:nutrivision/features/food_analysis/data/datasources/featured_foods_local_datasource.dart';
import 'package:nutrivision/features/food_analysis/data/datasources/usda_remote_datasource.dart';
import 'package:nutrivision/features/food_analysis/data/models/usda_food_model.dart';
import 'package:nutrivision/features/food_analysis/data/services/featured_foods_catalog.dart';
import 'package:nutrivision/features/food_analysis/data/services/featured_foods_service.dart';

class FakeDioClient extends Fake implements DioClient {}

class FakeUsdaRemoteDataSource extends UsdaRemoteDataSource {
  FakeUsdaRemoteDataSource()
      : super(client: FakeDioClient());

  int requestCount = 0;

  final requestedIds = <String>[];

  final foods = <String, UsdaFoodModel>{};

  Object? error;

  Completer<void>? gate;

  @override
  Future<UsdaFoodModel?> getFoodById(
      String id, {
        CancelToken? cancelToken,
      }) async {
    requestCount++;
    requestedIds.add(id);

    if (gate != null) {
      await gate!.future;
    }

    if (error != null) {
      throw error!;
    }

    return foods[id];
  }
}

class FailingCacheDataSource
    extends FeaturedFoodsLocalDataSource {
  FailingCacheDataSource({
    required super.preferences,
  });

  @override
  Future<void> write({
    required List<FoodItemEntity> foods,
    required DateTime fetchedAt,
  }) async {
    throw StateError('Cache write failed.');
  }
}

const chickenDefinition = FeaturedFoodDefinition(
  fdcId: 171477,
  requiredNameParts: [
    'chicken',
    'breast',
    'roasted',
  ],
);

const eggDefinition = FeaturedFoodDefinition(
  fdcId: 173424,
  requiredNameParts: [
    'egg',
    'whole',
    'hard boiled',
  ],
);

const definitions = [
  chickenDefinition,
  eggDefinition,
];

UsdaFoodModel makeFood({
  required int fdcId,
  required String name,
  String? brandName,
  double calories = 165,
}) {
  return UsdaFoodModel(
    id: 'usda_$fdcId',
    externalId: fdcId.toString(),
    name: name,
    preparation: 'Cooked',
    emoji: '🍗',
    category: 'Protein',
    servingLabel: '100g serving',
    defaultServingGrams: 100,
    detailServingGrams: 100,
    caloriesPer100g: calories,
    proteinPer100g: 25,
    carbsPer100g: 0,
    fatPer100g: 5,
    fiberPer100g: 0,
    sugarPer100g: 0,
    dataType: 'SR Legacy',
    brandName: brandName,
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late SharedPreferences preferences;

  late FeaturedFoodsLocalDataSource local;

  late FakeUsdaRemoteDataSource remote;

  late FeaturedFoodsService service;

  late DateTime now;

  late UsdaFoodModel chicken;

  late UsdaFoodModel egg;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});

    preferences = await SharedPreferences.getInstance();

    local = FeaturedFoodsLocalDataSource(
      preferences: preferences,
    );

    remote = FakeUsdaRemoteDataSource();

    now = DateTime.utc(2026, 1, 1, 12);

    chicken = makeFood(
      fdcId: 171477,
      name: 'Chicken, breast, cooked, roasted',
    );

    egg = makeFood(
      fdcId: 173424,
      name: 'Egg, whole, cooked, hard-boiled',
    );

    remote.foods.addAll({
      chicken.id: chicken,
      egg.id: egg,
    });

    service = FeaturedFoodsService(
      remoteDataSource: remote,
      localDataSource: local,
      definitions: definitions,
      now: () => now,
    );
  });

  group('FeaturedFoodsService', () {
    test('fetches USDA foods when cache is missing', () async {
      final result = await service.getFeaturedFoods();

      expect(result.length, 2);
      expect(remote.requestCount, 2);

      expect(
        result.map((food) => food.id).toList(),
        [chicken.id, egg.id],
      );

      final cache = await local.read();

      expect(cache, isNotNull);
      expect(cache!.foods.length, 2);
      expect(cache.fetchedAt, now);
    });

    test('uses fresh cache without remote requests', () async {
      await local.write(
        foods: [chicken, egg],
        fetchedAt: now.subtract(
          const Duration(hours: 23),
        ),
      );

      final result = await service.getFeaturedFoods();

      expect(result.length, 2);
      expect(remote.requestCount, 0);
    });

    test('refreshes cache at exactly 24 hours', () async {
      await local.write(
        foods: [chicken, egg],
        fetchedAt: now.subtract(
          const Duration(hours: 24),
        ),
      );

      await service.getFeaturedFoods();

      expect(remote.requestCount, 2);

      final cache = await local.read();

      expect(cache!.fetchedAt, now);
    });

    test('returns stale cache when remote fails', () async {
      final oldTime = now.subtract(
        const Duration(days: 2),
      );

      await local.write(
        foods: [chicken, egg],
        fetchedAt: oldTime,
      );

      remote.error = StateError('Network failed');

      final result = await service.getFeaturedFoods();

      expect(result.length, 2);
      expect(remote.requestCount, 1);

      final cache = await local.read();

      expect(cache!.fetchedAt, oldTime);
    });

    test('propagates error when no cache exists', () async {
      remote.error = StateError('Network failed');

      await expectLater(
        service.getFeaturedFoods(),
        throwsA(isA<StateError>()),
      );

      expect(await local.read(), isNull);
    });

    test('preserves catalog order', () async {
      await service.getFeaturedFoods();

      expect(
        remote.requestedIds,
        [chicken.id, egg.id],
      );
    });

    test('deduplicates simultaneous requests', () async {
      final results = await Future.wait([
        service.getFeaturedFoods(),
        service.getFeaturedFoods(),
        service.getFeaturedFoods(),
      ]);

      expect(remote.requestCount, 2);

      expect(
        results.every((foods) => foods.length == 2),
        isTrue,
      );
    });

    test('rejects missing USDA food', () async {
      remote.foods.remove(egg.id);

      await expectLater(
        service.getFeaturedFoods(),
        throwsA(isA<StateError>()),
      );

      expect(await local.read(), isNull);
    });

    test('rejects incorrect food description', () async {
      remote.foods[chicken.id] = makeFood(
        fdcId: 171477,
        name: 'Raw beef',
      );

      await expectLater(
        service.getFeaturedFoods(),
        throwsA(isA<FormatException>()),
      );

      expect(await local.read(), isNull);
    });

    test('rejects mismatched food identity', () async {
      remote.foods[chicken.id] = makeFood(
        fdcId: 999999,
        name: chicken.name,
      );

      await expectLater(
        service.getFeaturedFoods(),
        throwsA(isA<FormatException>()),
      );
    });

    test('rejects branded foods', () async {
      remote.foods[chicken.id] = makeFood(
        fdcId: 171477,
        name: chicken.name,
        brandName: 'Commercial Brand',
      );

      await expectLater(
        service.getFeaturedFoods(),
        throwsA(isA<FormatException>()),
      );
    });

    test('rejects invalid nutrition values', () async {
      remote.foods[chicken.id] = makeFood(
        fdcId: 171477,
        name: chicken.name,
        calories: -100,
      );

      await expectLater(
        service.getFeaturedFoods(),
        throwsA(isA<FormatException>()),
      );
    });

    test('refreshes incomplete cached catalog', () async {
      await local.write(
        foods: [chicken],
        fetchedAt: now,
      );

      final result = await service.getFeaturedFoods();

      expect(result.length, 2);
      expect(remote.requestCount, 2);
    });

    test('refreshes cache with incorrect food order', () async {
      await local.write(
        foods: [egg, chicken],
        fetchedAt: now,
      );

      final result = await service.getFeaturedFoods();

      expect(result.first.id, chicken.id);
      expect(remote.requestCount, 2);
    });

    test('rejects cache timestamps in the future', () async {
      await local.write(
        foods: [chicken, egg],
        fetchedAt: now.add(
          const Duration(hours: 1),
        ),
      );

      await service.getFeaturedFoods();

      expect(remote.requestCount, 2);
    });

    test('allows retry after a failed request', () async {
      remote.error = StateError('Temporary failure');

      await expectLater(
        service.getFeaturedFoods(),
        throwsA(isA<StateError>()),
      );

      remote.error = null;

      final result = await service.getFeaturedFoods();

      expect(result.length, 2);
      expect(remote.requestCount, 3);
    });

    test('returns an immutable food list', () async {
      final result = await service.getFeaturedFoods();

      expect(
            () => result.clear(),
        throwsUnsupportedError,
      );
    });

    test('rejects an already cancelled request', () async {
      final token = CancelToken();

      token.cancel('Cancelled before request');

      await expectLater(
        service.getFeaturedFoods(
          cancelToken: token,
        ),
        throwsA(
          isA<DioException>().having(
                (error) => error.type,
            'type',
            DioExceptionType.cancel,
          ),
        ),
      );

      expect(remote.requestCount, 0);
    });

    test('cancelling one caller does not cancel others', () async {
      remote.gate = Completer<void>();

      final token = CancelToken();

      final first = service.getFeaturedFoods(
        cancelToken: token,
      );

      final second = service.getFeaturedFoods();

      final cancellation = expectLater(
        first,
        throwsA(
          isA<DioException>().having(
                (error) => error.type,
            'type',
            DioExceptionType.cancel,
          ),
        ),
      );

      token.cancel('First caller cancelled');

      await cancellation;

      remote.gate!.complete();

      final result = await second;

      expect(result.length, 2);
      expect(remote.requestCount, 2);
    });

    test('returns remote foods when cache write fails', () async {
      final failingService = FeaturedFoodsService(
        remoteDataSource: remote,
        localDataSource: FailingCacheDataSource(
          preferences: preferences,
        ),
        definitions: definitions,
        now: () => now,
      );

      final result = await failingService.getFeaturedFoods();

      expect(result.length, 2);
      expect(remote.requestCount, 2);
      expect(await local.read(), isNull);
    });

    test('rejects an empty catalog', () {
      expect(
            () => FeaturedFoodsService(
          remoteDataSource: remote,
          localDataSource: local,
          definitions: [],
        ),
        throwsArgumentError,
      );
    });

    test('rejects duplicate catalog IDs', () {
      expect(
            () => FeaturedFoodsService(
          remoteDataSource: remote,
          localDataSource: local,
          definitions: [
            chickenDefinition,
            chickenDefinition,
          ],
        ),
        throwsArgumentError,
      );
    });
  });
}
