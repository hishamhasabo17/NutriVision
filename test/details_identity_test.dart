
import 'dart:async';

import 'package:flutter_test/flutter_test.dart';

import 'package:nutrivision/features/food_analysis/data/datasources/food_mock_datasource.dart';

import 'package:nutrivision/features/meal_tracking/data/datasources/meal_mock_datasource.dart';
import 'package:nutrivision/features/meal_tracking/data/repositories/meal_repository_impl.dart';
import 'package:nutrivision/features/meal_tracking/domain/entities/meal_entity.dart';
import 'package:nutrivision/features/meal_tracking/domain/usecases/get_meal_details_usecase.dart';

import 'package:nutrivision/features/recommendations/domain/entities/recipe_entity.dart';
import 'package:nutrivision/features/recommendations/domain/repositories/recipe_repository.dart';
import 'package:nutrivision/features/recommendations/domain/usecases/get_recipe_details_usecase.dart';

const _timeout = Duration(seconds: 5);

// ============================================================
// Test meal.
// ============================================================

MealEntity _makeMeal({
  String id = 'test_meal',
}) {
  return MealEntity(
    id: id,
    name: 'Test Lunch',
    mealType: 'Lunch',
    timeLabel: '12:30 PM',
    emoji: '🍽️',
    items: const [],
    loggedAt: DateTime.utc(2026, 12, 10),
  );
}

// ============================================================
// Controlled meal repository.
// ============================================================

class _IdentityMealRepository
    extends MealRepositoryImpl {
  MealEntity? result;

  String? currentSession = 'user_a';

  String? requestedId;

  bool failRead = false;

  int readCalls = 0;
  int watchCalls = 0;

  Completer<MealEntity?>? readGate;

  final readStarted = Completer<void>();

  final controller =
  StreamController<MealEntity>.broadcast();

  _IdentityMealRepository()
      : super(
    mockDataSource: MealMockDataSource(
      foodDataSource: FoodMockDataSource(),
    ),
  );

  @override
  String? captureSession() {
    if (currentSession == null) {
      throw StateError(
        'No active session.',
      );
    }

    return currentSession;
  }

  @override
  void ensureSession(String? expectedUid) {
    if (currentSession == null ||
        currentSession != expectedUid) {
      throw StateError(
        'Session changed.',
      );
    }
  }

  @override
  Future<MealEntity?> getMealById(
      String mealId,
      ) async {
    readCalls++;

    requestedId = mealId;

    if (!readStarted.isCompleted) {
      readStarted.complete();
    }

    final gate = readGate;

    if (gate != null) {
      return gate.future;
    }

    if (failRead) {
      throw StateError(
        'Simulated meal read failure.',
      );
    }

    return result;
  }

  @override
  Stream<MealEntity> watchMeal(
      String mealId,
      ) {
    watchCalls++;

    requestedId = mealId;

    return controller.stream;
  }

  Future<void> dispose() async {
    await controller.close();
  }
}

// ============================================================
// Controlled recipe repository.
// ============================================================

class _IdentityRecipeRepository
    implements RecipeRepository {
  RecipeEntity? result;

  bool failRead = false;

  int readCalls = 0;

  String? requestedId;

  @override
  Future<RecipeEntity?> getRecipeById(
      String id,
      ) async {
    readCalls++;

    requestedId = id;

    if (failRead) {
      throw StateError(
        'Simulated recipe read failure.',
      );
    }

    return result;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) {
    return super.noSuchMethod(invocation);
  }
}

// ============================================================
// Lightweight recipe identity fixture.
// ============================================================


class _TestRecipe extends RecipeEntity {
  _TestRecipe(String id)
      : super(
    id: id,
    title: 'Test Chicken Salad',
    description: 'A healthy test recipe.',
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
      'Chicken breast',
      'Mixed vegetables',
    ],
    steps: [
      'Grill the chicken.',
      'Mix the vegetables.',
      'Combine and serve.',
    ],
  );
}


// ============================================================
// Main tests.
// ============================================================

