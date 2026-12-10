
import 'dart:async';

import 'package:flutter_test/flutter_test.dart';

import 'package:nutrivision/features/food_analysis/domain/entities/food_item_entity.dart';
import 'package:nutrivision/features/food_analysis/domain/entities/manual_food_input.dart';

import 'package:nutrivision/features/food_analysis/domain/repositories/manual_food_repository.dart';

import 'package:nutrivision/features/food_analysis/domain/usecases/save_manual_food_usecase.dart';

import 'package:nutrivision/features/food_analysis/presentation/cubit/manual_food_cubit.dart';
import 'package:nutrivision/features/food_analysis/presentation/cubit/manual_food_state.dart';

// --------------------------------------------------
// Test input helper.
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
// Controlled repository.
// No Firebase or additional dependencies required.
// --------------------------------------------------

class FakeManualFoodRepository
    implements ManualFoodRepository {
  final List<FoodItemEntity> savedFoods = [];

  int createCalls = 0;

  bool shouldFail = false;

  ManualFoodInput? lastInput;

  Completer<void>? saveCompleter;

  @override
  Future<FoodItemEntity> createFood(
      ManualFoodInput input,
      ) async {
    createCalls++;

    lastInput = input;

    final pending = saveCompleter;

    if (pending != null) {
      await pending.future;
    }

    if (shouldFail) {
      throw StateError(
        'Simulated manual food save failure.',
      );
    }

    final food = input.toEntity(
      id: 'manual_test_$createCalls',
    );

    savedFoods.add(food);

    return food;
  }

  @override
  Future<List<FoodItemEntity>> getFoods() async {
    return List<FoodItemEntity>.unmodifiable(
      savedFoods,
    );
  }

  @override
  Future<FoodItemEntity?> getFoodById(
      String id,
      ) async {
    for (final food in savedFoods) {
      if (food.id == id) {
        return food;
      }
    }

    return null;
  }

  @override
  Future<bool> deleteFood(String id) async {
    final previousLength = savedFoods.length;

    savedFoods.removeWhere(
          (food) => food.id == id,
    );

    return savedFoods.length != previousLength;
  }
}

