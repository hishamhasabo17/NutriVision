import 'dart:math';

import 'package:nutrivision/features/food_analysis/data/datasources/manual_food_local_datasource.dart';
import 'package:nutrivision/features/food_analysis/domain/entities/food_item_entity.dart';
import 'package:nutrivision/features/food_analysis/domain/entities/manual_food_input.dart';
import 'package:nutrivision/features/food_analysis/domain/repositories/manual_food_repository.dart';

class ManualFoodRepositoryImpl
    implements ManualFoodRepository {
  final ManualFoodLocalDataSource localDataSource;

  final String? Function() currentUserId;

  final String Function() _idGenerator;

  ManualFoodRepositoryImpl({
    required this.localDataSource,
    required this.currentUserId,
    String Function()? idGenerator,
  }) : _idGenerator =
      idGenerator ?? _generateId;

  // --------------------------------------------------
  // Resolve the current authenticated user.
  // --------------------------------------------------

  String _requireUserId() {
    final userId = currentUserId()?.trim();

    if (userId == null || userId.isEmpty) {
      throw StateError(
        'Sign in to manage manual foods.',
      );
    }

    return userId;
  }

  // --------------------------------------------------
  // Verify that the active account has not changed
  // during an asynchronous operation.
  // --------------------------------------------------

  void _ensureSameUser(String userId) {
    if (currentUserId()?.trim() != userId) {
      throw StateError(
        'The active user session has changed.',
      );
    }
  }

  // --------------------------------------------------
  // Generate a stable, random manual food ID.
  //
  // 128-bit random identifier without a new package.
  // --------------------------------------------------

  static String _generateId() {
    final random = Random.secure();

    final bytes = List<int>.generate(
      16,
          (_) => random.nextInt(256),
    );

    final value = bytes
        .map(
          (byte) => byte
          .toRadixString(16)
          .padLeft(2, '0'),
    )
        .join();

    return 'manual_$value';
  }

  static bool _isManualId(String id) {
    return id.startsWith('manual_') &&
        id.length > 'manual_'.length;
  }

  // --------------------------------------------------
  // Create and persist a new manual food.
  // --------------------------------------------------

  @override
  Future<FoodItemEntity> createFood(
      ManualFoodInput input,
      ) async {
    final userId = _requireUserId();

    final id = _idGenerator();

    final food = input.toEntity(
      id: id,
    );

    _ensureSameUser(userId);

    await localDataSource.saveFood(
      userId: userId,
      food: food,
    );

    _ensureSameUser(userId);

    return food;
  }

  // --------------------------------------------------
  // Retrieve foods belonging to the active user.
  // --------------------------------------------------

  @override
  Future<List<FoodItemEntity>> getFoods() async {
    final userId = _requireUserId();

    final foods = await localDataSource.getFoods(
      userId: userId,
    );

    _ensureSameUser(userId);

    return foods;
  }

  // --------------------------------------------------
  // Retrieve a manual food by its ID.
  // --------------------------------------------------

  @override
  Future<FoodItemEntity?> getFoodById(
      String id,
      ) async {
    final userId = _requireUserId();

    final normalizedId = id.trim();

    if (!_isManualId(normalizedId)) {
      return null;
    }

    final food =
    await localDataSource.getFoodById(
      userId: userId,
      id: normalizedId,
    );

    _ensureSameUser(userId);

    return food;
  }

  // --------------------------------------------------
  // Delete a manual food.
  // --------------------------------------------------

  @override
  Future<bool> deleteFood(
      String id,
      ) async {
    final userId = _requireUserId();

    final normalizedId = id.trim();

    if (!_isManualId(normalizedId)) {
      return false;
    }

    final deleted =
    await localDataSource.deleteFood(
      userId: userId,
      id: normalizedId,
    );

    _ensureSameUser(userId);

    return deleted;
  }
}

