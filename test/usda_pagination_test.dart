
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:nutrivision/core/network/api_endpoints.dart';
import 'package:nutrivision/core/network/dio_client.dart';

import 'package:nutrivision/features/food_analysis/data/datasources/usda_remote_datasource.dart';

Map<String, dynamic> makeFoodJson(
    int id,
    String name,
    ) {
  return {
    'fdcId': id,
    'description': name,
    'dataType': 'SR Legacy',
    'foodNutrients': [
      {
        'nutrientId': 1008,
        'unitName': 'KCAL',
        'value': 89,
      },
      {
        'nutrientId': 1003,
        'unitName': 'G',
        'value': 1.09,
      },
      {
        'nutrientId': 1005,
        'unitName': 'G',
        'value': 22.84,
      },
      {
        'nutrientId': 1004,
        'unitName': 'G',
        'value': 0.33,
      },
    ],
  };
}

void main() {
  late Dio dio;

  late UsdaRemoteDataSource dataSource;

  late List<RequestOptions> requests;

  final banana = makeFoodJson(
    101,
    'Bananas, raw',
  );

  final apple = makeFoodJson(
    102,
    'Apples, raw',
  );

  final orange = makeFoodJson(
    103,
    'Oranges, raw',
  );

  setUp(() {
    requests = [];

    dio = Dio(
      BaseOptions(
        baseUrl: ApiEndpoints.usdaBaseUrl,
      ),
    );

    dataSource = UsdaRemoteDataSource(
      client: DioClient(dio),
    );
  });

  tearDown(() {
    dio.close(force: true);
  });

  void mockResponse(
      Map<String, dynamic> data,
      ) {
    dio.interceptors.add(
      InterceptorsWrapper(
        onRequest: (options, handler) {
          requests.add(options);

          handler.resolve(
            Response<dynamic>(
              requestOptions: options,
              statusCode: 200,
              data: data,
            ),
          );
        },
      ),
    );
  }

  group('USDA Pagination Metadata', () {
    test(
      'reads pagination metadata from response',
          () async {
        mockResponse({
          'foods': [banana],
          'totalHits': 150,
          'totalPages': 3,
        });

        final page =
        await dataSource.searchFoodsPage(
          query: 'banana',
          pageNumber: 1,
          pageSize: 50,
        );

        expect(page.pageNumber, 1);
        expect(page.pageSize, 50);
        expect(page.totalHits, 150);
        expect(page.totalPages, 3);
        expect(page.rawResultCount, 1);
        expect(page.foods.length, 1);
        expect(page.hasMore, isTrue);
        expect(page.nextPageNumber, 2);
      },
    );

    test(
      'sends requested page number and size',
          () async {
        mockResponse({
          'foods': [banana],
          'totalPages': 5,
        });

        final page =
        await dataSource.searchFoodsPage(
          query: 'banana',
          pageNumber: 3,
          pageSize: 30,
        );

        expect(requests.length, 1);

        expect(
          requests.single.queryParameters[
          'pageNumber'],
          3,
        );

        expect(
          requests.single.queryParameters[
          'pageSize'],
          30,
        );

        expect(
          requests.single.queryParameters[
          'query'],
          'banana',
        );

        expect(page.nextPageNumber, 4);
      },
    );

    test(
      'detects final page from totalPages',
          () async {
        mockResponse({
          'foods': [apple],
          'totalPages': 3,
          'totalHits': 101,
        });

        final page =
        await dataSource.searchFoodsPage(
          query: 'apple',
          pageNumber: 3,
          pageSize: 50,
        );

        expect(page.hasMore, isFalse);
        expect(page.nextPageNumber, isNull);
      },
    );

    test(
      'uses totalHits when totalPages is missing',
          () async {
        mockResponse({
          'foods': [banana],
          'totalHits': 101,
        });

        final page =
        await dataSource.searchFoodsPage(
          query: 'banana',
          pageNumber: 2,
          pageSize: 50,
        );

        expect(page.totalPages, isNull);
        expect(page.hasMore, isTrue);
        expect(page.nextPageNumber, 3);
      },
    );

    test(
      'detects final page using totalHits',
          () async {
        mockResponse({
          'foods': [banana],
          'totalHits': 100,
        });

        final page =
        await dataSource.searchFoodsPage(
          query: 'banana',
          pageNumber: 2,
          pageSize: 50,
        );

        expect(page.hasMore, isFalse);
        expect(page.nextPageNumber, isNull);
      },
    );

    test(
      'uses raw count when metadata is missing',
          () async {
        mockResponse({
          'foods': [
            banana,
            apple,
            orange,
          ],
        });

        final page =
        await dataSource.searchFoodsPage(
          query: 'fruit',
          pageSize: 3,
        );

        expect(page.totalHits, isNull);
        expect(page.totalPages, isNull);
        expect(page.rawResultCount, 3);
        expect(page.hasMore, isTrue);
        expect(page.nextPageNumber, 2);
      },
    );

    test(
      'short response without metadata ends pagination',
          () async {
        mockResponse({
          'foods': [banana],
        });

        final page =
        await dataSource.searchFoodsPage(
          query: 'banana',
          pageSize: 50,
        );

        expect(page.rawResultCount, 1);
        expect(page.hasMore, isFalse);
      },
    );

    test(
      'deduplication does not affect raw count',
          () async {
        mockResponse({
          'foods': [
            banana,
            banana,
            banana,
          ],
        });

        final page =
        await dataSource.searchFoodsPage(
          query: 'banana',
          pageSize: 3,
        );

        expect(page.foods.length, 1);
        expect(page.rawResultCount, 3);
        expect(page.hasMore, isTrue);
      },
    );

    test(
      'invalid records do not affect pagination count',
          () async {
        mockResponse({
          'foods': [
            banana,
            {
              'fdcId': 999,
              'description': 'Invalid food',
              'foodNutrients': [],
            },
          ],
        });

        final page =
        await dataSource.searchFoodsPage(
          query: 'banana',
          pageSize: 2,
        );

        expect(page.foods.length, 1);
        expect(page.rawResultCount, 2);
        expect(page.hasMore, isTrue);
      },
    );

    test(
      'empty valid results may still have next page',
          () async {
        mockResponse({
          'foods': [
            {
              'fdcId': 999,
              'description': 'Invalid food',
              'foodNutrients': [],
            },
          ],
          'totalPages': 4,
        });

        final page =
        await dataSource.searchFoodsPage(
          query: 'banana',
          pageNumber: 1,
          pageSize: 50,
        );

        expect(page.foods, isEmpty);
        expect(page.rawResultCount, 1);
        expect(page.hasMore, isTrue);
        expect(page.nextPageNumber, 2);
      },
    );

    test(
      'handles zero search results',
          () async {
        mockResponse({
          'foods': [],
          'totalHits': 0,
          'totalPages': 0,
        });

        final page =
        await dataSource.searchFoodsPage(
          query: 'unknown food',
        );

        expect(page.isEmpty, isTrue);
        expect(page.hasMore, isFalse);
        expect(page.nextPageNumber, isNull);
      },
    );

    test(
      'supports numeric string metadata',
          () async {
        mockResponse({
          'foods': [banana],
          'totalHits': '150',
          'totalPages': '3',
        });

        final page =
        await dataSource.searchFoodsPage(
          query: 'banana',
          pageSize: 50,
        );

        expect(page.totalHits, 150);
        expect(page.totalPages, 3);
        expect(page.hasMore, isTrue);
      },
    );

    test(
      'ignores malformed pagination metadata',
          () async {
        mockResponse({
          'foods': [banana],
          'totalHits': -10,
          'totalPages': 'invalid',
        });

        final page =
        await dataSource.searchFoodsPage(
          query: 'banana',
          pageSize: 1,
        );

        expect(page.totalHits, isNull);
        expect(page.totalPages, isNull);
        expect(page.hasMore, isTrue);
      },
    );

    test(
      'rejects fractional pagination metadata',
          () async {
        mockResponse({
          'foods': [banana],
          'totalHits': 10.5,
          'totalPages': 2.5,
        });

        final page =
        await dataSource.searchFoodsPage(
          query: 'banana',
          pageSize: 50,
        );

        expect(page.totalHits, isNull);
        expect(page.totalPages, isNull);
        expect(page.hasMore, isFalse);
      },
    );

    test(
      'empty query does not send an HTTP request',
          () async {
        mockResponse({
          'foods': [],
        });

        final page =
        await dataSource.searchFoodsPage(
          query: '   ',
        );

        expect(requests, isEmpty);
        expect(page.foods, isEmpty);
        expect(page.hasMore, isFalse);
      },
    );

    test(
      'rejects invalid page number',
          () async {
        mockResponse({
          'foods': [],
        });

        await expectLater(
          dataSource.searchFoodsPage(
            query: 'banana',
            pageNumber: 0,
          ),
          throwsArgumentError,
        );

        expect(requests, isEmpty);
      },
    );

    test(
      'rejects invalid page size',
          () async {
        mockResponse({
          'foods': [],
        });

        await expectLater(
          dataSource.searchFoodsPage(
            query: 'banana',
            pageSize: 0,
          ),
          throwsArgumentError,
        );

        expect(requests, isEmpty);
      },
    );

    test(
      'rejects malformed search responses',
          () async {
        mockResponse({
          'unexpected': [],
          'totalPages': 3,
        });

        await expectLater(
          dataSource.searchFoodsPage(
            query: 'banana',
          ),
          throwsFormatException,
        );
      },
    );

    test(
      'preserves legacy searchFoods behavior',
          () async {
        mockResponse({
          'foods': [
            banana,
            banana,
          ],
          'totalPages': 3,
        });

        final results =
        await dataSource.searchFoods(
          query: 'banana',
        );

        expect(results.length, 1);
        expect(results.first.id, 'usda_101');
      },
    );

    test(
      'pagination results are immutable',
          () async {
        mockResponse({
          'foods': [banana],
          'totalPages': 1,
        });

        final page =
        await dataSource.searchFoodsPage(
          query: 'banana',
        );

        expect(
              () => page.foods.clear(),
          throwsUnsupportedError,
        );
      },
    );
  });
}
