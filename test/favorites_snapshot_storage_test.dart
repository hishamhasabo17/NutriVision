
import 'dart:convert';

import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:nutrivision/features/favorites/data/datasources/favorites_local_datasource.dart';
import 'package:nutrivision/features/favorites/data/datasources/favorites_remote_datasource.dart';
import 'package:nutrivision/features/favorites/domain/entities/favorite_item_entity.dart';

import 'package:nutrivision/features/food_analysis/data/models/food_item_model.dart';
import 'package:nutrivision/features/food_analysis/domain/entities/food_item_entity.dart';

const testFood = FoodItemModel(
  id: 'off_3017620422003',
  externalId: '3017620422003',
  source: FoodSource.openFoodFacts,
  name: 'Example Chocolate Spread',
  preparation: '',
  emoji: '🍫',
  category: 'Other',
  servingLabel: '100g serving',
  servingUnit: ServingUnit.grams,
  defaultServingGrams: 100,
  detailServingGrams: 100,
  caloriesPer100g: 539,
  proteinPer100g: 6.3,
  carbsPer100g: 57.5,
  fatPer100g: 30.9,
  fiberPer100g: 0,
  sugarPer100g: 56.3,
  hasFiberData: false,
  hasSugarData: true,
  barcode: '3017620422003',
  brandName: 'Example Brand',
  brandOwner: 'Example Company',
  imageUrl: 'https://example.com/chocolate.jpg',
);

const testFavorite = FavoriteItemEntity(
  id: 'off_3017620422003',
  type: FavoriteType.food,
  title: 'Example Chocolate Spread',
  subtitle: '539 kcal · 6g protein',
  emoji: '🍫',
  calories: 539,
  proteinGrams: 6,
  imageUrl: 'https://example.com/chocolate.jpg',
  foodSnapshot: testFood,
);

const legacyFavorite = FavoriteItemEntity(
  id: 'food_chicken_breast',
  type: FavoriteType.food,
  title: 'Chicken Breast',
  subtitle: '165 kcal · 31g protein',
  emoji: '🍗',
  calories: 165,
  proteinGrams: 31,
);