void main() {
  late _IdentityMealRepository mealRepository;

  late GetMealDetailsUseCase mealUseCase;

  late _IdentityRecipeRepository recipeRepository;

  late GetRecipeDetailsUseCase recipeUseCase;

  setUp(() {
    mealRepository =
        _IdentityMealRepository();

    mealUseCase = GetMealDetailsUseCase(
      mealRepository,
    );

    recipeRepository =
        _IdentityRecipeRepository();

    recipeUseCase = GetRecipeDetailsUseCase(
      recipeRepository,
    );
  });

  tearDown(() async {
    final gate = mealRepository.readGate;

    if (gate != null &&
        !gate.isCompleted) {
      gate.complete(null);
    }

    await mealRepository.dispose();
  });

  Future<void> waitForSubscription() async {
    final stopwatch = Stopwatch()..start();

    while (!mealRepository.controller.hasListener) {
      if (stopwatch.elapsed >= _timeout) {
        throw TimeoutException(
          'Meal repository subscription was not created.',
          _timeout,
        );
      }

      await Future<void>.delayed(
        const Duration(milliseconds: 1),
      );
    }
  }

  // ==========================================================
  // Recipe identity.
  // ==========================================================

  group('Recipe details identity', () {

    test('returns requested recipe', () async {
      final recipe = _TestRecipe('recipe_a');

      recipeRepository.result = recipe;

      final result = await recipeUseCase('recipe_a');

      expect(result, isNotNull);

      final snapshot = result!;

      // The returned recipe must be an independent snapshot.

      expect(snapshot, isNot(same(recipe)));

      expect(snapshot.id, recipe.id);
      expect(snapshot.title, recipe.title);
      expect(snapshot.description, recipe.description);
      expect(snapshot.emoji, recipe.emoji);
      expect(snapshot.isAiGenerated, recipe.isAiGenerated);
      expect(snapshot.rating, recipe.rating);
      expect(snapshot.calories, recipe.calories);
      expect(snapshot.proteinGrams, recipe.proteinGrams);
      expect(snapshot.carbsGrams, recipe.carbsGrams);
      expect(snapshot.fatGrams, recipe.fatGrams);
      expect(snapshot.prepTimeLabel, recipe.prepTimeLabel);
      expect(snapshot.difficulty, recipe.difficulty);
      expect(snapshot.ingredients, recipe.ingredients);
      expect(snapshot.steps, recipe.steps);

      // The returned collections must be immutable.

      expect(
            () => snapshot.ingredients.add('Invalid ingredient'),
        throwsUnsupportedError,
      );

      expect(
            () => snapshot.steps.clear(),
        throwsUnsupportedError,
      );

      // Changes to the original collections must not affect
      // the returned snapshot.

      recipe.ingredients.add('New ingredient');

      expect(
        snapshot.ingredients,
        isNot(contains('New ingredient')),
      );

      expect(
        recipeRepository.requestedId,
        'recipe_a',
      );

      expect(recipeRepository.readCalls, 1);
    });


    test(
      'returns null for unavailable recipe',
          () async {
        recipeRepository.result = null;

        expect(
          await recipeUseCase('missing_recipe'),
          isNull,
        );
      },
    );


    test(
      'rejects unrelated recipe identity',
          () async {
        recipeRepository.result =
            _TestRecipe('recipe_b');

        await expectLater(
          recipeUseCase('recipe_a'),
          throwsA(isA<FormatException>()),
        );

        expect(
          recipeRepository.requestedId,
          'recipe_a',
        );

        expect(recipeRepository.readCalls, 1);
      },
    );



    test(
      'does not substitute a default recipe',
          () async {
        recipeRepository.result = _TestRecipe(
          'recipe_lemon_herb_chicken_bowl',
        );

        await expectLater(
          recipeUseCase('deleted_recipe'),
          throwsA(isA<FormatException>()),
        );

        expect(
          recipeRepository.requestedId,
          'deleted_recipe',
        );

        expect(recipeRepository.readCalls, 1);
      },
    );


    test(
      'rejects empty recipe ID without reading',
          () async {
        expect(
          await recipeUseCase(''),
          isNull,
        );

        expect(recipeRepository.readCalls, 0);
      },
    );

    test(
      'rejects whitespace-only recipe ID',
          () async {
        expect(
          await recipeUseCase('   '),
          isNull,
        );

        expect(recipeRepository.readCalls, 0);
      },
    );

    test(
      'preserves exact recipe ID',
          () async {
        const id = 'Recipe_ABC_123';

        recipeRepository.result =
            _TestRecipe(id);

        final result =
        await recipeUseCase(id);

        expect(result?.id, id);

        expect(
          recipeRepository.requestedId,
          id,
        );
      },
    );

    test(
      'propagates repository failures',
          () async {
        recipeRepository.failRead = true;

        await expectLater(
          recipeUseCase('recipe_a'),
          throwsStateError,
        );
      },
    );
  });

  // ==========================================================
  // Meal identity.
  // ==========================================================

  group('Meal details identity', () {
    test('returns requested meal', () async {
      final meal = _makeMeal();

      mealRepository.result = meal;

      final result =
      await mealUseCase(meal.id);

      expect(result, same(meal));

      expect(
        mealRepository.requestedId,
        meal.id,
      );
    });

    test(
      'returns null for missing meal',
          () async {
        mealRepository.result = null;

        expect(
          await mealUseCase('missing_meal'),
          isNull,
        );
      },
    );

    test(
      'rejects unrelated meal identity',
          () async {
        mealRepository.result = _makeMeal(
          id: 'another_meal',
        );

        expect(
          await mealUseCase('test_meal'),
          isNull,
        );
      },
    );

    test(
      'does not substitute a default meal',
          () async {
        mealRepository.result = _makeMeal(
          id: MealMockDataSource.defaultMealId,
        );

        expect(
          await mealUseCase('deleted_meal'),
          isNull,
        );
      },
    );

    test(
      'rejects empty meal ID without reading',
          () async {
        expect(
          await mealUseCase(''),
          isNull,
        );

        expect(mealRepository.readCalls, 0);
      },
    );

    test(
      'rejects whitespace-only meal ID',
          () async {
        expect(
          await mealUseCase('   '),
          isNull,
        );

        expect(mealRepository.readCalls, 0);
      },
    );

    test(
      'preserves exact meal ID',
          () async {
        const id = 'Meal_ABC_123';

        mealRepository.result =
            _makeMeal(id: id);

        final result =
        await mealUseCase(id);

        expect(result?.id, id);

        expect(
          mealRepository.requestedId,
          id,
        );
      },
    );

    test(
      'propagates meal repository failure',
          () async {
        mealRepository.failRead = true;

        await expectLater(
          mealUseCase('test_meal'),
          throwsStateError,
        );
      },
    );
  });

  // ==========================================================
  // Meal session protection.
  // ==========================================================

  group('Meal details session protection', () {
    test(
      'rejects read without authentication',
          () async {
        mealRepository.currentSession = null;

        await expectLater(
          mealUseCase('test_meal'),
          throwsStateError,
        );

        expect(mealRepository.readCalls, 0);
      },
    );

    test(
      'rejects result after account changes',
          () async {
        final gate = Completer<MealEntity?>();

        mealRepository.readGate = gate;

        final operation =
        mealUseCase('test_meal');

        final verification = expectLater(
          operation,
          throwsStateError,
        );

        await mealRepository
            .readStarted.future
            .timeout(_timeout);

        mealRepository.currentSession =
        'user_b';

        gate.complete(_makeMeal());

        await verification;
      },
    );

    test(
      'rejects result after sign out',
          () async {
        final gate = Completer<MealEntity?>();

        mealRepository.readGate = gate;

        final operation =
        mealUseCase('test_meal');

        final verification = expectLater(
          operation,
          throwsStateError,
        );

        await mealRepository
            .readStarted.future
            .timeout(_timeout);

        mealRepository.currentSession = null;

        gate.complete(_makeMeal());

        await verification;
      },
    );

    test(
      'accepts delayed read in same session',
          () async {
        final gate = Completer<MealEntity?>();

        mealRepository.readGate = gate;

        final operation =
        mealUseCase('test_meal');

        await mealRepository
            .readStarted.future
            .timeout(_timeout);

        final meal = _makeMeal();

        gate.complete(meal);

        expect(
          await operation,
          same(meal),
        );
      },
    );

    test(
      'supports mock repository without login',
          () async {
        final mockRepository =
        MealRepositoryImpl(
          mockDataSource: MealMockDataSource(
            foodDataSource: FoodMockDataSource(),
          ),
        );

        final useCase =
        GetMealDetailsUseCase(
          mockRepository,
        );

        final result = await useCase(
          MealMockDataSource.defaultMealId,
        );

        expect(result, isNotNull);

        expect(
          result?.id,
          MealMockDataSource.defaultMealId,
        );
      },
    );
  });

  // ==========================================================
  // Live meal identity.
  // ==========================================================

  group('Meal details live identity', () {
    test(
      'emits the requested meal',
          () async {
        final meal = _makeMeal();

        final verification = expectLater(
          mealUseCase
              .watch(meal.id)
              .take(1)
              .timeout(_timeout),

          emitsInOrder([
            same(meal),
            emitsDone,
          ]),
        );

        await waitForSubscription();

        mealRepository.controller.add(meal);

        await verification;
      },
    );

    test(
      'rejects an unrelated meal stream event',
          () async {
        final verification = expectLater(
          mealUseCase
              .watch('test_meal')
              .timeout(_timeout),

          emitsError(
            isA<StateError>(),
          ),
        );

        await waitForSubscription();

        mealRepository.controller.add(
          _makeMeal(
            id: 'another_meal',
          ),
        );

        await verification;
      },
    );

    test(
      'rejects empty meal watch ID',
          () async {
        await expectLater(
          mealUseCase.watch(''),

          emitsInOrder([
            emitsError(
              isA<ArgumentError>(),
            ),
            emitsDone,
          ]),
        );

        expect(mealRepository.watchCalls, 0);
      },
    );

    test(
      'rejects whitespace-only meal watch ID',
          () async {
        await expectLater(
          mealUseCase.watch('   '),

          emitsInOrder([
            emitsError(
              isA<ArgumentError>(),
            ),
            emitsDone,
          ]),
        );

        expect(mealRepository.watchCalls, 0);
      },
    );

    test(
      'rejects watch without authentication',
          () async {
        mealRepository.currentSession = null;

        await expectLater(
          mealUseCase.watch('test_meal'),

          emitsInOrder([
            emitsError(
              isA<StateError>(),
            ),
            emitsDone,
          ]),
        );

        expect(mealRepository.watchCalls, 0);
      },
    );

    test(
      'rejects stream data after account changes',
          () async {
        final verification = expectLater(
          mealUseCase
              .watch('test_meal')
              .timeout(_timeout),

          emitsError(
            isA<StateError>(),
          ),
        );

        await waitForSubscription();

        mealRepository.currentSession =
        'user_b';

        mealRepository.controller.add(
          _makeMeal(),
        );

        await verification;
      },
    );

    test(
      'rejects stream data after sign out',
          () async {
        final verification = expectLater(
          mealUseCase
              .watch('test_meal')
              .timeout(_timeout),

          emitsError(
            isA<StateError>(),
          ),
        );

        await waitForSubscription();

        mealRepository.currentSession = null;

        mealRepository.controller.add(
          _makeMeal(),
        );

        await verification;
      },
    );

    test(
      'supports multiple updates for same meal',
          () async {
        final first = _makeMeal();

        final second = first.copyWith(
          name: 'Updated Lunch',
        );

        final verification = expectLater(
          mealUseCase
              .watch(first.id)
              .take(2)
              .timeout(_timeout),

          emitsInOrder([
            same(first),
            same(second),
            emitsDone,
          ]),
        );

        await waitForSubscription();

        mealRepository.controller.add(first);

        mealRepository.controller.add(second);

        await verification;
      },
    );

    test(
      'propagates repository stream failures',
          () async {
        final verification = expectLater(
          mealUseCase
              .watch('test_meal')
              .timeout(_timeout),

          emitsError(
            isA<StateError>(),
          ),
        );

        await waitForSubscription();

        mealRepository.controller.addError(
          StateError(
            'Simulated stream failure.',
          ),
        );

        await verification;
      },
    );

    test(
      'cancels repository subscription',
          () async {
        final subscription =
        mealUseCase
            .watch('test_meal')
            .listen((_) {});

        await waitForSubscription();

        expect(
          mealRepository.controller.hasListener,
          isTrue,
        );

        await subscription.cancel();

        expect(
          mealRepository.controller.hasListener,
          isFalse,
        );
      },
    );
  });
}
