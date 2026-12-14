
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:nutrivision/core/error/error_handler.dart';
import 'package:nutrivision/core/network/api_endpoints.dart';
import 'package:nutrivision/core/network/dio_client.dart';

import 'package:nutrivision/features/food_analysis/data/datasources/food_mock_datasource.dart';
import 'package:nutrivision/features/food_analysis/data/datasources/usda_remote_datasource.dart';
import 'package:nutrivision/features/food_analysis/data/repositories/food_repository_impl.dart';
import 'package:nutrivision/features/food_analysis/domain/entities/food_item_entity.dart';

Map<String, dynamic> foodJson({
  required int id,
  required String name,
  String dataType = 'SR Legacy',
  String? brandName,
  double calories = 89,
  double protein = 1.09,
  double carbs = 22.84,
  double fat = 0.33,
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

void main() {
  late Dio dio;

  late FoodRepositoryImpl repository;

  late List<RequestOptions> requests;

  final rawBanana = foodJson(
    id: 101,
    name: 'Bananas, raw',
  );

  final driedBanana = foodJson(
    id: 102,
    name: 'Bananas, dried',
    calories: 336,
  );

  final brandedBanana = foodJson(
    id: 103,
    name: 'BANANA',
    dataType: 'Branded',
    brandName: 'Example Brand',
    calories: 312,
  );

  final driedPeach = foodJson(
    id: 104,
    name: 'Peaches, dried',
    calories: 239,
  );

  final bananaChips = foodJson(
    id: 105,
    name: 'Banana chips',
    calories: 519,
  );

  final grilledChicken = foodJson(
    id: 106,
    name: 'Chicken breast, grilled',
    calories: 165,
    protein: 31,
    carbs: 0,
    fat: 3.6,
  );

  final rawChicken = foodJson(
    id: 107,
    name: 'Chicken breast, raw',
    calories: 120,
    protein: 23,
    carbs: 0,
    fat: 2.6,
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
  });

  tearDown(() {
    dio.close(force: true);
  });

  void mockSearch(
      List<Map<String, dynamic>> Function(
          String query,
          ) responseForQuery,
      ) {
    dio.interceptors.add(
      InterceptorsWrapper(
        onRequest: (options, handler) {
          requests.add(options);

          final query =
          options.queryParameters['query']
          as String;

          final foods =
          responseForQuery(query);

          handler.resolve(
            Response<dynamic>(
              requestOptions: options,
              statusCode: 200,
              data: {
                'foods': foods,
              },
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

  group(
    'Arabic Search Repository Integration',
        () {
      test(
        'translates Arabic query before HTTP request',
            () async {
          mockSearch(
                (query) => [rawBanana],
          );

          final results =
          await repository.searchFoods(
            query: 'موز',
          );

          expect(requests.length, 1);

          expect(
            requestedQueries(),
            ['banana'],
          );

          expect(
            requests.first.method,
            'GET',
          );

          expect(
            requests.first.path,
            ApiEndpoints.usdaFoodSearch,
          );

          expect(
            requests.first
                .queryParameters['pageSize'],
            50,
          );

          expect(results.length, 1);
          expect(results.first.id, 'usda_101');

          expect(
            results.first.source,
            FoodSource.usda,
          );
        },
      );

      test(
        'Arabic banana ranks fresh fruit first',
            () async {
          mockSearch(
                (query) => [
              brandedBanana,
              bananaChips,
              driedBanana,
              rawBanana,
            ],
          );

          final results =
          await repository.searchFoods(
            query: 'موز',
          );

          expect(results.length, 4);
          expect(results.first.id, 'usda_101');

          expect(
            results.first.caloriesPer100g,
            89,
          );
        },
      );

      test(
        'Arabic dried banana excludes unrelated foods',
            () async {
          mockSearch(
                (query) => [
              rawBanana,
              driedPeach,
              driedBanana,
              bananaChips,
            ],
          );

          final results =
          await repository.searchFoods(
            query: 'موز مجفف',
          );

          expect(
            requestedQueries(),
            ['banana dried'],
          );

          expect(
            results.map((food) => food.id),
            ['usda_102'],
          );
        },
      );

      test(
        'fallback preserves requested preparation',
            () async {
          mockSearch((query) {
            if (query == 'banana dried') {
              return [
                rawBanana,
                driedPeach,
              ];
            }

            if (query == 'banana') {
              return [
                rawBanana,
                driedBanana,
                driedPeach,
              ];
            }

            return [];
          });

          final results =
          await repository.searchFoods(
            query: 'موز مجفف',
          );

          expect(
            requestedQueries(),
            [
              'banana dried',
              'banana',
            ],
          );

          expect(
            results.map((food) => food.id),
            ['usda_102'],
          );
        },
      );

      test(
        'does not return raw food when fallback has no match',
            () async {
          mockSearch(
                (query) => [
              rawBanana,
              driedPeach,
            ],
          );

          final results =
          await repository.searchFoods(
            query: 'موز مجفف',
          );

          expect(results, isEmpty);

          expect(
            requestedQueries(),
            [
              'banana dried',
              'banana',
            ],
          );
        },
      );

      test(
        'translates compound Egyptian food queries',
            () async {
          mockSearch(
                (query) => [
              rawChicken,
              grilledChicken,
            ],
          );

          final results =
          await repository.searchFoods(
            query: 'صدور فراخ مشوية',
          );

          expect(
            requestedQueries(),
            ['grilled chicken breast'],
          );

          expect(
            results.map((food) => food.id),
            ['usda_106'],
          );
        },
      );

      test(
        'deduplicates Arabic search results',
            () async {
          mockSearch(
                (query) => [
              rawBanana,
              rawBanana,
              rawBanana,
            ],
          );

          final results =
          await repository.searchFoods(
            query: 'موز',
          );

          expect(results.length, 1);
          expect(results.first.id, 'usda_101');
        },
      );

      test(
        'Arabic query supports category filtering',
            () async {
          mockSearch(
                (query) => [
              rawBanana,
              grilledChicken,
            ],
          );

          final results =
          await repository.searchFoods(
            query: 'موز',
            category: 'Fruits',
          );

          expect(
            results.map((food) => food.id),
            ['usda_101'],
          );

          expect(
            results.first.category,
            'Fruits',
          );
        },
      );

      test(
        'Arabic query rejects incompatible category',
            () async {
          mockSearch(
                (query) => [
              rawBanana,
              grilledChicken,
            ],
          );

          final results =
          await repository.searchFoods(
            query: 'موز',
            category: 'Vegetables',
          );

          expect(results, isEmpty);
        },
      );

      test(
        'Arabic query supports calorie sorting',
            () async {
          mockSearch(
                (query) => [
              rawBanana,
              driedBanana,
              bananaChips,
            ],
          );

          final results =
          await repository.searchFoods(
            query: 'موز',
            sortBy: FoodSortBy.calories,
          );

          expect(
            results.map((food) => food.id),
            [
              'usda_105',
              'usda_102',
              'usda_101',
            ],
          );
        },
      );

      test(
        'Arabic query supports protein sorting',
            () async {
          final highProteinBanana =
          foodJson(
            id: 108,
            name: 'Banana protein powder',
            protein: 30,
            calories: 350,
          );

          mockSearch(
                (query) => [
              rawBanana,
              highProteinBanana,
            ],
          );

          final results =
          await repository.searchFoods(
            query: 'موز',
            sortBy: FoodSortBy.protein,
          );

          expect(
            results.first.id,
            'usda_108',
          );

          expect(
            results.first.proteinPer100g,
            30,
          );
        },
      );

      test(
        'supports Arabic and English mixed brand search',
            () async {
          mockSearch(
                (query) => [
              rawBanana,
              brandedBanana,
            ],
          );

          final results =
          await repository.searchFoods(
            query: 'موز Example Brand',
          );

          expect(
            requestedQueries(),
            ['banana example brand'],
          );

          expect(
            results.map((food) => food.id),
            ['usda_103'],
          );

          expect(
            results.first.brandName,
            'Example Brand',
          );
        },
      );

      test(
        'unknown Arabic query does not return unrelated results',
            () async {
          mockSearch(
                (query) => [
              rawBanana,
              grilledChicken,
            ],
          );

          final results =
          await repository.searchFoods(
            query: 'كلمهغيرمعروفه',
          );

          expect(results, isEmpty);
          expect(requests.length, 1);
        },
      );

      test(
        'English search retains its existing behavior',
            () async {
          mockSearch(
                (query) => [rawBanana],
          );

          final results =
          await repository.searchFoods(
            query: 'Banana',
          );

          expect(
            requestedQueries(),
            ['Banana'],
          );

          expect(
            results.first.id,
            'usda_101',
          );
        },
      );

      test(
        'Arabic and English searches return equivalent results',
            () async {
          mockSearch(
                (query) => [
              brandedBanana,
              rawBanana,
              driedBanana,
            ],
          );

          final arabicResults =
          await repository.searchFoods(
            query: 'موز',
          );

          final englishResults =
          await repository.searchFoods(
            query: 'banana',
          );

          expect(
            arabicResults.map(
                  (food) => food.id,
            ),
            orderedEquals(
              englishResults.map(
                    (food) => food.id,
              ),
            ),
          );
        },
      );

      test(
        'Arabic search preserves exact nutrition data',
            () async {
          mockSearch(
                (query) => [rawBanana],
          );

          final results =
          await repository.searchFoods(
            query: 'موز',
          );

          final food = results.single;

          expect(food.caloriesPer100g, 89);
          expect(food.proteinPer100g, 1.09);
          expect(food.carbsPer100g, 22.84);
          expect(food.fatPer100g, 0.33);

          expect(
            food.exactCaloriesForGrams(75.5),
            closeTo(67.195, 0.0001),
          );
        },
      );

      test(
        'malformed USDA response is not hidden',
            () async {
          dio.interceptors.add(
            InterceptorsWrapper(
              onRequest: (options, handler) {
                requests.add(options);

                handler.resolve(
                  Response<dynamic>(
                    requestOptions: options,
                    statusCode: 200,
                    data: {
                      'unexpected': [],
                    },
                  ),
                );
              },
            ),
          );

          await expectLater(
            repository.searchFoods(
              query: 'موز',
            ),
            throwsFormatException,
          );

          expect(requests.length, 1);
        },
      );

      test(
        'Arabic search propagates API rate limit errors',
            () async {
          dio.interceptors.add(
            InterceptorsWrapper(
              onRequest: (options, handler) {
                requests.add(options);

                handler.reject(
                  DioException(
                    requestOptions: options,
                    type:
                    DioExceptionType.badResponse,
                    response: Response<dynamic>(
                      requestOptions: options,
                      statusCode: 429,
                      data: {
                        'message':
                        'Rate limit exceeded',
                      },
                    ),
                  ),
                );
              },
            ),
          );

          await expectLater(
            repository.searchFoods(
              query: 'موز',
            ),
            throwsA(
              isA<ErrorHandler>().having(
                    (error) =>
                error.failure.code,
                'failure code',
                429,
              ),
            ),
          );

          expect(requests.length, 1);
        },
      );

      test(
        'empty search does not send USDA request',
            () async {
          mockSearch(
                (query) => [],
          );

          await repository.searchFoods(
            query: '   ',
          );

          expect(requests, isEmpty);
        },
      );

      test(
        'mock mode supports translated Arabic queries',
            () async {
          final mockRepository =
          FoodRepositoryImpl(
            mockDataSource:
            FoodMockDataSource(),
          );

          final arabicResults =
          await mockRepository.searchFoods(
            query: 'فراخ',
          );

          final englishResults =
          await mockRepository.searchFoods(
            query: 'chicken',
          );

          expect(
            arabicResults,
            isNotEmpty,
          );

          expect(
            arabicResults.map(
                  (food) => food.id,
            ),
            orderedEquals(
              englishResults.map(
                    (food) => food.id,
              ),
            ),
          );

          expect(requests, isEmpty);
        },
      );
    },
  );
}
