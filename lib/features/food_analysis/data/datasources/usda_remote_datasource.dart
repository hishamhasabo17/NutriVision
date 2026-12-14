
import 'package:dio/dio.dart';

import 'package:nutrivision/core/config/api_config.dart';
import 'package:nutrivision/core/error/error_handler.dart';
import 'package:nutrivision/core/network/api_endpoints.dart';
import 'package:nutrivision/core/network/dio_client.dart';

import 'package:nutrivision/features/food_analysis/data/models/usda_food_model.dart';
import 'package:nutrivision/features/food_analysis/data/models/usda_food_search_page.dart';
import 'package:nutrivision/features/food_analysis/data/services/food_deduplication_service.dart';

class UsdaRemoteDataSource {
  final DioClient client;

  const UsdaRemoteDataSource({
    required this.client,
  });

  // Existing search method.
  // Preserves compatibility with the repository
  // and existing tests.
  Future<List<UsdaFoodModel>> searchFoods({
    required String query,
    int pageNumber = 1,
    int pageSize = 25,
    CancelToken? cancelToken,
  }) async {
    final page = await searchFoodsPage(
      query: query,
      pageNumber: pageNumber,
      pageSize: pageSize,
      cancelToken: cancelToken,
    );

    return page.foods.toList();
  }

  // New paginated search method.
  Future<UsdaFoodSearchPage> searchFoodsPage({
    required String query,
    int pageNumber = 1,
    int pageSize = 25,
    CancelToken? cancelToken,
  }) async {
    if (pageNumber < 1) {
      throw ArgumentError.value(
        pageNumber,
        'pageNumber',
        'Page number must be greater than zero.',
      );
    }

    if (pageSize < 1) {
      throw ArgumentError.value(
        pageSize,
        'pageSize',
        'Page size must be greater than zero.',
      );
    }

    final trimmedQuery = query.trim();

    if (trimmedQuery.isEmpty) {
      return UsdaFoodSearchPage(
        foods: const [],
        pageNumber: pageNumber,
        pageSize: pageSize,
        rawResultCount: 0,
        totalHits: 0,
        totalPages: 0,
      );
    }

    final response =
    await client.get<Map<String, dynamic>>(
      ApiEndpoints.usdaFoodSearch,
      queryParameters: {
        'api_key': ApiConfig.usdaApiKey,
        'query': trimmedQuery,
        'pageNumber': pageNumber,
        'pageSize': pageSize,
      },
      cancelToken: cancelToken,
    );

    final data = response.data;

    if (data == null || data['foods'] is! List) {
      throw const FormatException(
        'Invalid USDA search response.',
      );
    }

    final foods = data['foods'] as List;

    // Record the original result count before
    // skipping invalid records or removing duplicates.
    final rawResultCount = foods.length;

    final results = <UsdaFoodModel>[];

    for (final food in foods) {
      if (food is! Map<String, dynamic>) {
        continue;
      }

      try {
        final model = UsdaFoodModel.fromJson(
          food,
        );

        results.add(model);
      } on FormatException {
        // Skip invalid individual records.
        // A malformed response itself still throws.
        continue;
      }
    }

    final uniqueFoods =
    FoodDeduplicationService.deduplicate(
      results,
    );

    final totalHits = _readNonNegativeInt(
      data['totalHits'],
    );

    final totalPages = _readNonNegativeInt(
      data['totalPages'],
    );

    return UsdaFoodSearchPage(
      foods: uniqueFoods,
      pageNumber: pageNumber,
      pageSize: pageSize,
      rawResultCount: rawResultCount,
      totalHits: totalHits,
      totalPages: totalPages,
    );
  }

  // Safely parse pagination metadata.
  // Invalid metadata is treated as unavailable.
  static int? _readNonNegativeInt(
      Object? value,
      ) {
    if (value is int) {
      return value >= 0 ? value : null;
    }

    if (value is num) {
      if (!value.isFinite ||
          value < 0 ||
          value != value.truncateToDouble()) {
        return null;
      }

      return value.toInt();
    }

    if (value is String) {
      final parsed = int.tryParse(
        value.trim(),
      );

      if (parsed != null && parsed >= 0) {
        return parsed;
      }
    }

    return null;
  }

  Future<UsdaFoodModel?> getFoodById(
      String id, {
        CancelToken? cancelToken,
      }) async {
    final externalId = id.startsWith('usda_')
        ? id.substring(5)
        : id;

    final fdcId = int.tryParse(externalId);

    if (fdcId == null || fdcId <= 0) {
      return null;
    }

    try {
      final response =
      await client.get<Map<String, dynamic>>(
        '${ApiEndpoints.usdaFoodDetails}/$fdcId',
        queryParameters: {
          'api_key': ApiConfig.usdaApiKey,
          'format': 'full',
        },
        cancelToken: cancelToken,
      );

      final data = response.data;

      if (data == null) {
        throw const FormatException(
          'Invalid USDA food details response.',
        );
      }

      return UsdaFoodModel.fromJson(data);
    } on ErrorHandler catch (error) {
      if (error.failure.code == 404) {
        return null;
      }

      rethrow;
    }
  }
}
