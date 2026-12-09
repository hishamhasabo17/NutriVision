
import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:nutrivision/core/network/api_endpoints.dart';
import 'package:nutrivision/core/network/dio_client.dart';

import 'package:nutrivision/features/food_analysis/data/datasources/food_mock_datasource.dart';
import 'package:nutrivision/features/food_analysis/data/datasources/usda_remote_datasource.dart';
import 'package:nutrivision/features/food_analysis/data/repositories/food_repository_impl.dart';

import 'package:nutrivision/features/food_analysis/domain/entities/food_item_entity.dart';
import 'package:nutrivision/features/food_analysis/domain/entities/food_search_page.dart';
import 'package:nutrivision/features/food_analysis/domain/repositories/food_repository.dart';
import 'package:nutrivision/features/food_analysis/domain/usecases/search_foods_usecase.dart';

Map<String, dynamic> makeFoodJson({
  required int id,
  required String name,
  double calories = 89,
  double protein = 1.09,
  double carbs = 22.84,
  double fat = 0.33,
  String dataType = 'SR Legacy',
  String? brandName,
}) {
  return {
    'fdcId': id,
    'description': name,
    'dataType': dataType,
    'brandName': ?brandName,
    'foodNutrients': [
      {
        'nutrientId': 1008,
        'unitName': 'KCAL',
        'value': calories,
      },
      {
        'nutrientId': 1003,
        'unitName': 'G',
        'value': protein,
      },
      {
        'nutrientId': 1005,
        'unitName': 'G',
        'value': carbs,
      },
      {
        'nutrientId': 1004,
        'unitName': 'G',
        'value': fat,
      },
    ],
  };
}

/// Simulates an older repository implementation
/// which does not support pagination.
class LegacyFoodRepository implements FoodRepository {
  final List<FoodItemEntity> foods;

  LegacyFoodRepository(this.foods);

  @override
  Future<List<FoodItemEntity>> searchFoods({
    String query = '',
    String? category,
    FoodSortBy sortBy = FoodSortBy.relevance,
  }) async {
    return foods;
  }

  @override
  Future<FoodItemEntity?> getFoodById(
      String id,
      ) async {
    return null;
  }

  @override
  Future<FoodItemEntity?> getFoodByBarcode(
      String barcode,
      ) async {
    return null;
  }

  @override
  List<String> getPopularCategories() {
    return [];
  }
}

class InvalidSearchCursor extends FoodSearchCursor {
  const InvalidSearchCursor();
}

