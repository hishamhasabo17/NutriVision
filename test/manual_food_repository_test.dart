
import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:nutrivision/features/food_analysis/data/datasources/manual_food_local_datasource.dart';
import 'package:nutrivision/features/food_analysis/data/repositories/manual_food_repository_impl.dart';

import 'package:nutrivision/features/food_analysis/domain/entities/food_item_entity.dart';
import 'package:nutrivision/features/food_analysis/domain/entities/manual_food_input.dart';

import 'package:nutrivision/features/food_analysis/domain/usecases/save_manual_food_usecase.dart';
import 'package:nutrivision/features/food_analysis/domain/usecases/get_manual_foods_usecase.dart';

// --------------------------------------------------
// Test helpers.
// --------------------------------------------------

ManualFoodInput createInput({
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
  );
}

// --------------------------------------------------
// Controlled datasource for session race tests.
// --------------------------------------------------

class DelayedManualFoodDataSource
    extends ManualFoodLocalDataSource {
  final Completer<void> readStarted =
  Completer<void>();

  final Completer<void> allowRead =
  Completer<void>();

  final Completer<void> writeStarted =
  Completer<void>();

  final Completer<void> allowWrite =
  Completer<void>();

  DelayedManualFoodDataSource({
    required super.preferences,
  });

  @override
  Future<List<FoodItemEntity>> getFoods({
    required String userId,
  }) async {
    if (!readStarted.isCompleted) {
      readStarted.complete();
    }

    await allowRead.future;

    return super.getFoods(
      userId: userId,
    );
  }

  @override
  Future<void> saveFood({
    required String userId,
    required FoodItemEntity food,
  }) async {
    if (!writeStarted.isCompleted) {
      writeStarted.complete();
    }

    await allowWrite.future;

    await super.saveFood(
      userId: userId,
      food: food,
    );
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late SharedPreferences preferences;

  late ManualFoodLocalDataSource dataSource;

  late ManualFoodRepositoryImpl repository;

  late String? currentUserId;

  late int nextId;

  const userA = 'manual_user_a';

  const userB = 'manual_user_b';

  setUp(() async {
    SharedPreferences.setMockInitialValues({});

    preferences =
    await SharedPreferences.getInstance();

    dataSource = ManualFoodLocalDataSource(
      preferences: preferences,
    );

    currentUserId = userA;

    nextId = 0;

    repository = ManualFoodRepositoryImpl(
      localDataSource: dataSource,

      currentUserId: () => currentUserId,

      idGenerator: () => 'manual_${++nextId}',
    );
  });

  // --------------------------------------------------
  // Food creation.
  // --------------------------------------------------

  group('Manual Food Repository Creation', () {
    test('creates manual food with generated ID',
            () async {
          final food = await repository.createFood(
            createInput(),
          );

          expect(food.id, 'manual_1');

          expect(
            food.source,
            FoodSource.manual,
          );

          expect(
            food.name,
            'Homemade sandwich',
          );
        });

    test('persists created food in local storage',
            () async {
          final food = await repository.createFood(
            createInput(),
          );

          final restored =
          await dataSource.getFoodById(
            userId: userA,
            id: food.id,
          );

          expect(restored, isNotNull);
          expect(restored!.id, food.id);
          expect(restored.name, food.name);
        });

    test('generates distinct IDs for identical names',
            () async {
          final first = await repository.createFood(
            createInput(),
          );

          final second = await repository.createFood(
            createInput(),
          );

          expect(first.id, isNot(second.id));

          final foods = await repository.getFoods();

          expect(foods, hasLength(2));
        });

    test('preserves original serving nutrition',
            () async {
          final food = await repository.createFood(
            createInput(),
          );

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

    test('preserves manual liquid identity',
            () async {
          final food = await repository.createFood(
            createInput(
              name: 'Homemade drink',
              servingAmount: 250,
              servingUnit: ServingUnit.milliliters,
              calories: 200,
            ),
          );

          expect(food.isLiquid, isTrue);

          expect(
            food.servingUnit,
            ServingUnit.milliliters,
          );

          expect(food.defaultServingAmount, 250);

          expect(
            food.exactCaloriesForGrams(250),
            closeTo(200, 0.000001),
          );

          expect(food.emoji, '🥤');
        });

    test('preserves Arabic food names',
            () async {
          final food = await repository.createFood(
            createInput(
              name: 'وجبة منزلية',
            ),
          );

          expect(food.name, 'وجبة منزلية');
        });

    test('rejects invalid input without saving',
            () async {
          await expectLater(
            repository.createFood(
              createInput(
                name: '',
              ),
            ),
            throwsArgumentError,
          );

          final foods = await repository.getFoods();

          expect(foods, isEmpty);
        });

    test('rejects unsupported serving amounts',
            () async {
          await expectLater(
            repository.createFood(
              createInput(
                servingAmount: 5,
              ),
            ),
            throwsArgumentError,
          );

          expect(
            await repository.getFoods(),
            isEmpty,
          );
        });

    test('rejects invalid generated manual IDs',
            () async {
          final invalidRepository =
          ManualFoodRepositoryImpl(
            localDataSource: dataSource,

            currentUserId: () => currentUserId,

            idGenerator: () => 'usda_12345',
          );

          await expectLater(
            invalidRepository.createFood(
              createInput(),
            ),
            throwsArgumentError,
          );

          expect(
            await repository.getFoods(),
            isEmpty,
          );
        });

    test('default generator creates unique manual IDs',
            () async {
          final defaultRepository =
          ManualFoodRepositoryImpl(
            localDataSource: dataSource,

            currentUserId: () => currentUserId,
          );

          final foods = await Future.wait([
            for (var i = 0; i < 10; i++)
              defaultRepository.createFood(
                createInput(
                  name: 'Food $i',
                ),
              ),
          ]);

          expect(
            foods.every(
                  (food) => food.id.startsWith('manual_'),
            ),
            isTrue,
          );

          expect(
            foods.map((food) => food.id).toSet(),
            hasLength(10),
          );
        });
  });

  // --------------------------------------------------
  // Retrieval and deletion.
  // --------------------------------------------------

  group('Manual Food Repository Retrieval', () {
    test('returns empty list for new user',
            () async {
          expect(
            await repository.getFoods(),
            isEmpty,
          );
        });

    test('retrieves saved manual foods',
            () async {
          await repository.createFood(
            createInput(),
          );

          await repository.createFood(
            createInput(
              name: 'Second food',
            ),
          );

          final foods = await repository.getFoods();

          expect(foods, hasLength(2));
        });

    test('retrieves food by manual ID',
            () async {
          final food = await repository.createFood(
            createInput(),
          );

          final restored =
          await repository.getFoodById(food.id);

          expect(restored, isNotNull);
          expect(restored!.id, food.id);
        });

    test('returns null for unknown manual ID',
            () async {
          expect(
            await repository.getFoodById(
              'manual_missing',
            ),
            isNull,
          );
        });

    test('does not resolve external USDA IDs',
            () async {
          expect(
            await repository.getFoodById(
              'usda_12345',
            ),
            isNull,
          );
        });

    test('does not resolve Open Food Facts IDs',
            () async {
          expect(
            await repository.getFoodById(
              'off_1234567890123',
            ),
            isNull,
          );
        });

    test('trims manual food ID before retrieval',
            () async {
          final food = await repository.createFood(
            createInput(),
          );

          final restored =
          await repository.getFoodById(
            '  ${food.id}  ',
          );

          expect(restored?.id, food.id);
        });

    test('deletes existing manual food',
            () async {
          final food = await repository.createFood(
            createInput(),
          );

          expect(
            await repository.deleteFood(food.id),
            isTrue,
          );

          expect(
            await repository.getFoodById(food.id),
            isNull,
          );
        });

    test('returns false when deleting missing food',
            () async {
          expect(
            await repository.deleteFood(
              'manual_missing',
            ),
            isFalse,
          );
        });

    test('does not delete external food IDs',
            () async {
          expect(
            await repository.deleteFood(
              'usda_12345',
            ),
            isFalse,
          );
        });
  });

  // --------------------------------------------------
  // Authentication requirements.
  // --------------------------------------------------

  group('Manual Food Authentication', () {
    test('rejects creation without signed-in user',
            () async {
          currentUserId = null;

          await expectLater(
            repository.createFood(
              createInput(),
            ),
            throwsStateError,
          );
        });

    test('rejects retrieval without signed-in user',
            () async {
          currentUserId = null;

          await expectLater(
            repository.getFoods(),
            throwsStateError,
          );
        });

    test('rejects ID lookup without signed-in user',
            () async {
          currentUserId = null;

          await expectLater(
            repository.getFoodById(
              'manual_1',
            ),
            throwsStateError,
          );
        });

    test('rejects deletion without signed-in user',
            () async {
          currentUserId = null;

          await expectLater(
            repository.deleteFood(
              'manual_1',
            ),
            throwsStateError,
          );
        });

    test('rejects blank authenticated user IDs',
            () async {
          currentUserId = '   ';

          await expectLater(
            repository.createFood(
              createInput(),
            ),
            throwsStateError,
          );
        });

    test('does not remove saved foods after logout',
            () async {
          final food = await repository.createFood(
            createInput(),
          );

          currentUserId = null;

          await expectLater(
            repository.getFoods(),
            throwsStateError,
          );

          currentUserId = userA;

          final restored =
          await repository.getFoodById(food.id);

          expect(restored?.id, food.id);
        });
  });

  // --------------------------------------------------
  // User account isolation.
  // --------------------------------------------------

  group('Manual Food Repository Account Isolation', () {
    test('does not expose previous account foods',
            () async {
          await repository.createFood(
            createInput(),
          );

          currentUserId = userB;

          expect(
            await repository.getFoods(),
            isEmpty,
          );
        });

    test('does not resolve another account food ID',
            () async {
          final food = await repository.createFood(
            createInput(),
          );

          currentUserId = userB;

          expect(
            await repository.getFoodById(food.id),
            isNull,
          );
        });

    test('does not delete another account food',
            () async {
          final food = await repository.createFood(
            createInput(),
          );

          currentUserId = userB;

          expect(
            await repository.deleteFood(food.id),
            isFalse,
          );

          currentUserId = userA;

          expect(
            await repository.getFoodById(food.id),
            isNotNull,
          );
        });

    test('stores newly created foods in active account',
            () async {
          final foodA = await repository.createFood(
            createInput(
              name: 'User A food',
            ),
          );

          currentUserId = userB;

          final foodB = await repository.createFood(
            createInput(
              name: 'User B food',
            ),
          );

          final foodsB = await repository.getFoods();

          expect(foodsB, hasLength(1));
          expect(foodsB.single.id, foodB.id);

          currentUserId = userA;

          final foodsA = await repository.getFoods();

          expect(foodsA, hasLength(1));
          expect(foodsA.single.id, foodA.id);
        });

    test('restores original account foods after switch',
            () async {
          await repository.createFood(
            createInput(
              name: 'Original account food',
            ),
          );

          currentUserId = userB;

          expect(
            await repository.getFoods(),
            isEmpty,
          );

          currentUserId = userA;

          final foods = await repository.getFoods();

          expect(
            foods.single.name,
            'Original account food',
          );
        });
  });

  // --------------------------------------------------
  // Session changes during asynchronous operations.
  // --------------------------------------------------

  group('Manual Food Session Race Protection', () {
    test('rejects read result after account switch',
            () async {
          await repository.createFood(
            createInput(),
          );

          final delayedDataSource =
          DelayedManualFoodDataSource(
            preferences: preferences,
          );

          final delayedRepository =
          ManualFoodRepositoryImpl(
            localDataSource: delayedDataSource,

            currentUserId: () => currentUserId,
          );

          final pendingRead =
          delayedRepository.getFoods();

          final assertion = expectLater(
            pendingRead,
            throwsStateError,
          );

          await delayedDataSource.readStarted.future;

          currentUserId = userB;

          delayedDataSource.allowRead.complete();

          await assertion;
        });

    test('rejects read result after logout',
            () async {
          await repository.createFood(
            createInput(),
          );

          final delayedDataSource =
          DelayedManualFoodDataSource(
            preferences: preferences,
          );

          final delayedRepository =
          ManualFoodRepositoryImpl(
            localDataSource: delayedDataSource,

            currentUserId: () => currentUserId,
          );

          final pendingRead =
          delayedRepository.getFoods();

          final assertion = expectLater(
            pendingRead,
            throwsStateError,
          );

          await delayedDataSource.readStarted.future;

          currentUserId = null;

          delayedDataSource.allowRead.complete();

          await assertion;
        });

    test('does not return saved food to changed session',
            () async {
          final delayedDataSource =
          DelayedManualFoodDataSource(
            preferences: preferences,
          );

          final delayedRepository =
          ManualFoodRepositoryImpl(
            localDataSource: delayedDataSource,

            currentUserId: () => currentUserId,

            idGenerator: () => 'manual_delayed',
          );

          final pendingWrite =
          delayedRepository.createFood(
            createInput(),
          );

          final assertion = expectLater(
            pendingWrite,
            throwsStateError,
          );

          await delayedDataSource.writeStarted.future;

          currentUserId = userB;

          delayedDataSource.allowWrite.complete();

          await assertion;

          // The completed write belongs to the account
          // captured when the operation began.

          final foodsB = await dataSource.getFoods(
            userId: userB,
          );

          expect(foodsB, isEmpty);

          final foodsA = await dataSource.getFoods(
            userId: userA,
          );

          expect(foodsA, hasLength(1));

          expect(
            foodsA.single.id,
            'manual_delayed',
          );
        });
  });

  // --------------------------------------------------
  // Manual food use cases.
  // --------------------------------------------------

  group('Manual Food Use Cases', () {
    test('save use case creates manual food',
            () async {
          final useCase = SaveManualFoodUseCase(
            repository,
          );

          final food = await useCase(
            createInput(),
          );

          expect(
            food.source,
            FoodSource.manual,
          );

          expect(food.id, 'manual_1');
        });

    test('save use case rejects invalid nutrition',
            () async {
          final useCase = SaveManualFoodUseCase(
            repository,
          );

          await expectLater(
            useCase(
              createInput(
                calories: -100,
              ),
            ),
            throwsArgumentError,
          );

          expect(
            await repository.getFoods(),
            isEmpty,
          );
        });

    test('get use case returns saved foods',
            () async {
          final saveUseCase = SaveManualFoodUseCase(
            repository,
          );

          final getUseCase = GetManualFoodsUseCase(
            repository,
          );

          final food = await saveUseCase(
            createInput(),
          );

          final foods = await getUseCase();

          expect(foods, hasLength(1));

          expect(foods.single.id, food.id);
        });

    test('get use case respects active account',
            () async {
          final saveUseCase = SaveManualFoodUseCase(
            repository,
          );

          final getUseCase = GetManualFoodsUseCase(
            repository,
          );

          await saveUseCase(
            createInput(),
          );

          currentUserId = userB;

          expect(
            await getUseCase(),
            isEmpty,
          );
        });

    test('save use case requires authentication',
            () async {
          final useCase = SaveManualFoodUseCase(
            repository,
          );

          currentUserId = null;

          await expectLater(
            useCase(
              createInput(),
            ),
            throwsStateError,
          );
        });
  });
}
