import 'dart:typed_data';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:nutrivision/features/food_analysis/domain/entities/food_item_entity.dart';
import 'package:nutrivision/features/meal_tracking/data/models/meal_model.dart';
import 'package:nutrivision/features/meal_tracking/domain/entities/meal_entity.dart';
import 'package:nutrivision/features/recommendations/domain/entities/recipe_entity.dart';

/// Path: users/{uid}/meals/{mealId}
/// Hydration: users/{uid}/hydration/{YYYY-MM-DD}
class MealFirestoreDataSource {
  final FirebaseFirestore _db;
  final FirebaseAuth _auth;

  MealFirestoreDataSource({
    required FirebaseFirestore firestore,
    required FirebaseAuth auth,
  }) : this._(firestore, auth);

  MealFirestoreDataSource._(
      this._db,
      this._auth,
      );

  // ==============================
  // Authentication
  // ==============================

  String get _uid {
    final uid = _auth.currentUser?.uid;

    if (uid == null) {
      throw StateError('User is not signed in.');
    }

    return uid;
  }

  String get currentUid => _uid;
  String? get authenticatedUid => _auth.currentUser?.uid;

  void ensureSession(String expectedUid) {
    if (_auth.currentUser?.uid != expectedUid) {
      throw StateError(
        'Authentication session changed.',
      );
    }
  }

  CollectionReference<Map<String, dynamic>> get _meals =>
      _db.collection('users').doc(_uid).collection('meals');

  CollectionReference<Map<String, dynamic>> get _hydration =>
      _db.collection('users').doc(_uid).collection('hydration');

  // ==============================
  // Create Meal
  // ==============================

  Future<MealEntity> createMeal(MealEntity meal) async {
    final uid = _uid;

    final ref = _db
        .collection('users')
        .doc(uid)
        .collection('meals')
        .doc();

    final model = MealModel.fromEntity(
      meal.copyWith(
        id: ref.id,
        loggedAt: meal.loggedAt ?? DateTime.now(),
      ),
    );

    ensureSession(uid);

    await ref.set(
      model.toFirestore(isNew: true),
    );

    ensureSession(uid);

    final snapshot = await ref.get();

    ensureSession(uid);

    return MealModel.fromFirestore(snapshot);
  }

  // ==============================
  // Read Meals
  // ==============================

  Future<MealEntity?> getMealById(String id) async {
    final uid = _uid;

    final snapshot = await _meals.doc(id).get();

    ensureSession(uid);

    return snapshot.exists
        ? MealModel.fromFirestore(snapshot)
        : null;
  }

  Stream<MealEntity> watchMeal(String id) {
    final uid = _uid;

    return _meals
        .doc(id)
        .snapshots()
        .map((snapshot) {
      ensureSession(uid);

      if (!snapshot.exists) {
        throw StateError('Meal $id not found.');
      }

      return MealModel.fromFirestore(snapshot);
    });
  }

  Query<Map<String, dynamic>> _range(
      DateTime startUtc,
      DateTime endUtc,
      ) =>
      _meals
          .where(
        'loggedAt',
        isGreaterThanOrEqualTo:
        Timestamp.fromDate(startUtc),
      )
          .where(
        'loggedAt',
        isLessThan: Timestamp.fromDate(endUtc),
      )
          .orderBy(
        'loggedAt',
        descending: true,
      );

  Future<List<MealEntity>> getMealsByDateRange(
      DateTime startUtc,
      DateTime endUtc,
      ) async {
    final uid = _uid;

    final snapshot = await _range(
      startUtc,
      endUtc,
    ).get();

    ensureSession(uid);

    return snapshot.docs
        .map(MealModel.fromFirestore)
        .toList();
  }

  Stream<List<MealEntity>> watchMealsByDateRange(
      DateTime startUtc,
      DateTime endUtc,
      ) {
    final uid = _uid;

    return _range(startUtc, endUtc)
        .snapshots()
        .map((snapshot) {
      ensureSession(uid);

      return snapshot.docs
          .map(MealModel.fromFirestore)
          .toList();
    });
  }