void main() {
  late Dio dio;

  late FoodRepositoryImpl repository;

  late SearchFoodsUseCase useCase;

  late List<RequestOptions> requests;

  final rawBanana = makeFoodJson(
    id: 101,
    name: 'Bananas, raw',
  );

  final driedBanana = makeFoodJson(
    id: 102,
    name: 'Bananas, dried',
    calories: 336,
  );

  final bananaChips = makeFoodJson(
    id: 103,
    name: 'Banana chips',
    calories: 519,
  );

  final brandedBanana = makeFoodJson(
    id: 104,
    name: 'BANANA',
    dataType: 'Branded',
    brandName: 'Example Brand',
    calories: 312,
  );

  final driedPeach = makeFoodJson(
    id: 105,
    name: 'Peaches, dried',
    calories: 239,
  );

  final chicken = makeFoodJson(
    id: 106,
    name: 'Chicken breast, grilled',
    calories: 165,
    protein: 31,
    carbs: 0,
    fat: 3.6,
  );

  setUp(() {
    requests = [];

    dio = Dio(
      BaseOptions(
        baseUrl: ApiEndpoints.usdaBaseUrl,
      ),
    );

    repository = FoodRepositoryImpl(
      mockDataSource: FoodMockDataSource(),
      usdaRemoteDataSource:
      UsdaRemoteDataSource(
        client: DioClient(dio),
      ),
    );

    useCase = SearchFoodsUseCase(
      repository,
    );
  });

  tearDown(() {
    dio.close(force: true);
  });

  void mockPages(
      Map<String, dynamic> Function(
          String query,
          int page,
          ) responseForPage,
      ) {
    dio.interceptors.add(
      InterceptorsWrapper(
        onRequest: (options, handler) {
          requests.add(options);

          final query =
          options.queryParameters['query']
          as String;

          final page =
          options.queryParameters['pageNumber']
          as int;

          handler.resolve(
            Response<dynamic>(
              requestOptions: options,
              statusCode: 200,
              data: responseForPage(
                query,
                page,
              ),
            ),
          );
        },
      ),
    );
  }

  List<String> requestedQueries() {
    return requests.map((request) {
      return request.queryParameters['query']
      as String;
    }).toList();
  }

  List<int> requestedPages() {
    return requests.map((request) {
      return request.queryParameters['pageNumber']
      as int;
    }).toList();
  }

  group('Repository pagination', () {
    test('loads first page and returns cursor', () async {
      mockPages((query, page) {
        return {
          'foods': [rawBanana],
          'totalPages': 3,
        };
      });

      final result =
      await repository.searchFoodsPage(
        query: 'banana',
      );

      expect(result.results.length, 1);
      expect(result.hasMore, isTrue);
      expect(result.nextCursor, isNotNull);

      expect(requestedPages(), [1]);

      expect(
        requests.single.queryParameters[
        'pageSize'],
        50,
      );
    });

    test('loads second page and accumulates foods', () async {
      mockPages((query, page) {
        return {
          'foods': page == 1
              ? [rawBanana]
              : [driedBanana],
          'totalPages': 2,
        };
      });

      final first =
      await repository.searchFoodsPage(
        query: 'banana',
      );

      final second =
      await repository.searchFoodsPage(
        query: 'banana',
        cursor: first.nextCursor,
      );

      expect(requestedPages(), [1, 2]);

      expect(
        second.results.map((food) => food.id),
        ['usda_101', 'usda_102'],
      );

      expect(second.hasMore, isFalse);
    });

    test('deduplicates foods across pages', () async {
      mockPages((query, page) {
        return {
          'foods': page == 1
              ? [rawBanana]
              : [rawBanana, driedBanana],
          'totalPages': 2,
        };
      });

      final first =
      await repository.searchFoodsPage(
        query: 'banana',
      );

      final second =
      await repository.searchFoodsPage(
        query: 'banana',
        cursor: first.nextCursor,
      );

      expect(second.results.length, 2);

      expect(
        second.results.map((food) => food.id),
        ['usda_101', 'usda_102'],
      );
    });

    test('deduplicates equivalent records with different IDs', () async {
      final equivalentBanana = makeFoodJson(
        id: 201,
        name: 'Bananas, raw',
      );

      mockPages((query, page) {
        return {
          'foods': page == 1
              ? [rawBanana]
              : [equivalentBanana],
          'totalPages': 2,
        };
      });

      final first =
      await repository.searchFoodsPage(
        query: 'banana',
      );

      final second =
      await repository.searchFoodsPage(
        query: 'banana',
        cursor: first.nextCursor,
      );

      expect(second.results.length, 1);
      expect(
        second.results.first.id,
        'usda_101',
      );
    });

    test('re-ranks all accumulated results', () async {
      mockPages((query, page) {
        return {
          'foods': page == 1
              ? [brandedBanana]
              : [rawBanana],
          'totalPages': 2,
        };
      });

      final first =
      await repository.searchFoodsPage(
        query: 'banana',
      );

      expect(
        first.results.first.id,
        'usda_104',
      );

      final second =
      await repository.searchFoodsPage(
        query: 'banana',
        cursor: first.nextCursor,
      );

      expect(
        second.results.first.id,
        'usda_101',
      );

      expect(second.results.length, 2);
    });

    test('preserves calorie sorting across pages', () async {
      mockPages((query, page) {
        return {
          'foods': page == 1
              ? [rawBanana, driedBanana]
              : [bananaChips],
          'totalPages': 2,
        };
      });

      final first =
      await repository.searchFoodsPage(
        query: 'banana',
        sortBy: FoodSortBy.calories,
      );

      final second =
      await repository.searchFoodsPage(
        query: 'banana',
        sortBy: FoodSortBy.calories,
        cursor: first.nextCursor,
      );

      expect(
        second.results.map((food) => food.id),
        [
          'usda_103',
          'usda_102',
          'usda_101',
        ],
      );
    });

    test('preserves Arabic query across pages', () async {
      mockPages((query, page) {
        return {
          'foods': page == 1
              ? [rawBanana]
              : [driedBanana],
          'totalPages': 2,
        };
      });

      final first =
      await repository.searchFoodsPage(
        query: 'موز',
      );

      final second =
      await repository.searchFoodsPage(
        query: 'موز',
        cursor: first.nextCursor,
      );

      expect(
        requestedQueries(),
        ['banana', 'banana'],
      );

      expect(requestedPages(), [1, 2]);
      expect(second.results.length, 2);
    });

    test('preserves category filter across pages', () async {
      mockPages((query, page) {
        return {
          'foods': page == 1
              ? [rawBanana, chicken]
              : [driedBanana, chicken],
          'totalPages': 2,
        };
      });

      final first =
      await repository.searchFoodsPage(
        category: 'Fruits',
      );

      final second =
      await repository.searchFoodsPage(
        category: 'Fruits',
        cursor: first.nextCursor,
      );

      expect(second.results.length, 2);

      expect(
        second.results.every(
              (food) => food.category == 'Fruits',
        ),
        isTrue,
      );

      expect(
        requestedQueries(),
        ['Fruits', 'Fruits'],
      );
    });

    test('empty filtered page preserves continuation', () async {
      mockPages((query, page) {
        return {
          'foods': page == 1
              ? [driedPeach]
              : [rawBanana],
          'totalPages': 2,
        };
      });

      final first =
      await repository.searchFoodsPage(
        query: 'موز',
      );

      expect(first.results, isEmpty);
      expect(first.hasMore, isTrue);

      final second =
      await repository.searchFoodsPage(
        query: 'موز',
        cursor: first.nextCursor,
      );

      expect(second.results.length, 1);
      expect(second.hasMore, isFalse);
    });

    test('duplicate-only page does not stop pagination', () async {
      mockPages((query, page) {
        return {
          'foods': page < 3
              ? [rawBanana]
              : [driedBanana],
          'totalPages': 3,
        };
      });

      final first =
      await repository.searchFoodsPage(
        query: 'banana',
      );

      final second =
      await repository.searchFoodsPage(
        query: 'banana',
        cursor: first.nextCursor,
      );

      expect(second.results.length, 1);
      expect(second.hasMore, isTrue);

      final third =
      await repository.searchFoodsPage(
        query: 'banana',
        cursor: second.nextCursor,
      );

      expect(third.results.length, 2);
      expect(third.hasMore, isFalse);
      expect(requestedPages(), [1, 2, 3]);
    });

    test('rejects cursor from a different query', () async {
      mockPages((query, page) {
        return {
          'foods': [rawBanana],
          'totalPages': 2,
        };
      });

      final first =
      await repository.searchFoodsPage(
        query: 'banana',
      );

      await expectLater(
        repository.searchFoodsPage(
          query: 'chicken',
          cursor: first.nextCursor,
        ),
        throwsArgumentError,
      );

      expect(requests.length, 1);
    });

    test('rejects cursor after category changes', () async {
      mockPages((query, page) {
        return {
          'foods': [rawBanana],
          'totalPages': 2,
        };
      });

      final first =
      await repository.searchFoodsPage(
        query: 'banana',
        category: 'Fruits',
      );

      await expectLater(
        repository.searchFoodsPage(
          query: 'banana',
          category: 'Vegetables',
          cursor: first.nextCursor,
        ),
        throwsArgumentError,
      );

      expect(requests.length, 1);
    });

    test('rejects cursor after sort changes', () async {
      mockPages((query, page) {
        return {
          'foods': [rawBanana],
          'totalPages': 2,
        };
      });

      final first =
      await repository.searchFoodsPage(
        query: 'banana',
      );

      await expectLater(
        repository.searchFoodsPage(
          query: 'banana',
          sortBy: FoodSortBy.protein,
          cursor: first.nextCursor,
        ),
        throwsArgumentError,
      );

      expect(requests.length, 1);
    });

    test('rejects unsupported cursor implementation', () async {
      await expectLater(
        repository.searchFoodsPage(
          query: 'banana',
          cursor: const InvalidSearchCursor(),
        ),
        throwsArgumentError,
      );

      expect(requests, isEmpty);
    });

    test('returns immutable accumulated results', () async {
      mockPages((query, page) {
        return {
          'foods': [rawBanana],
          'totalPages': 1,
        };
      });

      final result =
      await repository.searchFoodsPage(
        query: 'banana',
      );

      expect(
            () => result.results.clear(),
        throwsUnsupportedError,
      );
    });

    test('failed next page can be retried with same cursor', () async {
      var pageTwoAttempts = 0;

      mockPages((query, page) {
        if (page == 2) {
          pageTwoAttempts++;

          if (pageTwoAttempts == 1) {
            return {
              'unexpected': [],
            };
          }
        }

        return {
          'foods': page == 1
              ? [rawBanana]
              : [driedBanana],
          'totalPages': 2,
        };
      });

      final first =
      await repository.searchFoodsPage(
        query: 'banana',
      );

      await expectLater(
        repository.searchFoodsPage(
          query: 'banana',
          cursor: first.nextCursor,
        ),
        throwsFormatException,
      );

      expect(first.results.length, 1);

      final retried =
      await repository.searchFoodsPage(
        query: 'banana',
        cursor: first.nextCursor,
      );

      expect(retried.results.length, 2);
      expect(retried.hasMore, isFalse);

      expect(requestedPages(), [1, 2, 2]);
    });
  });

  group('Fallback pagination', () {
    test('fallback starts at page one', () async {
      mockPages((query, page) {
        return {
          'foods': query == 'banana dried'
              ? [rawBanana, driedPeach]
              : [driedBanana],
          'totalPages': 1,
        };
      });

      final first =
      await repository.searchFoodsPage(
        query: 'موز مجفف',
      );

      expect(first.results, isEmpty);
      expect(first.hasMore, isTrue);

      final fallback =
      await repository.searchFoodsPage(
        query: 'موز مجفف',
        cursor: first.nextCursor,
      );

      expect(
        requestedQueries(),
        ['banana dried', 'banana'],
      );

      expect(requestedPages(), [1, 1]);

      expect(
        fallback.results.single.id,
        'usda_102',
      );

      expect(fallback.hasMore, isFalse);
    });

    test('exhausts original pages before using fallback', () async {
      mockPages((query, page) {
        if (query == 'banana dried') {
          return {
            'foods': [rawBanana],
            'totalPages': 2,
          };
        }

        return {
          'foods': [driedBanana],
          'totalPages': 1,
        };
      });

      final first =
      await repository.searchFoodsPage(
        query: 'موز مجفف',
      );

      final second =
      await repository.searchFoodsPage(
        query: 'موز مجفف',
        cursor: first.nextCursor,
      );

      final third =
      await repository.searchFoodsPage(
        query: 'موز مجفف',
        cursor: second.nextCursor,
      );

      expect(
        requestedQueries(),
        [
          'banana dried',
          'banana dried',
          'banana',
        ],
      );

      expect(requestedPages(), [1, 2, 1]);

      expect(third.results.length, 1);
      expect(third.hasMore, isFalse);
    });

    test('fallback never relaxes requested preparation', () async {
      mockPages((query, page) {
        return {
          'foods': [
            rawBanana,
            driedPeach,
            bananaChips,
          ],
          'totalPages': 1,
        };
      });

      final first =
      await repository.searchFoodsPage(
        query: 'موز مجفف',
      );

      final fallback =
      await repository.searchFoodsPage(
        query: 'موز مجفف',
        cursor: first.nextCursor,
      );

      expect(fallback.results, isEmpty);
      expect(fallback.hasMore, isFalse);

      expect(
        requestedQueries(),
        ['banana dried', 'banana'],
      );
    });

    test('does not use fallback when original search matches', () async {
      mockPages((query, page) {
        return {
          'foods': [driedBanana],
          'totalPages': 1,
        };
      });

      final result =
      await repository.searchFoodsPage(
        query: 'موز مجفف',
      );

      expect(result.results.length, 1);
      expect(result.hasMore, isFalse);

      expect(
        requestedQueries(),
        ['banana dried'],
      );
    });
  });

  group('Compatibility and cancellation', () {
    test('empty featured search is single-page', () async {
      final result =
      await repository.searchFoodsPage();

      expect(result.results, isNotEmpty);
      expect(result.hasMore, isFalse);
      expect(requests, isEmpty);
    });

    test('legacy repositories return single-page results', () async {
      final food = FoodItemEntity(
        id: 'legacy_food',
        name: 'Banana',
        preparation: 'Raw',
        emoji: '🍌',
        category: 'Fruits',
        servingLabel: '100 g',
        defaultServingGrams: 100,
        caloriesPer100g: 89,
        proteinPer100g: 1.09,
        carbsPer100g: 22.84,
        fatPer100g: 0.33,
      );

      final legacyUseCase =
      SearchFoodsUseCase(
        LegacyFoodRepository([food]),
      );

      final result =
      await legacyUseCase.searchPage(
        query: 'banana',
      );

      expect(result.results, [food]);
      expect(result.hasMore, isFalse);
    });

    test('use case forwards pagination cursor', () async {
      mockPages((query, page) {
        return {
          'foods': page == 1
              ? [rawBanana]
              : [driedBanana],
          'totalPages': 2,
        };
      });

      final first = await useCase.searchPage(
        query: 'موز',
      );

      final second = await useCase.searchPage(
        query: 'موز',
        cursor: first.nextCursor,
      );

      expect(second.results.length, 2);
      expect(requestedPages(), [1, 2]);
    });

    test('pre-cancelled search sends no request', () async {
      final cancellation =
      FoodSearchCancellation();

      cancellation.cancel();

      await expectLater(
        useCase.searchPage(
          query: 'banana',
          cancellation: cancellation,
        ),
        throwsA(
          isA<FoodSearchCancelledException>(),
        ),
      );

      expect(requests, isEmpty);
    });

    test('cancellation reaches the Dio request', () async {
      final cancellation =
      FoodSearchCancellation();

      final requestStarted = Completer<void>();

      CancelToken? capturedToken;

      dio.interceptors.add(
        InterceptorsWrapper(
          onRequest: (options, handler) async {
            requests.add(options);

            capturedToken = options.cancelToken;

            requestStarted.complete();

            await capturedToken!.whenCancel;

            handler.reject(
              DioException(
                requestOptions: options,
                type: DioExceptionType.cancel,
              ),
            );
          },
        ),
      );

      final pending = useCase.searchPage(
        query: 'banana',
        cancellation: cancellation,
      );

      final expectation = expectLater(
        pending,
        throwsA(
          isA<FoodSearchCancelledException>(),
        ),
      );

      await requestStarted.future;

      cancellation.cancel();

      await expectation;

      expect(capturedToken, isNotNull);
      expect(capturedToken!.isCancelled, isTrue);
      expect(requests.length, 1);
    });
  });
}