void main() {
  late FakeManualFoodRepository repository;

  late ManualFoodCubit cubit;

  setUp(() {
    repository = FakeManualFoodRepository();

    cubit = ManualFoodCubit(
      saveManualFoodUseCase:
      SaveManualFoodUseCase(repository),
    );
  });

  tearDown(() async {
    if (!cubit.isClosed) {
      await cubit.close();
    }
  });

  // --------------------------------------------------
  // Initial state.
  // --------------------------------------------------

  group('Manual Food Cubit Initial State', () {
    test('starts with initial status', () {
      expect(
        cubit.state.status,
        ManualFoodStatus.initial,
      );
    });

    test('starts without saved food', () {
      expect(cubit.state.food, isNull);
    });

    test('starts without validation errors', () {
      expect(
        cubit.state.validationErrors,
        isEmpty,
      );
    });

    test('starts without error message', () {
      expect(
        cubit.state.errorMessage,
        isNull,
      );
    });

    test('allows initial submission', () {
      expect(cubit.state.canSubmit, isTrue);
      expect(cubit.state.isSaving, isFalse);
    });
  });

  // --------------------------------------------------
  // Input validation.
  // --------------------------------------------------

  group('Manual Food Cubit Validation', () {
    test('rejects empty food name', () async {
      await cubit.saveFood(
        createInput(name: ''),
      );

      expect(
        cubit.state.status,
        ManualFoodStatus.invalidInput,
      );

      expect(
        cubit.state.validationErrors,
        contains(
          ManualFoodValidationError.invalidName,
        ),
      );

      expect(repository.createCalls, 0);
    });

    test('rejects invalid serving size', () async {
      await cubit.saveFood(
        createInput(servingAmount: 5),
      );

      expect(
        cubit.state.status,
        ManualFoodStatus.invalidInput,
      );

      expect(
        cubit.state.validationErrors,
        contains(
          ManualFoodValidationError
              .invalidServingAmount,
        ),
      );

      expect(repository.createCalls, 0);
    });

    test('rejects invalid serving precision', () async {
      await cubit.saveFood(
        createInput(servingAmount: 125.755),
      );

      expect(
        cubit.state.validationErrors,
        contains(
          ManualFoodValidationError
              .invalidServingAmount,
        ),
      );

      expect(repository.createCalls, 0);
    });

    test('rejects negative calories', () async {
      await cubit.saveFood(
        createInput(calories: -100),
      );

      expect(
        cubit.state.validationErrors,
        contains(
          ManualFoodValidationError.invalidCalories,
        ),
      );

      expect(repository.createCalls, 0);
    });

    test('rejects negative protein', () async {
      await cubit.saveFood(
        createInput(protein: -10),
      );

      expect(
        cubit.state.validationErrors,
        contains(
          ManualFoodValidationError.invalidProtein,
        ),
      );

      expect(repository.createCalls, 0);
    });

    test('rejects negative optional nutrition',
            () async {
          await cubit.saveFood(
            createInput(
              fiber: -1,
              sugar: -2,
            ),
          );

          expect(
            cubit.state.validationErrors,
            containsAll([
              ManualFoodValidationError.invalidFiber,
              ManualFoodValidationError.invalidSugar,
            ]),
          );

          expect(repository.createCalls, 0);
        });

    test('reports multiple validation errors',
            () async {
          await cubit.saveFood(
            createInput(
              name: '',
              servingAmount: 0,
              calories: -100,
              protein: -5,
            ),
          );

          expect(
            cubit.state.validationErrors,
            containsAll([
              ManualFoodValidationError.invalidName,
              ManualFoodValidationError
                  .invalidServingAmount,
              ManualFoodValidationError.invalidCalories,
              ManualFoodValidationError.invalidProtein,
            ]),
          );

          expect(repository.createCalls, 0);
        });

    test('allows corrected input after validation error',
            () async {
          await cubit.saveFood(
            createInput(name: ''),
          );

          expect(
            cubit.state.status,
            ManualFoodStatus.invalidInput,
          );

          await cubit.saveFood(
            createInput(),
          );

          expect(cubit.state.isSuccess, isTrue);

          expect(
            cubit.state.validationErrors,
            isEmpty,
          );

          expect(repository.createCalls, 1);
        });
  });

  // --------------------------------------------------
  // Successful food creation.
  // --------------------------------------------------

  group('Manual Food Cubit Success', () {
    test('emits saving followed by success',
            () async {
          final expectation = expectLater(
            cubit.stream.map(
                  (state) => state.status,
            ),
            emitsInOrder([
              ManualFoodStatus.saving,
              ManualFoodStatus.success,
            ]),
          );

          await cubit.saveFood(
            createInput(),
          );

          await expectation;
        });

    test('returns created manual food', () async {
      await cubit.saveFood(
        createInput(),
      );

      expect(cubit.state.isSuccess, isTrue);

      final food = cubit.state.food;

      expect(food, isNotNull);
      expect(food!.id, 'manual_test_1');
      expect(food.source, FoodSource.manual);
    });

    test('preserves entered nutrition values',
            () async {
          await cubit.saveFood(
            createInput(),
          );

          final food = cubit.state.food!;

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

    test('preserves liquid food units', () async {
      await cubit.saveFood(
        createInput(
          name: 'Homemade drink',
          servingAmount: 250,
          servingUnit: ServingUnit.milliliters,
        ),
      );

      final food = cubit.state.food!;

      expect(food.isLiquid, isTrue);

      expect(
        food.servingUnit,
        ServingUnit.milliliters,
      );

      expect(food.defaultServingAmount, 250);
      expect(food.emoji, '🥤');
    });

    test('preserves decimal serving sizes',
            () async {
          await cubit.saveFood(
            createInput(servingAmount: 125.75),
          );

          expect(
            cubit.state.food!.defaultServingAmount,
            125.75,
          );
        });

    test('preserves Arabic manual food names',
            () async {
          const name = 'ساندوتش دجاج منزلي';

          await cubit.saveFood(
            createInput(name: name),
          );

          expect(
            cubit.state.food!.name,
            name,
          );
        });

    test('preserves unavailable optional nutrients',
            () async {
          await cubit.saveFood(
            createInput(
              fiber: null,
              sugar: null,
            ),
          );

          final food = cubit.state.food!;

          expect(food.hasFiberData, isFalse);
          expect(food.hasSugarData, isFalse);
        });

    test('preserves explicit zero optional nutrients',
            () async {
          await cubit.saveFood(
            createInput(
              fiber: 0,
              sugar: 0,
            ),
          );

          final food = cubit.state.food!;

          expect(food.hasFiberData, isTrue);
          expect(food.hasSugarData, isTrue);

          expect(food.fiberPer100g, 0);
          expect(food.sugarPer100g, 0);
        });

    test('disables submission after successful save',
            () async {
          await cubit.saveFood(
            createInput(),
          );

          expect(cubit.state.canSubmit, isFalse);
        });
  });

  // --------------------------------------------------
  // Saving and duplicate protection.
  // --------------------------------------------------

  group('Manual Food Cubit Saving Protection', () {
    test('exposes saving state while request is pending',
            () async {
          final completer = Completer<void>();

          repository.saveCompleter = completer;

          final pending = cubit.saveFood(
            createInput(),
          );

          expect(cubit.state.isSaving, isTrue);

          expect(cubit.state.canSubmit, isFalse);

          completer.complete();

          await pending;

          expect(cubit.state.isSuccess, isTrue);
        });

    test('ignores duplicate submissions during saving',
            () async {
          final completer = Completer<void>();

          repository.saveCompleter = completer;

          final firstSave = cubit.saveFood(
            createInput(),
          );

          await cubit.saveFood(
            createInput(name: 'Duplicate food'),
          );

          expect(repository.createCalls, 1);

          completer.complete();

          await firstSave;

          expect(repository.savedFoods, hasLength(1));
        });

    test('ignores additional saves after success',
            () async {
          await cubit.saveFood(
            createInput(),
          );

          await cubit.saveFood(
            createInput(name: 'Second food'),
          );

          expect(repository.createCalls, 1);

          expect(
            repository.savedFoods,
            hasLength(1),
          );
        });

    test('ignores retry while saving', () async {
      final completer = Completer<void>();

      repository.saveCompleter = completer;

      final pending = cubit.saveFood(
        createInput(),
      );

      await cubit.retry();

      expect(repository.createCalls, 1);

      completer.complete();

      await pending;
    });

    test('ignores reset while saving', () async {
      final completer = Completer<void>();

      repository.saveCompleter = completer;

      final pending = cubit.saveFood(
        createInput(),
      );

      cubit.reset();

      expect(cubit.state.isSaving, isTrue);

      completer.complete();

      await pending;

      expect(cubit.state.isSuccess, isTrue);
    });

    test('ignores clear errors while saving',
            () async {
          final completer = Completer<void>();

          repository.saveCompleter = completer;

          final pending = cubit.saveFood(
            createInput(),
          );

          cubit.clearErrors();

          expect(cubit.state.isSaving, isTrue);

          completer.complete();

          await pending;

          expect(cubit.state.isSuccess, isTrue);
        });
  });

  // --------------------------------------------------
  // Failure handling and retry.
  // --------------------------------------------------

  group('Manual Food Cubit Failure and Retry', () {
    test('emits saving followed by failure',
            () async {
          repository.shouldFail = true;

          final expectation = expectLater(
            cubit.stream.map(
                  (state) => state.status,
            ),
            emitsInOrder([
              ManualFoodStatus.saving,
              ManualFoodStatus.failure,
            ]),
          );

          await cubit.saveFood(
            createInput(),
          );

          await expectation;
        });

    test('exposes safe error message after failure',
            () async {
          repository.shouldFail = true;

          await cubit.saveFood(
            createInput(),
          );

          expect(cubit.state.isFailure, isTrue);

          expect(
            cubit.state.errorMessage,
            'Unable to save food. Please try again.',
          );

          expect(cubit.state.food, isNull);
        });

    test('allows submission after failure',
            () async {
          repository.shouldFail = true;

          await cubit.saveFood(
            createInput(),
          );

          expect(cubit.state.canSubmit, isTrue);
        });

    test('retries the original input successfully',
            () async {
          final input = createInput(
            name: 'Retry food',
          );

          repository.shouldFail = true;

          await cubit.saveFood(input);

          expect(cubit.state.isFailure, isTrue);

          repository.shouldFail = false;

          await cubit.retry();

          expect(cubit.state.isSuccess, isTrue);

          expect(repository.createCalls, 2);

          expect(
            cubit.state.food!.name,
            'Retry food',
          );

          expect(repository.lastInput, same(input));

          expect(repository.savedFoods, hasLength(1));
        });

    test('remains in failure when retry also fails',
            () async {
          repository.shouldFail = true;

          await cubit.saveFood(
            createInput(),
          );

          await cubit.retry();

          expect(cubit.state.isFailure, isTrue);

          expect(repository.createCalls, 2);
        });

    test('ignores retry without a previous failure',
            () async {
          await cubit.retry();

          expect(repository.createCalls, 0);

          expect(
            cubit.state.status,
            ManualFoodStatus.initial,
          );
        });

    test('ignores retry after invalid input',
            () async {
          await cubit.saveFood(
            createInput(name: ''),
          );

          await cubit.retry();

          expect(repository.createCalls, 0);

          expect(
            cubit.state.status,
            ManualFoodStatus.invalidInput,
          );
        });

    test('ignores retry after successful save',
            () async {
          await cubit.saveFood(
            createInput(),
          );

          await cubit.retry();

          expect(repository.createCalls, 1);

          expect(cubit.state.isSuccess, isTrue);
        });
  });

  // --------------------------------------------------
  // Reset and clear error behavior.
  // --------------------------------------------------

  group('Manual Food Cubit State Reset', () {
    test('clears validation errors', () async {
      await cubit.saveFood(
        createInput(name: ''),
      );

      cubit.clearErrors();

      expect(
        cubit.state.status,
        ManualFoodStatus.initial,
      );

      expect(
        cubit.state.validationErrors,
        isEmpty,
      );
    });

    test('clears save failure message', () async {
      repository.shouldFail = true;

      await cubit.saveFood(
        createInput(),
      );

      cubit.clearErrors();

      expect(
        cubit.state.status,
        ManualFoodStatus.initial,
      );

      expect(
        cubit.state.errorMessage,
        isNull,
      );
    });

    test('does not retry cleared failure',
            () async {
          repository.shouldFail = true;

          await cubit.saveFood(
            createInput(),
          );

          cubit.clearErrors();

          await cubit.retry();

          expect(repository.createCalls, 1);

          expect(
            cubit.state.status,
            ManualFoodStatus.initial,
          );
        });

    test('resets successful state', () async {
      await cubit.saveFood(
        createInput(),
      );

      cubit.reset();

      expect(
        cubit.state.status,
        ManualFoodStatus.initial,
      );

      expect(cubit.state.food, isNull);
      expect(cubit.state.canSubmit, isTrue);
    });

    test('allows another save after explicit reset',
            () async {
          await cubit.saveFood(
            createInput(),
          );

          final firstId = cubit.state.food!.id;

          cubit.reset();

          await cubit.saveFood(
            createInput(name: 'Second food'),
          );

          expect(cubit.state.isSuccess, isTrue);

          expect(
            cubit.state.food!.id,
            isNot(firstId),
          );

          expect(repository.savedFoods, hasLength(2));
        });

    test('reset clears failed retry input',
            () async {
          repository.shouldFail = true;

          await cubit.saveFood(
            createInput(),
          );

          cubit.reset();

          await cubit.retry();

          expect(repository.createCalls, 1);

          expect(
            cubit.state.status,
            ManualFoodStatus.initial,
          );
        });
  });

  // --------------------------------------------------
  // Lifecycle and asynchronous safety.
  // --------------------------------------------------

  group('Manual Food Cubit Lifecycle Safety', () {
    test('ignores save after close', () async {
      await cubit.close();

      await cubit.saveFood(
        createInput(),
      );

      expect(repository.createCalls, 0);
    });

    test('ignores retry after close', () async {
      await cubit.close();

      await cubit.retry();

      expect(repository.createCalls, 0);
    });

    test('ignores reset and clear errors after close',
            () async {
          await cubit.close();

          expect(
                () => cubit.reset(),
            returnsNormally,
          );

          expect(
                () => cubit.clearErrors(),
            returnsNormally,
          );
        });

    test('does not emit success after close',
            () async {
          final completer = Completer<void>();

          repository.saveCompleter = completer;

          final pending = cubit.saveFood(
            createInput(),
          );

          expect(cubit.state.isSaving, isTrue);

          await cubit.close();

          completer.complete();

          await pending;

          expect(cubit.isClosed, isTrue);

          expect(cubit.state.isSuccess, isFalse);
        });

    test('does not emit failure after close',
            () async {
          final completer = Completer<void>();

          repository.saveCompleter = completer;

          repository.shouldFail = true;

          final pending = cubit.saveFood(
            createInput(),
          );

          await cubit.close();

          completer.complete();

          await pending;

          expect(cubit.isClosed, isTrue);

          expect(cubit.state.isFailure, isFalse);
        });
  });
}