  Future<List<MealEntity>> getMeals() async {
    final uid = _uid;

    final snapshot = await _meals
        .orderBy('loggedAt', descending: true)
        .get();

    ensureSession(uid);

    return snapshot.docs
        .map(MealModel.fromFirestore)
        .toList();
  }

  // ==============================
  // Delete Meal
  // ==============================

  Future<void> deleteMeal(String id) async {
    final uid = _uid;
    final ref = _meals.doc(id);

    await ref.delete();

    ensureSession(uid);
  }

  // ==============================
  // Add Food
  // ==============================

  Future<MealEntity> addFoodToMeal({
    required String mealId,
    required FoodItemEntity food,
    required double servingGrams,
  }) {
    _checkPositive(servingGrams);

    return _mutateItems(mealId, (items) {
      final list = List<MealFoodItemEntity>.from(items);

      final index = list.indexWhere(
            (item) => item.food.id == food.id,
      );

      if (index >= 0) {
        final existing = list[index];

        if (existing.food.servingUnit !=
            food.servingUnit) {
          throw StateError(
            'Cannot merge food items with different serving units.',
          );
        }

        final updatedServing =
            existing.servingGrams + servingGrams;

        _checkPositive(updatedServing);

        list[index] = existing.copyWith(
          servingGrams: updatedServing,
        );
      } else {
        list.add(
          MealFoodItemEntity(
            food: food,
            servingGrams: servingGrams,
          ),
        );
      }

      return list;
    });
  }



  Future<MealEntity> addFoodsToMeal({
    required String mealId,
    required List<MealFoodItemEntity> items,
  }) => _addFoodsToMeal(mealId: mealId, items: items);

  Future<MealEntity> addFoodsToMealWithPhoto({
    required String mealId,
    required List<MealFoodItemEntity> items,
    required List<int> photoBytes,
  }) {
    if (photoBytes.isEmpty ||
        photoBytes.length > 40 * 1024 ||
        photoBytes.any((byte) => byte < 0 || byte > 255)) {
      throw ArgumentError('Invalid meal photo.');
    }

    return _addFoodsToMeal(
      mealId: mealId,
      items: items,
      photoBytes: List<int>.unmodifiable(photoBytes),
    );
  }

  Future<MealEntity> _addFoodsToMeal({
    required String mealId,
    required List<MealFoodItemEntity> items,
    List<int>? photoBytes,
  }) {
    if (mealId.trim().isEmpty ||
        mealId.contains('/') ||
        items.isEmpty ||
        items.length > 12) {
      throw ArgumentError(
        'Invalid meal food batch.',
      );
    }

    final additions =
    List<MealFoodItemEntity>.unmodifiable(items);

    for (final item in additions) {
      _checkPositive(item.servingGrams);

      if (item.food.id.trim().isEmpty ||
          item.food.servingUnit != ServingUnit.grams) {
        throw ArgumentError(
          'Invalid analyzed food.',
        );
      }
    }

    return _mutateItems(mealId, (existingItems) {
      final updated =
      List<MealFoodItemEntity>.of(existingItems);

      for (final item in additions) {
        final index = updated.indexWhere(
              (existing) =>
          existing.food.id == item.food.id,
        );

        if (index == -1) {
          updated.add(item);
          continue;
        }

        final existing = updated[index];

        if (existing.food.servingUnit !=
            item.food.servingUnit ||
            existing.food.source != item.food.source) {
          throw StateError(
            'Cannot merge incompatible foods.',
          );
        }

        final serving =
            existing.servingGrams + item.servingGrams;

        _checkPositive(serving);

        updated[index] = existing.copyWith(
          servingGrams: serving,
        );
      }

      return updated;
    }, photoBytes: photoBytes);
  }


  // ==============================
  // Remove Food
  // ==============================

  Future<MealEntity> removeFoodFromMeal({
    required String mealId,
    required String foodId,
  }) {
    return _mutateItems(
      mealId,
          (items) => items
          .where((item) => item.food.id != foodId)
          .toList(),
    );
  }

  // ==============================
  // Scale Servings
  // ==============================

