
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:nutrivision/features/favorites/data/datasources/favorites_local_datasource.dart';
import 'package:nutrivision/features/favorites/data/models/favorite_item_model.dart';
import 'package:nutrivision/features/favorites/data/repositories/favorites_repository_impl.dart';
import 'package:nutrivision/features/favorites/domain/entities/favorite_item_entity.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const storageKey = 'nutrivision_favorites_v1';

  const testFood = FavoriteItemEntity(
    id: 'off_3017620422003',
    type: FavoriteType.food,
    title: 'Nutella',
    subtitle: '539 kcal · 6g protein',
    emoji: '🍫',
    calories: 539,
    proteinGrams: 6,
    imageUrl: 'https://example.com/nutella.jpg',
  );

  const testRecipe = FavoriteItemEntity(
    id: 'test_recipe',
    type: FavoriteType.recipe,
    title: 'Chicken Salad',
    subtitle: '350 kcal · 30g protein',
    emoji: '🥗',
    calories: 350,
    proteinGrams: 30,
  );

  late SharedPreferences preferences;
  late FavoritesLocalDataSource dataSource;
  late FavoritesRepositoryImpl repository;

  setUp(() async {
    // Start with empty storage to avoid mock seed data.

    SharedPreferences.setMockInitialValues({
      storageKey: '[]',
    });

    preferences =
    await SharedPreferences.getInstance();

    dataSource = FavoritesLocalDataSource(
      preferences: preferences,
    );

    repository = FavoritesRepositoryImpl(
      localDataSource: dataSource,
    );
  });

  group('Favorite Model Serialization', () {
    test('preserves all fields after JSON round trip', () {
      final model = FavoriteItemModel.fromEntity(
        testFood,
      );

      final encoded = jsonEncode(model.toJson());

      final restored = FavoriteItemModel.fromJson(
        jsonDecode(encoded) as Map<String, dynamic>,
      );

      expect(restored.id, testFood.id);
      expect(restored.type, testFood.type);
      expect(restored.title, testFood.title);
      expect(restored.subtitle, testFood.subtitle);
      expect(restored.emoji, testFood.emoji);
      expect(restored.calories, testFood.calories);
      expect(
        restored.proteinGrams,
        testFood.proteinGrams,
      );
      expect(restored.imageUrl, testFood.imageUrl);
    });

    test('supports favorites without image URL', () {
      final model = FavoriteItemModel.fromEntity(
        testRecipe,
      );

      final restored = FavoriteItemModel.fromJson(
        model.toJson(),
      );

      expect(restored.imageUrl, isNull);
      expect(restored.type, FavoriteType.recipe);
    });

    test('supports legacy JSON without imageUrl field', () {
      final json = FavoriteItemModel.fromEntity(
        testFood,
      ).toJson();

      json.remove('imageUrl');

      final restored = FavoriteItemModel.fromJson(
        json,
      );

      expect(restored.imageUrl, isNull);
      expect(restored.id, testFood.id);
      expect(restored.title, testFood.title);
    });

    test('rejects unknown favorite type', () {
      final json = FavoriteItemModel.fromEntity(
        testFood,
      ).toJson();

      json['type'] = 'unknown';

      expect(
            () => FavoriteItemModel.fromJson(json),
        throwsArgumentError,
      );
    });

    test('favorite identity depends on id and type', () {
      const sameIdentity = FavoriteItemEntity(
        id: 'off_3017620422003',
        type: FavoriteType.food,
        title: 'Updated Nutella',
        subtitle: 'Updated subtitle',
        emoji: '🍫',
        calories: 540,
        proteinGrams: 7,
      );

      expect(sameIdentity, testFood);
      expect(
        sameIdentity.hashCode,
        testFood.hashCode,
      );
    });
  });

  group('Favorites Repository Operations', () {
    test('loads empty stored favorites', () async {
      final items = await repository.getFavorites();

      expect(items, isEmpty);
    });

    test('adds favorite and updates favorite status',
            () async {
          final added = await repository.toggleFavorite(
            testFood,
          );

          expect(added, isTrue);

          final isFavorite = await repository.isFavorite(
            id: testFood.id,
            type: testFood.type,
          );

          expect(isFavorite, isTrue);

          final items = await repository.getFavorites();

          expect(items.length, 1);
          expect(items.single.id, testFood.id);
          expect(items.single.imageUrl, testFood.imageUrl);
        });

    test('toggle removes existing favorite', () async {
      await repository.toggleFavorite(testFood);

      final removed = await repository.toggleFavorite(
        testFood,
      );

      expect(removed, isFalse);

      expect(
        await repository.isFavorite(
          id: testFood.id,
          type: testFood.type,
        ),
        isFalse,
      );

      expect(
        await repository.getFavorites(),
        isEmpty,
      );
    });

    test('removeFavorite removes selected item only',
            () async {
          await repository.toggleFavorite(testFood);
          await repository.toggleFavorite(testRecipe);

          await repository.removeFavorite(
            id: testFood.id,
            type: testFood.type,
          );

          final items = await repository.getFavorites();

          expect(items.length, 1);
          expect(items.single.id, testRecipe.id);
        });

    test('same id with different types remains separate',
            () async {
          const mealWithSameId = FavoriteItemEntity(
            id: 'off_3017620422003',
            type: FavoriteType.meal,
            title: 'Test Meal',
            subtitle: '500 kcal',
            emoji: '🍽',
            calories: 500,
            proteinGrams: 25,
          );

          await repository.toggleFavorite(testFood);
          await repository.toggleFavorite(mealWithSameId);

          final items = await repository.getFavorites();

          expect(items.length, 2);

          expect(
            await repository.isFavorite(
              id: testFood.id,
              type: FavoriteType.food,
            ),
            isTrue,
          );

          expect(
            await repository.isFavorite(
              id: testFood.id,
              type: FavoriteType.meal,
            ),
            isTrue,
          );

          await repository.removeFavorite(
            id: testFood.id,
            type: FavoriteType.food,
          );

          final remaining =
          await repository.getFavorites();

          expect(remaining.length, 1);
          expect(remaining.single.type, FavoriteType.meal);
        });

    test('new favorites appear first', () async {
      await repository.toggleFavorite(testFood);
      await repository.toggleFavorite(testRecipe);

      final items = await repository.getFavorites();

      expect(items.first.id, testRecipe.id);
      expect(items.last.id, testFood.id);
    });
  });

  group('Favorites Persistence', () {
    test('restores favorite from persisted JSON',
            () async {
          await repository.toggleFavorite(testFood);

          final savedJson = preferences.getString(
            storageKey,
          );

          expect(savedJson, isNotNull);

          // Simulate application storage being reopened.

          SharedPreferences.setMockInitialValues({
            storageKey: savedJson!,
          });

          final reopenedPreferences =
          await SharedPreferences.getInstance();

          final restoredDataSource =
          FavoritesLocalDataSource(
            preferences: reopenedPreferences,
          );

          final restoredRepository =
          FavoritesRepositoryImpl(
            localDataSource: restoredDataSource,
          );

          final items =
          await restoredRepository.getFavorites();

          expect(items.length, 1);
          expect(items.single.id, testFood.id);
          expect(items.single.type, testFood.type);
          expect(items.single.title, testFood.title);
          expect(items.single.calories, testFood.calories);

          expect(
            items.single.imageUrl,
            testFood.imageUrl,
          );
        });

    test('removed favorite stays removed after reload',
            () async {
          await repository.toggleFavorite(testFood);

          await repository.removeFavorite(
            id: testFood.id,
            type: testFood.type,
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

          final restoredDataSource =
          FavoritesLocalDataSource(
            preferences: reopenedPreferences,
          );

          final items =
          await restoredDataSource.getFavorites();

          expect(items, isEmpty);
        });

    test('missing storage loads default seed', () async {
      SharedPreferences.setMockInitialValues({});

      final freshPreferences =
      await SharedPreferences.getInstance();

      final freshDataSource =
      FavoritesLocalDataSource(
        preferences: freshPreferences,
      );

      final items =
      await freshDataSource.getFavorites();

      expect(items.length, 5);

      expect(
        items.any(
              (item) =>
          item.id == 'food_chicken_breast',
        ),
        isTrue,
      );
    });


    test(
      'corrupted JSON is rejected without overwriting storage',
          () async {
        const corruptedJson = 'invalid JSON';

        SharedPreferences.setMockInitialValues({
          storageKey: corruptedJson,
        });

        final corruptedPreferences =
        await SharedPreferences.getInstance();

        final restoredDataSource =
        FavoritesLocalDataSource(
          preferences: corruptedPreferences,
        );

        try {
          await expectLater(
            restoredDataSource.getFavorites(),
            throwsA(isA<FormatException>()),
          );

          expect(
            corruptedPreferences.getString(storageKey),
            corruptedJson,
          );

          await expectLater(
            restoredDataSource.toggleFavorite(testFood),
            throwsA(isA<FormatException>()),
          );

          expect(
            corruptedPreferences.getString(storageKey),
            corruptedJson,
          );
        } finally {
          await restoredDataSource.dispose();
        }
      },
    );

  });

  group('Favorites Live Updates', () {
    test('stream emits updated list after adding',
            () async {
          final update = repository.watchFavorites().first;

          await repository.toggleFavorite(testFood);

          final items = await update;

          expect(items.length, 1);
          expect(items.single.id, testFood.id);
        });

    test('stream emits updated list after removing',
            () async {
          await repository.toggleFavorite(testFood);

          final update = repository.watchFavorites().first;

          await repository.removeFavorite(
            id: testFood.id,
            type: testFood.type,
          );

          final items = await update;

          expect(items, isEmpty);
        });

    test('emitted favorite list is unmodifiable',
            () async {
          final update = repository.watchFavorites().first;

          await repository.toggleFavorite(testFood);

          final items = await update;

          expect(
                () => items.clear(),
            throwsUnsupportedError,
          );
        });
  });
}
