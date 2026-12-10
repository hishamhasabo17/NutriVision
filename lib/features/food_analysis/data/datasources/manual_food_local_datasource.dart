
import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import 'package:nutrivision/features/food_analysis/data/models/food_item_model.dart';
import 'package:nutrivision/features/food_analysis/domain/entities/food_item_entity.dart';

class ManualFoodLocalDataSource {
  static const String _storagePrefix =
      'nutrivision_manual_foods_v1';

  static const int _schemaVersion = 1;

  final SharedPreferences preferences;

  Future<void> _operationQueue =
  Future<void>.value();

  ManualFoodLocalDataSource({
    required this.preferences,
  });

  // --------------------------------------------------
  // User-scoped storage.
  // --------------------------------------------------

  static String storageKeyForUser(String userId) {
    final normalizedUserId = userId.trim();

    if (normalizedUserId.isEmpty) {
      throw ArgumentError(
        'A user ID is required for manual food storage.',
      );
    }

    final encodedUserId = base64Url.encode(
      utf8.encode(normalizedUserId),
    );

    return '${_storagePrefix}_$encodedUserId';
  }

  // --------------------------------------------------
  // Serialize storage operations.
  //
  // Prevent concurrent read-modify-write operations
  // from overwriting each other's changes.
  // --------------------------------------------------

  Future<T> _enqueue<T>(
      Future<T> Function() operation,
      ) {
    final next = _operationQueue.then<T>(
          (_) => operation(),
    );

    _operationQueue = next.then<void>(
          (_) {},
      onError: (
          Object error,
          StackTrace stackTrace,
          ) {},
    );

    return next;
  }

  // --------------------------------------------------
  // Validate stored manual food data.
  // --------------------------------------------------

  static bool _isValidNumber(double value) {
    return value.isFinite && value >= 0;
  }

  static bool _isValidServing(double value) {
    return value.isFinite && value > 0;
  }

  static bool _isValidManualFood(
      FoodItemEntity food,
      ) {
    if (food.source != FoodSource.manual) {
      return false;
    }

    if (!food.id.startsWith('manual_') ||
        food.id.length <= 'manual_'.length ||
        food.id != food.id.trim()) {
      return false;
    }

    if (food.name.trim().isEmpty ||
        food.name.trim().length > 120) {
      return false;
    }

    if (!_isValidServing(
      food.defaultServingAmount,
    ) ||
        !_isValidServing(
          food.detailServingAmount,
        )) {
      return false;
    }

    final nutrients = <double>[
      food.caloriesPer100g,
      food.proteinPer100g,
      food.carbsPer100g,
      food.fatPer100g,
      food.fiberPer100g,
      food.sugarPer100g,
    ];

    if (!nutrients.every(_isValidNumber)) {
      return false;
    }

    // Ensure the existing food entity can calculate
    // nutrition without producing infinite values.

    for (final nutrient in nutrients) {
      if (!(nutrient * food.defaultServingAmount)
          .isFinite ||
          !(nutrient * food.detailServingAmount)
              .isFinite) {
        return false;
      }
    }

    if (!food.hasFiberData &&
        food.fiberPer100g != 0) {
      return false;
    }

    if (!food.hasSugarData &&
        food.sugarPer100g != 0) {
      return false;
    }

    return true;
  }

  // --------------------------------------------------
  // Read persisted manual foods.
  // --------------------------------------------------

