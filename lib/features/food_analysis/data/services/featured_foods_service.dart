import 'package:dio/dio.dart';

import 'package:nutrivision/features/food_analysis/data/datasources/featured_foods_local_datasource.dart';
import 'package:nutrivision/features/food_analysis/data/datasources/usda_remote_datasource.dart';
import 'package:nutrivision/features/food_analysis/data/models/food_item_model.dart';
import 'package:nutrivision/features/food_analysis/data/services/featured_foods_catalog.dart';
import 'package:nutrivision/features/food_analysis/domain/entities/food_item_entity.dart';

class FeaturedFoodsService {
  static const Duration cacheMaxAge = Duration(hours: 24);

  final UsdaRemoteDataSource remoteDataSource;
  final FeaturedFoodsLocalDataSource localDataSource;

  final List<FeaturedFoodDefinition> _definitions;
  final DateTime Function() _now;

  Future<List<FoodItemModel>>? _inFlight;

  FeaturedFoodsService({
    required this.remoteDataSource,
    required this.localDataSource,
    List<FeaturedFoodDefinition> definitions =
        FeaturedFoodsCatalog.foods,
    DateTime Function()? now,
  })  : _definitions = List.unmodifiable(definitions),
        _now = now ?? DateTime.now {
    if (_definitions.isEmpty ||
        _definitions.length >
            FeaturedFoodsLocalDataSource.maxCachedFoods) {
      throw ArgumentError('Invalid featured foods catalog.');
    }

    final ids = <int>{};

    for (final definition in _definitions) {
      if (definition.fdcId <= 0 ||
          !ids.add(definition.fdcId) ||
          definition.requiredNameParts.isEmpty ||
          definition.requiredNameParts.any(
                (part) => !RegExp(r'[a-zA-Z0-9]').hasMatch(part),
          )) {
        throw ArgumentError(
          'Invalid featured food definition: '
              '${definition.fdcId}',
        );
      }
    }
  }

  // --------------------------------------------------
  // Public API
  // --------------------------------------------------

  Future<List<FoodItemModel>> getFeaturedFoods({
    CancelToken? cancelToken,
  }) async {
    _throwIfCancelled(cancelToken);

    final request = _inFlight ?? _startRequest();

    if (cancelToken == null) {
      return request;
    }

    final foods = await Future.any<List<FoodItemModel>>([
      request,
      cancelToken.whenCancel.then<List<FoodItemModel>>(
            (error) => throw error,
      ),
    ]);

    _throwIfCancelled(cancelToken);

    return foods;
  }

  // --------------------------------------------------
  // Share one request between concurrent callers.
  // --------------------------------------------------

  Future<List<FoodItemModel>> _startRequest() {
    final request = _loadFeaturedFoods().whenComplete(() {
      _inFlight = null;
    });

    _inFlight = request;

    return request;
  }

  // --------------------------------------------------
  // Cache-first loading strategy.
  // --------------------------------------------------

  Future<List<FoodItemModel>> _loadFeaturedFoods() async {
    final cache = await localDataSource.read();

    final now = _now().toUtc();

    final validCache = cache != null &&
        !cache.fetchedAt.isAfter(now) &&
        _isCompleteSnapshot(cache.foods)
        ? cache
        : null;

    if (validCache != null &&
        validCache.isFresh(
          now: now,
          maxAge: cacheMaxAge,
        )) {
      return validCache.foods;
    }

    late final List<FoodItemModel> foods;

    try {
      foods = await _fetchFeaturedFoods();
    } catch (_) {
      if (validCache != null) {
        return validCache.foods;
      }

      rethrow;
    }

    // A local storage failure must not discard
    // successfully fetched USDA data.

    try {
      await localDataSource.write(
        foods: foods,
        fetchedAt: _now().toUtc(),
      );
    } catch (_) {
      // Return real remote data even if caching fails.
    }

    return foods;
  }

  // --------------------------------------------------
  // Fetch and validate USDA foods.
  // --------------------------------------------------

  Future<List<FoodItemModel>> _fetchFeaturedFoods() async {
    final foods = <FoodItemModel>[];

    for (final definition in _definitions) {
      final food = await remoteDataSource.getFoodById(
        definition.foodId,
      );

      if (food == null) {
        throw StateError(
          'Featured USDA food not found: '
              '${definition.fdcId}',
        );
      }

      if (!_matchesDefinition(food, definition)) {
        throw FormatException(
          'Invalid featured USDA food: '
              '${definition.fdcId}',
        );
      }

      foods.add(food);
    }

    return List<FoodItemModel>.unmodifiable(foods);
  }

  // --------------------------------------------------
  // Validate a complete cached catalog snapshot.
  // --------------------------------------------------

  bool _isCompleteSnapshot(
      List<FoodItemModel> foods,
      ) {
    if (foods.length != _definitions.length) {
      return false;
    }

    for (var index = 0; index < _definitions.length; index++) {
      if (!_matchesDefinition(
        foods[index],
        _definitions[index],
      )) {
        return false;
      }
    }

    return true;
  }

  // --------------------------------------------------
  // Validate food identity and nutrition data.
  // --------------------------------------------------

  bool _matchesDefinition(
      FoodItemEntity food,
      FeaturedFoodDefinition definition,
      ) {
    if (food.source != FoodSource.usda ||
        food.isBranded ||
        food.id != definition.foodId ||
        food.externalId != definition.fdcId.toString() ||
        food.servingUnit != ServingUnit.grams ||
        food.category.trim().isEmpty ||
        !definition.matchesName(food.name)) {
      return false;
    }

    if (!_isPositive(food.defaultServingAmount) ||
        !_isPositive(food.detailServingAmount)) {
      return false;
    }

    final nutrients = [
      food.caloriesPer100g,
      food.proteinPer100g,
      food.carbsPer100g,
      food.fatPer100g,
      food.fiberPer100g,
      food.sugarPer100g,
    ];

    return nutrients.every(
          (value) => value.isFinite && value >= 0,
    );
  }

  bool _isPositive(num value) {
    return value.isFinite && value > 0;
  }

  // --------------------------------------------------
  // Consumer-level cancellation.
  // --------------------------------------------------

  void _throwIfCancelled(CancelToken? cancelToken) {
    if (cancelToken != null && cancelToken.isCancelled) {
      throw cancelToken.cancelError!;
    }
  }
}
