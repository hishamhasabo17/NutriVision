

import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:nutrivision/core/network/dio_client.dart';

import 'package:nutrivision/features/food_analysis/data/datasources/food_mock_datasource.dart';
import 'package:nutrivision/features/food_analysis/data/datasources/usda_remote_datasource.dart';
import 'package:nutrivision/features/food_analysis/data/datasources/featured_foods_local_datasource.dart';

import 'package:nutrivision/features/food_analysis/data/models/usda_food_model.dart';

import 'package:nutrivision/features/food_analysis/data/repositories/food_repository_impl.dart';

import 'package:nutrivision/features/food_analysis/data/services/featured_foods_catalog.dart';
import 'package:nutrivision/features/food_analysis/data/services/featured_foods_service.dart';

import 'package:nutrivision/features/food_analysis/domain/entities/food_item_entity.dart';
import 'package:nutrivision/features/food_analysis/domain/entities/food_search_page.dart';

class FakeDioClient extends Fake implements DioClient {}

class FakeUsdaRemoteDataSource extends UsdaRemoteDataSource {
  FakeUsdaRemoteDataSource()
      : super(client: FakeDioClient());

  final foods = <String, UsdaFoodModel>{};

  int detailsCalls = 0;
  int searchCalls = 0;

  Object? detailsError;

  Completer<void>? gate;

  @override
  Future<UsdaFoodModel?> getFoodById(
      String id, {
        CancelToken? cancelToken,
      }) async {
    detailsCalls++;

    if (gate != null) {
      await gate!.future;
    }

    if (detailsError != null) {
      throw detailsError!;
    }

    return foods[id];
  }

  @override
  Future<List<UsdaFoodModel>> searchFoods({
    required String query,
    int pageNumber = 1,
    int pageSize = 25,
    CancelToken? cancelToken,
  }) async {
    searchCalls++;

    return foods.values.toList();
  }
}

const definitions = [
  FeaturedFoodDefinition(
    fdcId: 171477,
    requiredNameParts: [
      'chicken',
      'breast',
      'roasted',
    ],
  ),
  FeaturedFoodDefinition(
    fdcId: 173424,
    requiredNameParts: [
      'egg',
      'whole',
      'hard boiled',
    ],
  ),
];

