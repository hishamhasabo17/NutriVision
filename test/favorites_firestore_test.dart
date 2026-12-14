import 'dart:convert';

import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:firebase_auth_mocks/firebase_auth_mocks.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'dart:async';
import 'package:nutrivision/features/favorites/data/datasources/favorites_local_datasource.dart';
import 'package:nutrivision/features/favorites/data/datasources/favorites_remote_datasource.dart';
import 'package:nutrivision/features/favorites/data/repositories/favorites_repository_impl.dart';
import 'package:nutrivision/features/favorites/domain/entities/favorite_item_entity.dart';
import 'package:nutrivision/core/services/auth_session_service.dart';
import 'package:nutrivision/features/recommendations/domain/entities/recipe_entity.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const userA = 'test_user_a';
  const userB = 'test_user_b';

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


  const testRecipeSnapshot = RecipeEntity(
    id: 'test_recipe',
    title: 'Chicken Salad',
    description: 'A healthy grilled chicken salad.',
    emoji: '🥗',
    isAiGenerated: false,
    rating: 4.5,
    calories: 350,
    proteinGrams: 30,
    carbsGrams: 35,
    fatGrams: 10,
    prepTimeLabel: '20 min',
    difficulty: 'Easy',
    ingredients: [
      'Grilled chicken breast',
      'Lettuce',
      'Tomatoes',
      'Cucumber',
      'Olive oil',
    ],
    steps: [
      'Grill the chicken breast.',
      'Wash and chop the vegetables.',
      'Combine the chicken and vegetables.',
      'Add olive oil and serve.',
    ],
  );

  const testRecipe = FavoriteItemEntity(
    id: 'test_recipe',
    type: FavoriteType.recipe,
    title: 'Chicken Salad',
    subtitle: '350 kcal · 30g protein',
    emoji: '🥗',
    calories: 350,
    proteinGrams: 30,
    recipeSnapshot: testRecipeSnapshot,
  );


  late FakeFirebaseFirestore firestore;
  late FavoritesRemoteDataSource remoteDataSource;
  late FavoritesLocalDataSource localDataSource;
  late MockFirebaseAuth auth;
  late FavoritesRepositoryImpl repository;

  setUp(() async {
    SharedPreferences.setMockInitialValues({
      'nutrivision_favorites_v1': '[]',
    });

    final preferences =
    await SharedPreferences.getInstance();

    firestore = FakeFirebaseFirestore();

    auth = MockFirebaseAuth(
      signedIn: true,
      mockUser: MockUser(
        uid: userA,
        email: 'usera@example.com',
      ),
    );

    remoteDataSource = FavoritesRemoteDataSource(
      firestore: firestore,
    );

    localDataSource = FavoritesLocalDataSource(
      preferences: preferences,
    );

    repository = FavoritesRepositoryImpl(
      localDataSource: localDataSource,
      remoteDataSource: remoteDataSource,
      firebaseAuth: auth,
    );
  });


  group('Account Switching and Stream Lifecycle', () {
    test('sign out does not delete cloud favorites',
            () async {
          await repository.toggleFavorite(testFood);

          await auth.signOut();

          expect(
            await repository.getFavorites(),
            isEmpty,
          );

          final storedItems =
          await remoteDataSource.getFavorites(
            uid: userA,
          );

          expect(storedItems, contains(testFood));
        });

    test('signed-out write cannot modify stored favorites',
            () async {
          await repository.toggleFavorite(testFood);

          await auth.signOut();

          await expectLater(
            repository.toggleFavorite(testFood),
            throwsA(isA<AuthSessionRequiredException>()),
          );

          final storedItems =
          await remoteDataSource.getFavorites(
            uid: userA,
          );

          expect(storedItems.length, 1);
          expect(storedItems.single.id, testFood.id);
        });


    test(
      'new stream restores favorites after signing in again',
          () async {
        await repository.toggleFavorite(testFood);

        const timeout = Duration(seconds: 5);

        final iterator =
        StreamIterator<List<FavoriteItemEntity>>(
          repository.watchFavorites(),
        );

        try {
          bool foundFavorite = false;

          while (await iterator.moveNext().timeout(timeout)) {
            if (iterator.current.contains(testFood)) {
              foundFavorite = true;
              break;
            }
          }

          expect(foundFavorite, isTrue);

          await auth.signOut();

          await expectLater(
            iterator.moveNext().timeout(timeout),
            throwsA(isA<AuthSessionChangedException>()),
          );

          expect(
            await iterator.moveNext().timeout(timeout),
            isFalse,
          );

          await auth.signInWithEmailAndPassword(
            email: 'usera@example.com',
            password: 'test-password',
          );

          expect(auth.currentUser?.uid, userA);

          final restoredItems = await repository
              .watchFavorites()
              .firstWhere(
                (items) => items.contains(testFood),
          )
              .timeout(timeout);

          expect(restoredItems.length, 1);
          expect(restoredItems.single.id, testFood.id);
        } finally {
          await iterator.cancel();
        }
      },
    );


    test('cancelled stream stops receiving updates',
            () async {
          final updates = <List<FavoriteItemEntity>>[];

          final subscription =
          repository.watchFavorites().listen(
            updates.add,
          );

          await repository.toggleFavorite(testFood);

          await subscription.cancel();

          final countAfterCancel = updates.length;

          await repository.toggleFavorite(testRecipe);

          await auth.signOut();

          await Future<void>.delayed(
            Duration.zero,
          );

          expect(updates.length, countAfterCancel);
        });
  });


  group('Favorites Remote Data Source', () {
    test('new user starts with empty favorites', () async {
      final items = await remoteDataSource.getFavorites(
        uid: userA,
      );

      expect(items, isEmpty);
    });

    test('adds favorite to correct Firestore path',
            () async {
          final added =
          await remoteDataSource.toggleFavorite(
            uid: userA,
            item: testFood,
          );

          expect(added, isTrue);

          final documents = await firestore
              .collection('users')
              .doc(userA)
              .collection('favorites')
              .get();

          expect(documents.docs.length, 1);

          final data = documents.docs.single.data();

          expect(data['id'], testFood.id);
          expect(data['type'], 'food');
          expect(data['title'], testFood.title);
          expect(data['calories'], testFood.calories);
          expect(data['proteinGrams'], testFood.proteinGrams);
          expect(data['imageUrl'], testFood.imageUrl);
          expect(data['schemaVersion'], 1);
          expect(data['createdAt'], isNotNull);
          expect(data['updatedAt'], isNotNull);
        });

    test('uses encoded type-specific document ID',
            () async {
          await remoteDataSource.toggleFavorite(
            uid: userA,
            item: testFood,
          );

          final encodedId = base64Url
              .encode(utf8.encode(testFood.id))
              .replaceAll('=', '');

          final document = await firestore
              .collection('users')
              .doc(userA)
              .collection('favorites')
              .doc('food_$encodedId')
              .get();

          expect(document.exists, isTrue);
        });

    test('restores favorite fields from Firestore',
            () async {
          await remoteDataSource.toggleFavorite(
            uid: userA,
            item: testFood,
          );

          final items = await remoteDataSource.getFavorites(
            uid: userA,
          );

          expect(items.length, 1);
          expect(items.single.id, testFood.id);
          expect(items.single.title, testFood.title);
          expect(items.single.subtitle, testFood.subtitle);
          expect(items.single.calories, testFood.calories);
          expect(
            items.single.proteinGrams,
            testFood.proteinGrams,
          );
          expect(items.single.imageUrl, testFood.imageUrl);
        });

    test('toggle removes existing favorite', () async {
      await remoteDataSource.toggleFavorite(
        uid: userA,
        item: testFood,
      );

      final removed =
      await remoteDataSource.toggleFavorite(
        uid: userA,
        item: testFood,
      );

      expect(removed, isFalse);

      final items = await remoteDataSource.getFavorites(
        uid: userA,
      );

      expect(items, isEmpty);
    });

    test('isFavorite reflects document existence',
            () async {
          expect(
            await remoteDataSource.isFavorite(
              uid: userA,
              id: testFood.id,
              type: testFood.type,
            ),
            isFalse,
          );

          await remoteDataSource.toggleFavorite(
            uid: userA,
            item: testFood,
          );

          expect(
            await remoteDataSource.isFavorite(
              uid: userA,
              id: testFood.id,
              type: testFood.type,
            ),
            isTrue,
          );
        });

    test('removeFavorite removes only selected item',
            () async {
          await remoteDataSource.toggleFavorite(
            uid: userA,
            item: testFood,
          );

          await remoteDataSource.toggleFavorite(
            uid: userA,
            item: testRecipe,
          );

          await remoteDataSource.removeFavorite(
            uid: userA,
            id: testFood.id,
            type: testFood.type,
          );

          final items = await remoteDataSource.getFavorites(
            uid: userA,
          );

          expect(items.length, 1);
          expect(items.single.id, testRecipe.id);
        });

    test('same ID with different types stays separate',
            () async {
          const meal = FavoriteItemEntity(
            id: 'off_3017620422003',
            type: FavoriteType.meal,
            title: 'Test Meal',
            subtitle: '500 kcal',
            emoji: '🍽',
            calories: 500,
            proteinGrams: 25,
          );

          await remoteDataSource.toggleFavorite(
            uid: userA,
            item: testFood,
          );

          await remoteDataSource.toggleFavorite(
            uid: userA,
            item: meal,
          );

          final items = await remoteDataSource.getFavorites(
            uid: userA,
          );

          expect(items.length, 2);

          expect(
            items.map((item) => item.type),
            containsAll([
              FavoriteType.food,
              FavoriteType.meal,
            ]),
          );
        });

    test('separates favorites by user UID', () async {
      await remoteDataSource.toggleFavorite(
        uid: userA,
        item: testFood,
      );

      await remoteDataSource.toggleFavorite(
        uid: userB,
        item: testRecipe,
      );

      final itemsA = await remoteDataSource.getFavorites(
        uid: userA,
      );

      final itemsB = await remoteDataSource.getFavorites(
        uid: userB,
      );

      expect(itemsA.length, 1);
      expect(itemsA.single.id, testFood.id);

      expect(itemsB.length, 1);
      expect(itemsB.single.id, testRecipe.id);
    });

    test('watchFavorites emits newly added favorite',
            () async {
          final update = remoteDataSource
              .watchFavorites(uid: userA)
              .firstWhere((items) => items.isNotEmpty)
              .timeout(const Duration(seconds: 5));

          final verification = expectLater(
            update,
            completion(contains(testFood)),
          );

          await remoteDataSource.toggleFavorite(
            uid: userA,
            item: testFood,
          );

          await verification;
        });
  });

  group('Authenticated Favorites Repository', () {
    test('reads favorites for authenticated user',
            () async {
          await remoteDataSource.toggleFavorite(
            uid: userA,
            item: testFood,
          );

          await remoteDataSource.toggleFavorite(
            uid: userB,
            item: testRecipe,
          );

          final items = await repository.getFavorites();

          expect(items.length, 1);
          expect(items.single.id, testFood.id);
        });

    test('writes favorite using current authenticated UID',
            () async {
          final result = await repository.toggleFavorite(
            testFood,
          );

          expect(result, isTrue);

          expect(
            await remoteDataSource.isFavorite(
              uid: userA,
              id: testFood.id,
              type: testFood.type,
            ),
            isTrue,
          );

          expect(
            await remoteDataSource.isFavorite(
              uid: userB,
              id: testFood.id,
              type: testFood.type,
            ),
            isFalse,
          );
        });


    test(
      'signed-out user receives empty favorites',
          () async {
        await repository.toggleFavorite(testFood);

        await auth.signOut();

        final items = await repository.getFavorites();

        expect(items, isEmpty);

        await expectLater(
          repository.isFavorite(
            id: testFood.id,
            type: testFood.type,
          ),
          throwsA(isA<AuthSessionRequiredException>()),
        );

        final storedItems =
        await remoteDataSource.getFavorites(
          uid: userA,
        );

        expect(storedItems, contains(testFood));
      },
    );


    test('signed-out user cannot toggle favorites',
            () async {
          await auth.signOut();

          await expectLater(
            repository.toggleFavorite(testFood),
            throwsA(isA<AuthSessionRequiredException>()),
          );
        });

    test('signed-out user cannot remove favorites',
            () async {
          await auth.signOut();

          await expectLater(
            repository.removeFavorite(
              id: testFood.id,
              type: testFood.type,
            ),
            throwsA(isA<AuthSessionRequiredException>()),
          );
        });

    test('does not fall back to local account data',
            () async {
          await localDataSource.toggleFavorite(testFood);

          await auth.signOut();

          expect(
            await repository.getFavorites(),
            isEmpty,
          );

          expect(
            await localDataSource.getFavorites(),
            contains(testFood),
          );
        });

    test('separate authenticated repositories isolate users',
            () async {
          final secondAuth = MockFirebaseAuth(
            signedIn: true,
            mockUser: MockUser(
              uid: userB,
              email: 'userb@example.com',
            ),
          );

          final secondRepository = FavoritesRepositoryImpl(
            localDataSource: localDataSource,
            remoteDataSource: remoteDataSource,
            firebaseAuth: secondAuth,
          );

          await repository.toggleFavorite(testFood);
          await secondRepository.toggleFavorite(testRecipe);

          final itemsA = await repository.getFavorites();
          final itemsB = await secondRepository.getFavorites();

          expect(itemsA.length, 1);
          expect(itemsA.single.id, testFood.id);

          expect(itemsB.length, 1);
          expect(itemsB.single.id, testRecipe.id);
        });


    test(
      'signing out invalidates the live favorites stream',
          () async {
        await repository.toggleFavorite(testFood);

        const timeout = Duration(seconds: 5);

        final iterator =
        StreamIterator<List<FavoriteItemEntity>>(
          repository.watchFavorites(),
        );

        try {
          bool foundFavorite = false;

          while (await iterator.moveNext().timeout(timeout)) {
            if (iterator.current.contains(testFood)) {
              foundFavorite = true;
              break;
            }
          }

          expect(foundFavorite, isTrue);

          await auth.signOut();

          await expectLater(
            iterator.moveNext().timeout(timeout),
            throwsA(isA<AuthSessionChangedException>()),
          );

          expect(
            await iterator.moveNext().timeout(timeout),
            isFalse,
          );

          expect(
            await repository.getFavorites(),
            isEmpty,
          );

          final storedItems =
          await remoteDataSource.getFavorites(
            uid: userA,
          );

          expect(storedItems, contains(testFood));
        } finally {
          await iterator.cancel();
        }
      },
    );


    test('signing in again restores account favorites',
            () async {
          await repository.toggleFavorite(testFood);

          await auth.signOut();

          expect(await repository.getFavorites(), isEmpty);

          await auth.signInWithEmailAndPassword(
            email: 'usera@example.com',
            password: 'test-password',
          );

          expect(auth.currentUser?.uid, userA);

          final items = await repository.getFavorites();

          expect(items.length, 1);
          expect(items.single.id, testFood.id);
        });

    test('mock mode continues using local storage',
            () async {
          final localRepository = FavoritesRepositoryImpl(
            localDataSource: localDataSource,
          );

          await localRepository.toggleFavorite(testFood);

          final localItems =
          await localRepository.getFavorites();

          final remoteItems =
          await repository.getFavorites();

          expect(localItems, contains(testFood));
          expect(remoteItems, isEmpty);
        });
  });
}
