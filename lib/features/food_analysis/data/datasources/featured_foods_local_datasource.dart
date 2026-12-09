

import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import 'package:nutrivision/features/food_analysis/data/models/food_item_model.dart';
import 'package:nutrivision/features/food_analysis/domain/entities/food_item_entity.dart';

class FeaturedFoodsCache {
  final List<FoodItemModel> foods;

  final DateTime fetchedAt;

  FeaturedFoodsCache({
    required List<FoodItemModel> foods,
    required this.fetchedAt,
  }) : foods = List<FoodItemModel>.unmodifiable(
    foods,
  );

  bool isFresh({
    required DateTime now,
    required Duration maxAge,
  }) {
    final age = now.difference(fetchedAt);

    return !age.isNegative && age < maxAge;
  }
}

class FeaturedFoodsLocalDataSource {
  static const String cacheKey =
      'nutrivision_featured_foods_v1';

  static const int schemaVersion = 1;

  static const int maxCachedFoods = 30;

  final SharedPreferences preferences;

  const FeaturedFoodsLocalDataSource({
    required this.preferences,
  });

  // --------------------------------------------------
  // Read cached USDA foods.
  // --------------------------------------------------

  Future<FeaturedFoodsCache?> read() async {
    try {
      final raw = preferences.getString(
        cacheKey,
      );

      if (raw == null || raw.trim().isEmpty) {
        return null;
      }

      final decoded = jsonDecode(raw);

      if (decoded is! Map<String, dynamic>) {
        return null;
      }

      if (decoded['schemaVersion'] !=
          schemaVersion) {
        return null;
      }

      final rawFetchedAt =
      decoded['fetchedAt'];

      if (rawFetchedAt is! String) {
        return null;
      }

      final fetchedAt = DateTime.tryParse(
        rawFetchedAt,
      );

      if (fetchedAt == null) {
        return null;
      }

      final rawFoods = decoded['foods'];

      if (rawFoods is! List ||
          rawFoods.isEmpty ||
          rawFoods.length > maxCachedFoods) {
        return null;
      }

      final foods = <FoodItemModel>[];

      final ids = <String>{};

      for (final item in rawFoods) {
        if (item is! Map<String, dynamic>) {
          return null;
        }

        final food = FoodItemModel.fromJson(
          item,
        );

        if (!_isValidFeaturedFood(food)) {
          return null;
        }

        if (!ids.add(food.id)) {
          return null;
        }

        foods.add(food);
      }

      return FeaturedFoodsCache(
        foods: foods,
        fetchedAt: fetchedAt.toUtc(),
      );
    } catch (_) {
      // Corrupted or incompatible cache data
      // must never crash the search screen.
      return null;
    }
  }

  // --------------------------------------------------
  // Write a complete, validated cache snapshot.
  // --------------------------------------------------

  Future<void> write({
    required List<FoodItemEntity> foods,
    required DateTime fetchedAt,
  }) async {
    if (foods.isEmpty) {
      throw ArgumentError(
        'Featured foods cannot be empty.',
      );
    }

    if (foods.length > maxCachedFoods) {
      throw ArgumentError(
        'Too many featured foods.',
      );
    }

    final ids = <String>{};

    final models = <FoodItemModel>[];

    for (final food in foods) {
      if (!_isValidFeaturedFood(food)) {
        throw ArgumentError(
          'Invalid featured food: ${food.id}',
        );
      }

      if (!ids.add(food.id)) {
        throw ArgumentError(
          'Duplicate featured food: ${food.id}',
        );
      }

      models.add(
        FoodItemModel.fromEntity(food),
      );
    }

    final payload = <String, dynamic>{
      'schemaVersion': schemaVersion,

      'fetchedAt':
      fetchedAt.toUtc().toIso8601String(),

      'foods': models
          .map((food) => food.toJson())
          .toList(),
    };

    final saved = await preferences.setString(
      cacheKey,
      jsonEncode(payload),
    );

    if (!saved) {
      throw StateError(
        'Failed to save featured foods cache.',
      );
    }
  }

  // --------------------------------------------------
  // Remove featured foods without affecting
  // user preferences or other cached features.
  // --------------------------------------------------

  Future<void> clear() async {
    final removed = await preferences.remove(
      cacheKey,
    );

    if (!removed) {
      throw StateError(
        'Failed to clear featured foods cache.',
      );
    }
  }

  // --------------------------------------------------
  // Cache integrity validation.
  // --------------------------------------------------

  bool _isValidFeaturedFood(
      FoodItemEntity food,
      ) {
    if (food.source != FoodSource.usda) {
      return false;
    }

    // Featured foods are generic USDA foods,
    // not branded commercial products.
    if (food.isBranded) {
      return false;
    }

    final externalId = food.externalId;

    if (externalId == null) {
      return false;
    }

    final fdcId = int.tryParse(externalId);

    if (fdcId == null || fdcId <= 0) {
      return false;
    }

    if (food.id != 'usda_$fdcId') {
      return false;
    }

    if (food.name.trim().isEmpty ||
        food.category.trim().isEmpty) {
      return false;
    }

    if (food.servingUnit != ServingUnit.grams) {
      return false;
    }

    if (!_isPositive(
      food.defaultServingGrams,
    )) {
      return false;
    }

    if (!_isPositive(
      food.detailServingAmount,
    )) {
      return false;
    }

    final nutrients = [
      food.caloriesPer100g,
      food.proteinPer100g,
      food.carbsPer100g,
      food.fatPer100g,
    ];

    if (nutrients.any(
          (value) =>
      !value.isFinite || value < 0,
    )) {
      return false;
    }

    return true;
  }

  bool _isPositive(num value) {
    return value.isFinite && value > 0;
  }
}