UsdaFoodModel makeFood({
  required int fdcId,
  required String name,
  required String category,
  required double calories,
  required double protein,
  required double carbs,
  required double fat,
}) {
  return UsdaFoodModel(
    id: 'usda_$fdcId',
    externalId: fdcId.toString(),
    name: name,
    preparation: 'Cooked',
    emoji: '🍽️',
    category: category,
    servingLabel: '100g serving',
    defaultServingGrams: 100,
    detailServingGrams: 100,
    caloriesPer100g: calories,
    proteinPer100g: protein,
    carbsPer100g: carbs,
    fatPer100g: fat,
    dataType: 'SR Legacy',
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late SharedPreferences preferences;

  late FeaturedFoodsLocalDataSource local;

  late FakeUsdaRemoteDataSource remote;

  late FeaturedFoodsService service;

  late FoodRepositoryImpl repository;

  late UsdaFoodModel chicken;

  late UsdaFoodModel egg;

  late DateTime now;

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
      category: 'Chicken',
      calories: 165,
      protein: 31,
      carbs: 0,
      fat: 3.6,
    );

    egg = makeFood(
      fdcId: 173424,
      name: 'Egg, whole, cooked, hard-boiled',
      category: 'Eggs',
      calories: 155,
      protein: 13,
      carbs: 1.1,
      fat: 11,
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

    repository = FoodRepositoryImpl(
      mockDataSource: FoodMockDataSource(),
      usdaRemoteDataSource: remote,
      featuredFoodsService: service,
    );
  });

  group('FoodRepository featured foods integration', () {
    test(
      'empty search returns real USDA featured foods',
          () async {
        final result = await repository.searchFoods();

        expect(result.length, 2);

        expect(
          result.every(
                (food) => food.source == FoodSource.usda,
          ),
          isTrue,
        );

        expect(remote.detailsCalls, 2);
        expect(remote.searchCalls, 0);
      },
    );

    test(
      'empty paginated search returns featured foods',
          () async {
        final page = await repository.searchFoodsPage();

        expect(page.results.length, 2);
        expect(page.hasMore, isFalse);
        expect(page.nextCursor, isNull);

        expect(
          page.results.every(
                (food) => food.source == FoodSource.usda,
          ),
          isTrue,
        );
      },
    );

    test(
      'whitespace query and category use featured foods',
          () async {
        final result = await repository.searchFoods(
          query: '   ',
          category: '   ',
        );

        expect(result.length, 2);
        expect(remote.detailsCalls, 2);
        expect(remote.searchCalls, 0);
      },
    );

    test(
      'preserves featured catalog order',
          () async {
        final result = await repository.searchFoods(
          sortBy: FoodSortBy.relevance,
        );

        expect(
          result.map((food) => food.id).toList(),
          [chicken.id, egg.id],
        );
      },
    );

    test(
      'preserves catalog order in paginated search',
          () async {
        final page = await repository.searchFoodsPage();

        expect(
          page.results.map((food) => food.id).toList(),
          [chicken.id, egg.id],
        );
      },
    );

    test(
      'sorts featured foods by calories',
          () async {
        final result = await repository.searchFoods(
          sortBy: FoodSortBy.calories,
        );

        expect(result.first.id, chicken.id);
        expect(result.last.id, egg.id);
      },
    );

    test(
      'sorts featured foods by protein',
          () async {
        final result = await repository.searchFoods(
          sortBy: FoodSortBy.protein,
        );

        expect(result.first.id, chicken.id);
        expect(result.last.id, egg.id);
      },
    );

    test(
      'sorts featured foods by carbs',
          () async {
        final result = await repository.searchFoods(
          sortBy: FoodSortBy.carbs,
        );

        expect(result.first.id, egg.id);
        expect(result.last.id, chicken.id);
      },
    );

    test(
      'sorts featured foods by fat',
          () async {
        final result = await repository.searchFoods(
          sortBy: FoodSortBy.fat,
        );

        expect(result.first.id, egg.id);
        expect(result.last.id, chicken.id);
      },
    );

    test(
      'supports nutrition sorting in paginated search',
          () async {
        final page = await repository.searchFoodsPage(
          sortBy: FoodSortBy.fat,
        );

        expect(page.results.first.id, egg.id);
        expect(page.results.last.id, chicken.id);
        expect(page.hasMore, isFalse);
      },
    );

    test(
      'reuses cache across both search methods',
          () async {
        await repository.searchFoods();

        await repository.searchFoodsPage();

        expect(remote.detailsCalls, 2);
      },
    );

    test(
      'shares concurrent featured foods requests',
          () async {
        final results = await Future.wait([
          repository.searchFoods(),
          repository.searchFoods(),
          repository.searchFoods(),
        ]);

        expect(remote.detailsCalls, 2);

        expect(
          results.every(
                (foods) => foods.length == 2,
          ),
          isTrue,
        );
      },
    );

    test(
      'does not silently fall back to mock foods',
          () async {
        remote.detailsError = StateError(
          'Network failure',
        );

        await expectLater(
          repository.searchFoods(),
          throwsA(isA<StateError>()),
        );

        expect(await local.read(), isNull);
      },
    );

    test(
      'paginated search propagates featured foods failure',
          () async {
        remote.detailsError = StateError(
          'Network failure',
        );

        await expectLater(
          repository.searchFoodsPage(),
          throwsA(isA<StateError>()),
        );
      },
    );

    test(
      'uses stale USDA cache when refresh fails',
          () async {
        await repository.searchFoods();

        now = now.add(
          const Duration(days: 2),
        );

        remote.detailsError = StateError(
          'Network failure',
        );

        final result = await repository.searchFoods();

        expect(result.length, 2);

        expect(
          result.every(
                (food) => food.source == FoodSource.usda,
          ),
          isTrue,
        );
      },
    );

    test(
      'non-empty query uses normal USDA search',
          () async {
        final result = await repository.searchFoods(
          query: 'chicken',
        );

        expect(result, isNotEmpty);
        expect(remote.searchCalls, 1);
        expect(remote.detailsCalls, 0);
      },
    );

    test(
      'category filter uses normal USDA search',
          () async {
        final result = await repository.searchFoods(
          category: 'Eggs',
        );

        expect(result.length, 1);
        expect(result.first.id, egg.id);

        expect(remote.searchCalls, 1);
        expect(remote.detailsCalls, 0);
      },
    );

    test(
      'legacy repository without service keeps mock mode',
          () async {
        final legacyRepository = FoodRepositoryImpl(
          mockDataSource: FoodMockDataSource(),
          usdaRemoteDataSource: remote,
        );

        final result =
        await legacyRepository.searchFoods();

        expect(result, isNotEmpty);

        expect(
          result.every(
                (food) => food.source == FoodSource.mock,
          ),
          isTrue,
        );

        expect(remote.detailsCalls, 0);
      },
    );

    test(
      'legacy paginated search keeps mock mode',
          () async {
        final legacyRepository = FoodRepositoryImpl(
          mockDataSource: FoodMockDataSource(),
        );

        final page =
        await legacyRepository.searchFoodsPage();

        expect(page.results, isNotEmpty);
        expect(page.hasMore, isFalse);

        expect(
          page.results.every(
                (food) => food.source == FoodSource.mock,
          ),
          isTrue,
        );
      },
    );

    test(
      'already cancelled search makes no remote requests',
          () async {
        final cancellation = FoodSearchCancellation();

        cancellation.cancel();

        await expectLater(
          repository.searchFoodsPage(
            cancellation: cancellation,
          ),
          throwsA(anything),
        );

        expect(remote.detailsCalls, 0);
      },
    );

    test(
      'cancelling one consumer does not cancel another',
          () async {
        remote.gate = Completer<void>();

        final cancellation = FoodSearchCancellation();

        final first = repository.searchFoodsPage(
          cancellation: cancellation,
        );

        final second = repository.searchFoodsPage();

        final cancelledResult = expectLater(
          first,
          throwsA(anything),
        );

        cancellation.cancel();

        try {
          await cancelledResult;
        } finally {
          remote.gate!.complete();
        }

        final page = await second;

        expect(page.results.length, 2);
        expect(remote.detailsCalls, 2);
      },
    );

    test(
      'featured relevance results are immutable',
          () async {
        final result = await repository.searchFoods();

        expect(
              () => result.clear(),
          throwsUnsupportedError,
        );
      },
    );
  });
}