  Future<List<FoodItemModel>> _readFoods(
      String storageKey,
      ) async {
    await preferences.reload();

    final raw = preferences.getString(
      storageKey,
    );

    if (raw == null) {
      return <FoodItemModel>[];
    }

    final decoded = jsonDecode(raw);

    if (decoded is! Map<String, dynamic>) {
      throw const FormatException(
        'Invalid manual food storage format.',
      );
    }

    if (decoded['schemaVersion'] !=
        _schemaVersion) {
      throw const FormatException(
        'Unsupported manual food storage version.',
      );
    }

    final items = decoded['foods'];

    if (items is! List) {
      throw const FormatException(
        'Invalid manual food list.',
      );
    }

    final foods = <FoodItemModel>[];

    final storedIds = <String>{};

    for (final item in items) {
      if (item is! Map<String, dynamic>) {
        throw const FormatException(
          'Invalid stored manual food.',
        );
      }

      if (item['source'] !=
          FoodSource.manual.name) {
        throw const FormatException(
          'Invalid stored manual food source.',
        );
      }

      if (!ServingUnit.values.any(
            (unit) =>
        unit.name == item['servingUnit'],
      )) {
        throw const FormatException(
          'Invalid stored manual food serving unit.',
        );
      }

      // Manual foods must explicitly preserve
      // optional nutrient availability.

      if (item['hasFiberData'] is! bool ||
          item['hasSugarData'] is! bool) {
        throw const FormatException(
          'Invalid nutrient availability metadata.',
        );
      }

      for (final key in [
        'fiberPer100g',
        'sugarPer100g',
      ]) {
        final value = item[key];

        if (value is! num ||
            !value.isFinite ||
            value < 0) {
          throw const FormatException(
            'Invalid stored optional nutrient.',
          );
        }
      }

      final food = FoodItemModel.fromJson(item);

      if (!_isValidManualFood(food)) {
        throw const FormatException(
          'Invalid manual food nutrition or identity.',
        );
      }

      if (!storedIds.add(food.id)) {
        throw const FormatException(
          'Duplicate manual food ID in storage.',
        );
      }

      foods.add(food);
    }

    return foods;
  }

  // --------------------------------------------------
  // Persist manual foods.
  // --------------------------------------------------

  Future<void> _persist(
      String storageKey,
      List<FoodItemModel> foods,
      ) async {
    final encoded = jsonEncode({
      'schemaVersion': _schemaVersion,
      'foods': foods
          .map((food) => food.toJson())
          .toList(),
    });

    final saved = await preferences.setString(
      storageKey,
      encoded,
    );

    if (!saved) {
      throw StateError(
        'Unable to persist manual foods.',
      );
    }
  }

  // --------------------------------------------------
  // Get all foods belonging to a user.
  // --------------------------------------------------

  Future<List<FoodItemEntity>> getFoods({
    required String userId,
  }) {
    final storageKey = storageKeyForUser(
      userId,
    );

    return _enqueue(() async {
      final foods = await _readFoods(
        storageKey,
      );

      return List<FoodItemEntity>.unmodifiable(
        foods,
      );
    });
  }

  // --------------------------------------------------
  // Get a manual food by its stable ID.
  // --------------------------------------------------

  Future<FoodItemEntity?> getFoodById({
    required String userId,
    required String id,
  }) {
    final storageKey = storageKeyForUser(
      userId,
    );

    return _enqueue<FoodItemEntity?>(() async {
      final foods = await _readFoods(
        storageKey,
      );

      final normalizedId = id.trim();

      for (final food in foods) {
        if (food.id == normalizedId) {
          return food;
        }
      }

      return null;
    });
  }

  // --------------------------------------------------
  // Save or update an existing manual food.
  // --------------------------------------------------

  Future<void> saveFood({
    required String userId,
    required FoodItemEntity food,
  }) {
    final storageKey = storageKeyForUser(
      userId,
    );

    return _enqueue<void>(() async {
      if (!_isValidManualFood(food)) {
        throw ArgumentError(
          'Invalid manual food.',
        );
      }

      final foods = await _readFoods(
        storageKey,
      );

      final model = FoodItemModel.fromEntity(
        food,
      );

      final existingIndex = foods.indexWhere(
            (item) => item.id == model.id,
      );

      if (existingIndex >= 0) {
        foods[existingIndex] = model;
      } else {
        foods.insert(0, model);
      }

      await _persist(
        storageKey,
        foods,
      );
    });
  }

  // --------------------------------------------------
  // Delete a manual food.
  // --------------------------------------------------

  Future<bool> deleteFood({
    required String userId,
    required String id,
  }) {
    final storageKey = storageKeyForUser(
      userId,
    );

    return _enqueue<bool>(() async {
      final foods = await _readFoods(
        storageKey,
      );

      final previousLength = foods.length;

      foods.removeWhere(
            (food) => food.id == id.trim(),
      );

      if (foods.length == previousLength) {
        return false;
      }

      await _persist(
        storageKey,
        foods,
      );

      return true;
    });
  }
}

