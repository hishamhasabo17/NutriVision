
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:nutrivision/features/food_analysis/data/datasources/manual_food_local_datasource.dart';
import 'package:nutrivision/features/food_analysis/domain/entities/manual_food_input.dart';
import 'package:nutrivision/features/food_analysis/domain/entities/food_item_entity.dart';

FoodItemEntity createFood({
  String id = 'manual_test_food',
  String name = 'Homemade sandwich',
  double servingAmount = 150,
  ServingUnit servingUnit = ServingUnit.grams,
  double calories = 350,
  double protein = 25,
  double carbs = 40,
  double fat = 10,
  double? fiber,
  double? sugar,
}) {
  return ManualFoodInput(
    name: name,
    servingAmount: servingAmount,
    servingUnit: servingUnit,
    calories: calories,
    protein: protein,
    carbs: carbs,
    fat: fat,
    fiber: fiber,
    sugar: sugar,
  ).toEntity(id: id);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late SharedPreferences preferences;

  late ManualFoodLocalDataSource dataSource;

  const userA = 'manual_user_a';

  const userB = 'manual_user_b';

  setUp(() async {
    SharedPreferences.setMockInitialValues({});

    preferences =
    await SharedPreferences.getInstance();

    dataSource = ManualFoodLocalDataSource(
      preferences: preferences,
    );
  });

  // --------------------------------------------------
  // Basic storage operations.
  // --------------------------------------------------

  group('Manual Food Local Storage', () {
    test('returns empty list for a new user', () async {
      final foods = await dataSource.getFoods(
        userId: userA,
      );

      expect(foods, isEmpty);
    });

    test('saves and retrieves manual food', () async {
      final food = createFood();

      await dataSource.saveFood(
        userId: userA,
        food: food,
      );

      final foods = await dataSource.getFoods(
        userId: userA,
      );

      expect(foods, hasLength(1));
      expect(foods.first.id, food.id);
      expect(foods.first.name, food.name);
      expect(foods.first.source, FoodSource.manual);
    });

    test('retrieves food using its exact ID', () async {
      final food = createFood();

      await dataSource.saveFood(
        userId: userA,
        food: food,
      );

      final restored = await dataSource.getFoodById(
        userId: userA,
        id: food.id,
      );

      expect(restored, isNotNull);
      expect(restored!.id, food.id);
    });

    test('returns null for an unknown food ID', () async {
      final food = await dataSource.getFoodById(
        userId: userA,
        id: 'manual_missing',
      );

      expect(food, isNull);
    });

    test('updates existing food without duplication',
            () async {
          await dataSource.saveFood(
            userId: userA,
            food: createFood(),
          );

          await dataSource.saveFood(
            userId: userA,
            food: createFood(
              name: 'Updated sandwich',
              calories: 450,
            ),
          );

          final foods = await dataSource.getFoods(
            userId: userA,
          );

          expect(foods, hasLength(1));

          expect(
            foods.first.name,
            'Updated sandwich',
          );

          expect(
            foods.first.exactCaloriesForGrams(150),
            closeTo(450, 0.000001),
          );
        });

    test('keeps different food IDs separate', () async {
      await dataSource.saveFood(
        userId: userA,
        food: createFood(
          id: 'manual_first',
        ),
      );

      await dataSource.saveFood(
        userId: userA,
        food: createFood(
          id: 'manual_second',
        ),
      );

      final foods = await dataSource.getFoods(
        userId: userA,
      );

      expect(foods, hasLength(2));

      expect(
        foods.map((food) => food.id),
        unorderedEquals([
          'manual_first',
          'manual_second',
        ]),
      );
    });

    test('returns an unmodifiable food list', () async {
      await dataSource.saveFood(
        userId: userA,
        food: createFood(),
      );

      final foods = await dataSource.getFoods(
        userId: userA,
      );

      expect(
            () => foods.clear(),
        throwsUnsupportedError,
      );
    });
  });

  // --------------------------------------------------
  // Persistence and nutrition integrity.
  // --------------------------------------------------

  group('Manual Food Persistence', () {
    test('preserves foods after datasource recreation',
            () async {
          final food = createFood();

          await dataSource.saveFood(
            userId: userA,
            food: food,
          );

          final recreatedDataSource =
          ManualFoodLocalDataSource(
            preferences: preferences,
          );

          final restored =
          await recreatedDataSource.getFoodById(
            userId: userA,
            id: food.id,
          );

          expect(restored, isNotNull);
          expect(restored!.id, food.id);
          expect(restored.name, food.name);
          expect(restored.source, FoodSource.manual);
        });

    test('preserves exact nutritional values',
            () async {
          await dataSource.saveFood(
            userId: userA,
            food: createFood(),
          );

          final foods = await dataSource.getFoods(
            userId: userA,
          );

          final food = foods.single;

          expect(
            food.exactCaloriesForGrams(150),
            closeTo(350, 0.000001),
          );

          expect(
            food.exactProteinForGrams(150),
            closeTo(25, 0.000001),
          );

          expect(
            food.exactCarbsForGrams(150),
            closeTo(40, 0.000001),
          );

          expect(
            food.exactFatForGrams(150),
            closeTo(10, 0.000001),
          );
        });

    test('preserves decimal serving amounts',
            () async {
          await dataSource.saveFood(
            userId: userA,
            food: createFood(
              servingAmount: 125.75,
            ),
          );

          final foods = await dataSource.getFoods(
            userId: userA,
          );

          expect(
            foods.single.defaultServingAmount,
            125.75,
          );

          expect(
            foods.single.detailServingAmount,
            125.75,
          );
        });

    test('preserves liquid serving units', () async {
      await dataSource.saveFood(
        userId: userA,
        food: createFood(
          id: 'manual_drink',
          name: 'Homemade drink',
          servingAmount: 250,
          servingUnit: ServingUnit.milliliters,
        ),
      );

      final foods = await dataSource.getFoods(
        userId: userA,
      );

      final food = foods.single;

      expect(
        food.servingUnit,
        ServingUnit.milliliters,
      );

      expect(food.isLiquid, isTrue);
      expect(food.servingUnitSymbol, 'ml');
      expect(food.defaultServingAmount, 250);
    });

    test('preserves missing optional nutrients',
            () async {
          await dataSource.saveFood(
            userId: userA,
            food: createFood(
              fiber: null,
              sugar: null,
            ),
          );

          final foods = await dataSource.getFoods(
            userId: userA,
          );

          expect(foods.single.hasFiberData, isFalse);
          expect(foods.single.hasSugarData, isFalse);
        });

    test('preserves explicit zero optional nutrients',
            () async {
          await dataSource.saveFood(
            userId: userA,
            food: createFood(
              fiber: 0,
              sugar: 0,
            ),
          );

          final foods = await dataSource.getFoods(
            userId: userA,
          );

          final food = foods.single;

          expect(food.hasFiberData, isTrue);
          expect(food.hasSugarData, isTrue);

          expect(food.fiberPer100g, 0);
          expect(food.sugarPer100g, 0);
        });

    test('preserves Arabic food names', () async {
      const name = 'ساندوتش دجاج منزلي';

      await dataSource.saveFood(
        userId: userA,
        food: createFood(
          name: name,
        ),
      );

      final foods = await dataSource.getFoods(
        userId: userA,
      );

      expect(foods.single.name, name);
    });
  });

  // --------------------------------------------------
  // User account isolation.
  // --------------------------------------------------

  group('Manual Food User Isolation', () {
    test('does not expose another user food list',
            () async {
          await dataSource.saveFood(
            userId: userA,
            food: createFood(),
          );

          final foods = await dataSource.getFoods(
            userId: userB,
          );

          expect(foods, isEmpty);
        });

    test('does not expose another user food by ID',
            () async {
          final food = createFood();

          await dataSource.saveFood(
            userId: userA,
            food: food,
          );

          final restored =
          await dataSource.getFoodById(
            userId: userB,
            id: food.id,
          );

          expect(restored, isNull);
        });

    test('isolates identical food IDs between users',
            () async {
          await dataSource.saveFood(
            userId: userA,
            food: createFood(
              name: 'User A food',
            ),
          );

          await dataSource.saveFood(
            userId: userB,
            food: createFood(
              name: 'User B food',
            ),
          );

          final foodsA = await dataSource.getFoods(
            userId: userA,
          );

          final foodsB = await dataSource.getFoods(
            userId: userB,
          );

          expect(foodsA.single.name, 'User A food');
          expect(foodsB.single.name, 'User B food');
        });

    test('deleting another user food has no effect',
            () async {
          final food = createFood();

          await dataSource.saveFood(
            userId: userA,
            food: food,
          );

          final deleted = await dataSource.deleteFood(
            userId: userB,
            id: food.id,
          );

          expect(deleted, isFalse);

          final restored =
          await dataSource.getFoodById(
            userId: userA,
            id: food.id,
          );

          expect(restored, isNotNull);
        });

    test('generates different storage keys per user',
            () {
          final keyA =
          ManualFoodLocalDataSource.storageKeyForUser(
            userA,
          );

          final keyB =
          ManualFoodLocalDataSource.storageKeyForUser(
            userB,
          );

          expect(keyA, isNot(keyB));
        });

    test('rejects empty user IDs', () {
      expect(
            () => ManualFoodLocalDataSource
            .storageKeyForUser('   '),
        throwsArgumentError,
      );
    });
  });

  // --------------------------------------------------
  // Deletion.
  // --------------------------------------------------

  group('Manual Food Deletion', () {
    test('deletes an existing food', () async {
      final food = createFood();

      await dataSource.saveFood(
        userId: userA,
        food: food,
      );

      final deleted = await dataSource.deleteFood(
        userId: userA,
        id: food.id,
      );

      expect(deleted, isTrue);

      final foods = await dataSource.getFoods(
        userId: userA,
      );

      expect(foods, isEmpty);
    });

    test('returns false for missing food deletion',
            () async {
          final deleted = await dataSource.deleteFood(
            userId: userA,
            id: 'manual_missing',
          );

          expect(deleted, isFalse);
        });

    test('deletion persists after datasource recreation',
            () async {
          final food = createFood();

          await dataSource.saveFood(
            userId: userA,
            food: food,
          );

          await dataSource.deleteFood(
            userId: userA,
            id: food.id,
          );

          final recreatedDataSource =
          ManualFoodLocalDataSource(
            preferences: preferences,
          );

          final foods =
          await recreatedDataSource.getFoods(
            userId: userA,
          );

          expect(foods, isEmpty);
        });
  });

  // --------------------------------------------------
  // Concurrent storage operations.
  // --------------------------------------------------

  group('Manual Food Concurrent Operations', () {
    test('concurrent saves do not lose foods',
            () async {
          await Future.wait([
            for (var i = 0; i < 20; i++)
              dataSource.saveFood(
                userId: userA,
                food: createFood(
                  id: 'manual_concurrent_$i',
                  name: 'Food $i',
                ),
              ),
          ]);

          final foods = await dataSource.getFoods(
            userId: userA,
          );

          expect(foods, hasLength(20));

          expect(
            foods.map((food) => food.id).toSet(),
            hasLength(20),
          );
        });

    test('serializes save and delete operations',
            () async {
          final food = createFood();

          final save = dataSource.saveFood(
            userId: userA,
            food: food,
          );

          final deletion = dataSource.deleteFood(
            userId: userA,
            id: food.id,
          );

          await save;

          expect(await deletion, isTrue);

          final foods = await dataSource.getFoods(
            userId: userA,
          );

          expect(foods, isEmpty);
        });

    test('isolates concurrent saves across users',
            () async {
          await Future.wait([
            dataSource.saveFood(
              userId: userA,
              food: createFood(
                name: 'User A food',
              ),
            ),
            dataSource.saveFood(
              userId: userB,
              food: createFood(
                name: 'User B food',
              ),
            ),
          ]);

          final foodsA = await dataSource.getFoods(
            userId: userA,
          );

          final foodsB = await dataSource.getFoods(
            userId: userB,
          );

          expect(foodsA.single.name, 'User A food');
          expect(foodsB.single.name, 'User B food');
        });
  });

  // --------------------------------------------------
  // Corruption and recovery.
  // --------------------------------------------------

  group('Manual Food Storage Integrity', () {
    test('rejects malformed stored JSON', () async {
      final key =
      ManualFoodLocalDataSource.storageKeyForUser(
        userA,
      );

      await preferences.setString(
        key,
        '{invalid_json',
      );

      await expectLater(
        dataSource.getFoods(
          userId: userA,
        ),
        throwsFormatException,
      );
    });

    test('rejects unsupported storage schema',
            () async {
          final key =
          ManualFoodLocalDataSource.storageKeyForUser(
            userA,
          );

          await preferences.setString(
            key,
            jsonEncode({
              'schemaVersion': 999,
              'foods': [],
            }),
          );

          await expectLater(
            dataSource.getFoods(
              userId: userA,
            ),
            throwsFormatException,
          );
        });

    test('does not silently overwrite corrupted storage',
            () async {
          final key =
          ManualFoodLocalDataSource.storageKeyForUser(
            userA,
          );

          const corrupted = '{invalid_json';

          await preferences.setString(
            key,
            corrupted,
          );

          await expectLater(
            dataSource.saveFood(
              userId: userA,
              food: createFood(),
            ),
            throwsFormatException,
          );

          await preferences.reload();

          expect(
            preferences.getString(key),
            corrupted,
          );
        });

    test('continues processing after failed operation',
            () async {
          final key =
          ManualFoodLocalDataSource.storageKeyForUser(
            userA,
          );

          await preferences.setString(
            key,
            '{invalid_json',
          );

          await expectLater(
            dataSource.getFoods(
              userId: userA,
            ),
            throwsFormatException,
          );

          // Simulate explicit storage recovery.

          await preferences.remove(key);

          await dataSource.saveFood(
            userId: userA,
            food: createFood(),
          );

          final foods = await dataSource.getFoods(
            userId: userA,
          );

          expect(foods, hasLength(1));
        });
  });
}