void expectCompleteSnapshot(
    FavoriteItemEntity favorite,
    ) {
  expect(favorite.id, testFavorite.id);
  expect(favorite.hasFoodSnapshot, isTrue);

  final food = favorite.foodSnapshot!;

  expect(food.id, testFood.id);
  expect(food.externalId, testFood.externalId);
  expect(food.name, testFood.name);
  expect(food.source, FoodSource.openFoodFacts);

  expect(food.brandName, 'Example Brand');
  expect(food.brandOwner, 'Example Company');
  expect(food.isBranded, isTrue);

  expect(food.barcode, testFood.barcode);
  expect(food.imageUrl, testFood.imageUrl);

  expect(food.servingUnit, ServingUnit.grams);
  expect(food.defaultServingAmount, 100);
  expect(food.detailServingAmount, 100);

  expect(food.caloriesPer100g, 539);
  expect(food.proteinPer100g, 6.3);
  expect(food.carbsPer100g, 57.5);
  expect(food.fatPer100g, 30.9);
  expect(food.sugarPer100g, 56.3);

  expect(food.hasFiberData, isFalse);
  expect(food.hasSugarData, isTrue);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const userA = 'snapshot_user_a';
  const userB = 'snapshot_user_b';

  const storageKey = 'nutrivision_favorites_v1';

  group('Firestore favorite snapshots', () {
    late FakeFirebaseFirestore firestore;
    late FavoritesRemoteDataSource dataSource;

    setUp(() {
      firestore = FakeFirebaseFirestore();

      dataSource = FavoritesRemoteDataSource(
        firestore: firestore,
      );
    });

    test('writes complete snapshot to Firestore', () async {
      final added = await dataSource.toggleFavorite(
        uid: userA,
        item: testFavorite,
      );

      expect(added, isTrue);

      final documents = await firestore
          .collection('users')
          .doc(userA)
          .collection('favorites')
          .get();

      expect(documents.docs.length, 1);

      final data = documents.docs.single.data();

      expect(data['schemaVersion'], 1);
      expect(data['createdAt'], isNotNull);
      expect(data['updatedAt'], isNotNull);

      final snapshot = Map<String, dynamic>.from(
        data['foodSnapshot'] as Map,
      );

      expect(snapshot['id'], testFood.id);
      expect(snapshot['source'], 'openFoodFacts');
      expect(snapshot['brandName'], 'Example Brand');
      expect(snapshot['brandOwner'], 'Example Company');
      expect(snapshot['imageUrl'], testFood.imageUrl);
      expect(snapshot['caloriesPer100g'], 539);
      expect(snapshot['proteinPer100g'], 6.3);
      expect(snapshot['carbsPer100g'], 57.5);
      expect(snapshot['fatPer100g'], 30.9);
      expect(snapshot['hasFiberData'], isFalse);
      expect(snapshot['hasSugarData'], isTrue);
    });

    test('restores snapshot using a new data source', () async {
      await dataSource.toggleFavorite(
        uid: userA,
        item: testFavorite,
      );

      final reopenedDataSource =
      FavoritesRemoteDataSource(
        firestore: firestore,
      );

      final items = await reopenedDataSource.getFavorites(
        uid: userA,
      );

      expect(items.length, 1);
      expectCompleteSnapshot(items.single);
    });

    test('keeps snapshots isolated by user UID', () async {
      await dataSource.toggleFavorite(
        uid: userA,
        item: testFavorite,
      );

      final itemsA = await dataSource.getFavorites(
        uid: userA,
      );

      final itemsB = await dataSource.getFavorites(
        uid: userB,
      );

      expect(itemsA.length, 1);
      expectCompleteSnapshot(itemsA.single);
      expect(itemsB, isEmpty);
    });

    test('supports legacy and snapshot favorites together', () async {
      await dataSource.toggleFavorite(
        uid: userA,
        item: testFavorite,
      );

      await dataSource.toggleFavorite(
        uid: userA,
        item: legacyFavorite,
      );

      final items = await dataSource.getFavorites(
        uid: userA,
      );

      expect(items.length, 2);

      final savedFood = items.firstWhere(
            (item) => item.id == testFavorite.id,
      );

      final legacy = items.firstWhere(
            (item) => item.id == legacyFavorite.id,
      );

      expectCompleteSnapshot(savedFood);

      expect(legacy.hasFoodSnapshot, isFalse);
      expect(legacy.foodSnapshot, isNull);
      expect(legacy.calories, 165);
    });

    test('removes favorite including its snapshot', () async {
      await dataSource.toggleFavorite(
        uid: userA,
        item: testFavorite,
      );

      await dataSource.removeFavorite(
        uid: userA,
        id: testFavorite.id,
        type: FavoriteType.food,
      );

      final items = await dataSource.getFavorites(
        uid: userA,
      );

      expect(items, isEmpty);

      final documents = await firestore
          .collection('users')
          .doc(userA)
          .collection('favorites')
          .get();

      expect(documents.docs, isEmpty);
    });

    test('watchFavorites emits complete snapshot', () async {
      final update = dataSource
          .watchFavorites(uid: userA)
          .firstWhere((items) => items.isNotEmpty)
          .timeout(const Duration(seconds: 5));

      final verification = update.then((items) {
        expect(items.length, 1);
        expectCompleteSnapshot(items.single);
      });

      await dataSource.toggleFavorite(
        uid: userA,
        item: testFavorite,
      );

      await verification;
    });
  });

  group('Local favorite snapshots', () {
    late SharedPreferences preferences;
    late FavoritesLocalDataSource dataSource;

    setUp(() async {
      SharedPreferences.setMockInitialValues({
        storageKey: '[]',
      });

      preferences =
      await SharedPreferences.getInstance();

      dataSource = FavoritesLocalDataSource(
        preferences: preferences,
      );
    });

    test('writes snapshot to local JSON storage', () async {
      await dataSource.toggleFavorite(testFavorite);

      final savedJson = preferences.getString(
        storageKey,
      );

      expect(savedJson, isNotNull);

      final items = jsonDecode(savedJson!) as List;

      expect(items.length, 1);

      final snapshot = Map<String, dynamic>.from(
        (items.single as Map)['foodSnapshot'] as Map,
      );

      expect(snapshot['brandName'], 'Example Brand');
      expect(snapshot['source'], 'openFoodFacts');
      expect(snapshot['imageUrl'], testFood.imageUrl);
      expect(snapshot['caloriesPer100g'], 539);
    });

    test('restores complete snapshot after reopening storage', () async {
      await dataSource.toggleFavorite(testFavorite);

      final savedJson = preferences.getString(
        storageKey,
      );

      expect(savedJson, isNotNull);

      SharedPreferences.setMockInitialValues({
        storageKey: savedJson!,
      });

      final reopenedPreferences =
      await SharedPreferences.getInstance();

      final reopenedDataSource =
      FavoritesLocalDataSource(
        preferences: reopenedPreferences,
      );

      final items =
      await reopenedDataSource.getFavorites();

      expect(items.length, 1);
      expectCompleteSnapshot(items.single);
    });

    test('preserves legacy favorites alongside snapshots', () async {
      await dataSource.toggleFavorite(testFavorite);
      await dataSource.toggleFavorite(legacyFavorite);

      final items = await dataSource.getFavorites();

      expect(items.length, 2);

      final snapshotFavorite = items.firstWhere(
            (item) => item.id == testFavorite.id,
      );

      final legacy = items.firstWhere(
            (item) => item.id == legacyFavorite.id,
      );

      expectCompleteSnapshot(snapshotFavorite);
      expect(legacy.hasFoodSnapshot, isFalse);
      expect(legacy.foodSnapshot, isNull);
    });

    test('removed snapshot stays removed after reload', () async {
      await dataSource.toggleFavorite(testFavorite);

      await dataSource.removeFavorite(
        id: testFavorite.id,
        type: FavoriteType.food,
      );

      final savedJson = preferences.getString(
        storageKey,
      );

      expect(savedJson, '[]');

      SharedPreferences.setMockInitialValues({
        storageKey: savedJson!,
      });

      final reopenedPreferences =
      await SharedPreferences.getInstance();

      final reopenedDataSource =
      FavoritesLocalDataSource(
        preferences: reopenedPreferences,
      );

      expect(
        await reopenedDataSource.getFavorites(),
        isEmpty,
      );
    });
  });
}