  Future<MealEntity> scaleMealServings({
    required String mealId,
    required double multiplier,
  }) {
    _checkPositive(multiplier);

    return _mutateItems(
      mealId,
          (items) => items.map((item) {
        return item.copyWith(
          servingGrams:
          (item.servingGrams * multiplier)
              .clamp(10, 2000)
              .toDouble(),
        );
      }).toList(),
    );
  }

  // ==============================
  // Update Meal Information
  // ==============================

  Future<MealEntity> updateMealInfo({
    required String mealId,
    required String name,
    required String mealType,
    required String timeLabel,
  }) async {
    final uid = _uid;

    final ref = _meals.doc(mealId);

    await ref.update({
      'name': name,
      'mealType': mealType,
      'timeLabel': timeLabel,
      'updatedAt': FieldValue.serverTimestamp(),
    });

    ensureSession(uid);

    final snapshot = await ref.get();

    ensureSession(uid);

    return MealModel.fromFirestore(snapshot);
  }

  // ==============================
  // Planned Recipes
  // ==============================

  /// A planned meal is not a consumed meal.
  Future<MealEntity> addRecipeToMealPlan(
      RecipeEntity recipe,
      ) {
    throw UnimplementedError(
      'Planned recipes require separate storage.',
    );
  }

  // ==============================
  // Shared Transaction
  // ==============================

  Future<MealEntity> _mutateItems(
      String mealId,
      List<MealFoodItemEntity> Function(
          List<MealFoodItemEntity>,
          ) transform, {
        List<int>? photoBytes,
      }) async {
    final uid = _uid;

    final ref = _db
        .collection('users')
        .doc(uid)
        .collection('meals')
        .doc(mealId);

    final updatedMeal =
    await _db.runTransaction<MealEntity>((tx) async {
      ensureSession(uid);

      final snapshot = await tx.get(ref);

      ensureSession(uid);

      if (!snapshot.exists) {
        throw StateError(
          'Meal $mealId not found.',
        );
      }

      final current =
      MealModel.fromFirestore(snapshot);

      final items = transform(current.items);

      tx.update(ref, {
        if (photoBytes != null)
          'photoBytes': Blob(Uint8List.fromList(photoBytes)),
        'items': items
            .map(
              (item) =>
              MealFoodItemModel.fromEntity(item)
                  .toJson(),
        )
            .toList(),
        'updatedAt': FieldValue.serverTimestamp(),
      });

      return MealModel.fromEntity(
        current.copyWith(items: items, photoBytes: photoBytes),
      );
    });

    ensureSession(uid);

    return updatedMeal;
  }

  void _checkPositive(double value) {
    if (!value.isFinite || value <= 0) {
      throw ArgumentError(
        'Value must be finite and positive.',
      );
    }
  }

  // ==============================
  // Hydration
  // ==============================

  static String dayId(DateTime local) =>
      '${local.year}-'
          '${local.month.toString().padLeft(2, '0')}-'
          '${local.day.toString().padLeft(2, '0')}';

  Stream<int> watchWater(String dayId) {
    final uid = _uid;

    return _hydration
        .doc(dayId)
        .snapshots()
        .map((snapshot) {
      ensureSession(uid);

      return (snapshot.data()?['consumedMl'] as num?)
          ?.toInt() ??
          0;
    });
  }

  Future<int> addWater(
      String dayId,
      int deltaMl,
      ) async {
    final uid = _uid;

    final ref = _hydration.doc(dayId);

    final updatedWater =
    await _db.runTransaction<int>((tx) async {
      ensureSession(uid);

      final snapshot = await tx.get(ref);

      ensureSession(uid);

      final current =
          (snapshot.data()?['consumedMl'] as num?)
              ?.toInt() ??
              0;

      final next = (current + deltaMl)
          .clamp(0, 20000)
          .toInt();

      if (snapshot.exists) {
        tx.update(ref, {
          'date': dayId,
          'consumedMl': next,
          'updatedAt': FieldValue.serverTimestamp(),
        });
      } else {
        tx.set(ref, {
          'date': dayId,
          'consumedMl': next,
          'createdAt': FieldValue.serverTimestamp(),
          'updatedAt': FieldValue.serverTimestamp(),
        });
      }

      return next;
    });

    ensureSession(uid);

    return updatedWater;
  }
}
