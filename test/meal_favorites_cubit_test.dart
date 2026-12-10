
import 'dart:async';

import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:firebase_auth_mocks/firebase_auth_mocks.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:nutrivision/features/favorites/data/datasources/favorites_local_datasource.dart';
import 'package:nutrivision/features/favorites/data/repositories/favorites_repository_impl.dart';
import 'package:nutrivision/features/favorites/domain/entities/favorite_item_entity.dart';
import 'package:nutrivision/features/favorites/domain/repositories/favorites_repository.dart';
import 'package:nutrivision/features/favorites/domain/usecases/toggle_favorite_usecase.dart';

import 'package:nutrivision/features/food_analysis/data/datasources/food_mock_datasource.dart';
import 'package:nutrivision/features/food_analysis/domain/entities/food_item_entity.dart';

import 'package:nutrivision/features/meal_tracking/data/datasources/meal_firestore_datasource.dart';
import 'package:nutrivision/features/meal_tracking/data/datasources/meal_mock_datasource.dart';
import 'package:nutrivision/features/meal_tracking/data/repositories/meal_repository_impl.dart';
import 'package:nutrivision/features/meal_tracking/domain/entities/meal_entity.dart';
import 'package:nutrivision/features/meal_tracking/domain/mappers/meal_favorite_mapper.dart';
import 'package:nutrivision/features/meal_tracking/domain/usecases/get_meal_details_usecase.dart';
import 'package:nutrivision/features/meal_tracking/domain/usecases/update_meal_usecase.dart';
import 'package:nutrivision/features/meal_tracking/presentation/cubit/meal_details_cubit.dart';
import 'package:nutrivision/features/meal_tracking/presentation/cubit/meal_details_state.dart';

const _timeout = Duration(seconds: 5);

const _uid = 'meal_favorites_test_user';

const _food = FoodItemEntity(
  id: 'test_chicken',
  name: 'Chicken Breast',
  preparation: 'Grilled',
  emoji: '🍗',
  category: 'Chicken',
  servingLabel: '100g serving',
  servingUnit: ServingUnit.grams,
  defaultServingGrams: 100,
  caloriesPer100g: 165,
  proteinPer100g: 31,
  carbsPer100g: 0,
  fatPer100g: 3.6,
);

// ============================================================
// Controlled favorites repository.
// ============================================================

class _ControlledFavoritesRepository
    implements FavoritesRepository {
  final FavoritesRepository delegate;

  bool failRead = false;
  bool failToggle = false;

  int toggleCalls = 0;

  Completer<void>? toggleGate;

  final toggleStarted = Completer<void>();

  _ControlledFavoritesRepository(this.delegate);

  @override
  Future<List<FavoriteItemEntity>> getFavorites() {
    return delegate.getFavorites();
  }

  @override
  Future<bool> isFavorite({
    required String id,
    required FavoriteType type,
  }) async {
    if (failRead) {
      throw StateError(
        'Favorite status failure',
      );
    }

    return delegate.isFavorite(
      id: id,
      type: type,
    );
  }

  @override
  Stream<List<FavoriteItemEntity>> watchFavorites() {
    return delegate.watchFavorites();
  }

  @override
  Future<bool> toggleFavorite(
      FavoriteItemEntity item,
      ) async {
    toggleCalls++;

    if (!toggleStarted.isCompleted) {
      toggleStarted.complete();
    }

    final gate = toggleGate;

    if (gate != null) {
      await gate.future;
    }

    if (failToggle) {
      throw StateError(
        'Favorite write failure',
      );
    }

    return delegate.toggleFavorite(item);
  }

  @override
  Future<void> removeFavorite({
    required String id,
    required FavoriteType type,
  }) {
    return delegate.removeFavorite(
      id: id,
      type: type,
    );
  }
}

// ============================================================
// Tests.
// ============================================================

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late FakeFirebaseFirestore firestore;

  late MockFirebaseAuth auth;

  late MealRepositoryImpl mealRepository;

  late FavoritesRepositoryImpl favoritesRepository;

  late _ControlledFavoritesRepository
  controlledFavorites;

  late UpdateMealUseCase updateMealUseCase;

  late MealDetailsCubit cubit;

  late MealEntity meal;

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
        uid: _uid,
        email: 'meal_favorites@example.com',
      ),
    );

    mealRepository = MealRepositoryImpl(
      mockDataSource: MealMockDataSource(
        foodDataSource: FoodMockDataSource(),
      ),
      remote: MealFirestoreDataSource(
        firestore: firestore,
        auth: auth,
      ),
    );

    favoritesRepository =
        FavoritesRepositoryImpl(
          localDataSource: FavoritesLocalDataSource(
            preferences: preferences,
          ),
        );

    controlledFavorites =
        _ControlledFavoritesRepository(
          favoritesRepository,
        );

    updateMealUseCase =
        UpdateMealUseCase(mealRepository);

    meal = await updateMealUseCase.addFood(
      mealId: MealMockDataSource.defaultMealId,
      food: _food,
      servingGrams: 200,
    );

    cubit = MealDetailsCubit(
      getMealDetailsUseCase:
      GetMealDetailsUseCase(
        mealRepository,
      ),

      updateMealUseCase:
      updateMealUseCase,

      favoritesRepository:
      controlledFavorites,

      toggleFavoriteUseCase:
      ToggleFavoriteUseCase(
        controlledFavorites,
      ),
    );
  });

  tearDown(() async {
    final gate =
        controlledFavorites.toggleGate;

    if (gate != null &&
        !gate.isCompleted) {
      gate.complete();
    }

    if (!cubit.isClosed) {
      await cubit.close();
    }
  });

  Future<void> loadMeal() async {
    await cubit.loadMeal(meal.id);
  }

  Future<bool> savedFavorite() {
    return favoritesRepository.isFavorite(
      id: meal.id,
      type: FavoriteType.meal,
    );
  }

  Future<MealDetailsState> waitForFavorite(
      bool expected,
      ) {
    return cubit.stream
        .firstWhere(
          (state) =>
      state.isFavorite == expected &&
          !state.isFavoriteLoading,
    )
        .timeout(_timeout);
  }

  // ==========================================================
  // Initial state and meal loading.
  // ==========================================================

  group('Meal favorite initial state', () {
    test('starts with favorite disabled', () {
      expect(cubit.state.isFavorite, isFalse);

      expect(
        cubit.state.isFavoriteLoading,
        isFalse,
      );

      expect(
        cubit.state.isTogglingFavorite,
        isFalse,
      );

      expect(
        cubit.state.favoriteError,
        isNull,
      );
    });

    test('loads meal without a favorite', () async {
      await loadMeal();

      expect(cubit.state.meal?.id, meal.id);
      expect(cubit.state.isFavorite, isFalse);

      expect(
        cubit.state.isLoading,
        isFalse,
      );

      expect(
        cubit.state.isFavoriteLoading,
        isFalse,
      );
    });

    test('loads an existing meal favorite', () async {
      await favoritesRepository.toggleFavorite(
        MealFavoriteMapper.fromMeal(meal),
      );

      await loadMeal();

      expect(cubit.state.isFavorite, isTrue);
    });

    test('same food ID is not a meal favorite', () async {
      await favoritesRepository.toggleFavorite(
        FavoriteItemEntity(
          id: meal.id,
          type: FavoriteType.food,
          title: 'Same ID food',
          subtitle: '165 kcal',
          emoji: '🍗',
          calories: 165,
          proteinGrams: 31,
        ),
      );

      await loadMeal();

      expect(cubit.state.isFavorite, isFalse);
    });

    test('same recipe ID is not a meal favorite', () async {
      await favoritesRepository.toggleFavorite(
        FavoriteItemEntity(
          id: meal.id,
          type: FavoriteType.recipe,
          title: 'Same ID recipe',
          subtitle: '330 kcal',
          emoji: '🍽️',
          calories: 330,
          proteinGrams: 62,
        ),
      );

      await loadMeal();

      expect(cubit.state.isFavorite, isFalse);
    });

    test('supports the legacy constructor', () async {
      final legacyCubit = MealDetailsCubit(
        getMealDetailsUseCase:
        GetMealDetailsUseCase(
          mealRepository,
        ),

        updateMealUseCase:
        updateMealUseCase,
      );

      try {
        await legacyCubit.loadMeal(meal.id);

        expect(
          legacyCubit.state.meal?.id,
          meal.id,
        );

        expect(
          legacyCubit.state.isFavorite,
          isFalse,
        );

        expect(
          await legacyCubit.toggleFavorite(),
          isFalse,
        );
      } finally {
        await legacyCubit.close();
      }
    });
  });

  // ==========================================================
  // Favorite toggle.
  // ==========================================================

  group('Meal favorite toggle', () {
    test('adds meal to favorites', () async {
      await loadMeal();

      await cubit.toggleFavorite();

      expect(await savedFavorite(), isTrue);
      expect(cubit.state.isFavorite, isTrue);
    });

    test('removes an existing favorite', () async {
      await favoritesRepository.toggleFavorite(
        MealFavoriteMapper.fromMeal(meal),
      );

      await loadMeal();

      await cubit.toggleFavorite();

      expect(await savedFavorite(), isFalse);
      expect(cubit.state.isFavorite, isFalse);
    });

    test('stores the real meal ID', () async {
      await loadMeal();

      await cubit.toggleFavorite();

      final items =
      await favoritesRepository.getFavorites();

      expect(items, hasLength(1));

      expect(items.single.id, meal.id);

      expect(
        items.single.type,
        FavoriteType.meal,
      );
    });

    test('stores correct meal nutrition', () async {
      await loadMeal();

      await cubit.toggleFavorite();

      final items =
      await favoritesRepository.getFavorites();

      expect(items.single.calories, 330);
      expect(items.single.proteinGrams, 62);
    });

    test('does not change the original meal', () async {
      await loadMeal();

      await cubit.toggleFavorite();

      final stored =
      await mealRepository.getMealById(
        meal.id,
      );

      expect(stored, isNotNull);
      expect(stored!.items.length, 1);
      expect(stored.totalCalories, 330);
    });

    test('toggle without loaded meal does nothing',
            () async {
          final result =
          await cubit.toggleFavorite();

          expect(result, isFalse);

          expect(
            controlledFavorites.toggleCalls,
            0,
          );

          expect(
            await favoritesRepository.getFavorites(),
            isEmpty,
          );
        });

    test('toggle clears busy state after success',
            () async {
          await loadMeal();

          await cubit.toggleFavorite();

          expect(
            cubit.state.isTogglingFavorite,
            isFalse,
          );

          expect(
            cubit.state.favoriteError,
            isNull,
          );
        });
  });

  // ==========================================================
  // Live synchronization.
  // ==========================================================

  group('Meal favorite live synchronization', () {
    test('external addition updates favorite state',
            () async {
          await loadMeal();

          final updated = waitForFavorite(true);

          await favoritesRepository.toggleFavorite(
            MealFavoriteMapper.fromMeal(meal),
          );

          final state = await updated;

          expect(state.isFavorite, isTrue);
          expect(state.meal?.id, meal.id);
        });

    test('external removal updates favorite state',
            () async {
          await favoritesRepository.toggleFavorite(
            MealFavoriteMapper.fromMeal(meal),
          );

          await loadMeal();

          final updated = waitForFavorite(false);

          await favoritesRepository.removeFavorite(
            id: meal.id,
            type: FavoriteType.meal,
          );

          final state = await updated;

          expect(state.isFavorite, isFalse);
        });

    test('removing meal favorite preserves food favorite',
            () async {
          await favoritesRepository.toggleFavorite(
            MealFavoriteMapper.fromMeal(meal),
          );

          await favoritesRepository.toggleFavorite(
            FavoriteItemEntity(
              id: meal.id,
              type: FavoriteType.food,
              title: 'Chicken',
              subtitle: '165 kcal',
              emoji: '🍗',
              calories: 165,
              proteinGrams: 31,
            ),
          );

          await loadMeal();

          await cubit.toggleFavorite();

          expect(
            await favoritesRepository.isFavorite(
              id: meal.id,
              type: FavoriteType.food,
            ),
            isTrue,
          );

          expect(await savedFavorite(), isFalse);
        });
  });

  // ==========================================================
  // Duplicate operation protection.
  // ==========================================================

  group('Meal favorite concurrency', () {
    test('prevents repeated toggle requests',
            () async {
          await loadMeal();

          final gate = Completer<void>();

          controlledFavorites.toggleGate = gate;

          final first = cubit.toggleFavorite();

          await controlledFavorites
              .toggleStarted.future
              .timeout(_timeout);

          expect(
            cubit.state.isTogglingFavorite,
            isTrue,
          );

          await cubit.toggleFavorite();

          expect(
            controlledFavorites.toggleCalls,
            1,
          );

          gate.complete();

          await first;

          expect(await savedFavorite(), isTrue);

          expect(
            cubit.state.isTogglingFavorite,
            isFalse,
          );
        });

    test('blocks meal deletion during favorite write',
            () async {
          await loadMeal();

          final gate = Completer<void>();

          controlledFavorites.toggleGate = gate;

          final operation = cubit.toggleFavorite();

          await controlledFavorites
              .toggleStarted.future
              .timeout(_timeout);

          final deleted =
          await cubit.deleteMeal();

          expect(deleted, isFalse);

          expect(
            await mealRepository.getMealById(
              meal.id,
            ),
            isNotNull,
          );

          gate.complete();

          await operation;
        });

    test('blocks meal edits during favorite write',
            () async {
          await loadMeal();

          final gate = Completer<void>();

          controlledFavorites.toggleGate = gate;

          final operation = cubit.toggleFavorite();

          await controlledFavorites
              .toggleStarted.future
              .timeout(_timeout);

          await cubit.updateMealInfo(
            name: 'Unexpected Name',
            mealType: 'Dinner',
            timeLabel: '7:00 PM',
          );

          final stored =
          await mealRepository.getMealById(
            meal.id,
          );

          expect(stored?.name, meal.name);

          gate.complete();

          await operation;
        });
  });

  // ==========================================================
  // Error handling.
  // ==========================================================

  group('Meal favorite error handling', () {
    test('favorite read failure keeps meal visible',
            () async {
          controlledFavorites.failRead = true;

          await loadMeal();

          expect(cubit.state.meal?.id, meal.id);

          expect(
            cubit.state.favoriteError,
            'Failed to load favorite status.',
          );

          expect(
            cubit.state.errorMessage,
            isNull,
          );

          expect(
            cubit.state.isFavoriteLoading,
            isFalse,
          );
        });

    test('failed toggle preserves previous state',
            () async {
          await loadMeal();

          controlledFavorites.failToggle = true;

          await cubit.toggleFavorite();

          expect(cubit.state.isFavorite, isFalse);

          expect(
            cubit.state.favoriteError,
            'Failed to update favorite.',
          );

          expect(
            cubit.state.isTogglingFavorite,
            isFalse,
          );

          expect(cubit.state.meal?.id, meal.id);

          expect(await savedFavorite(), isFalse);
        });

    test('favorite write can be retried after failure',
            () async {
          await loadMeal();

          controlledFavorites.failToggle = true;

          await cubit.toggleFavorite();

          controlledFavorites.failToggle = false;

          await cubit.toggleFavorite();

          expect(await savedFavorite(), isTrue);
          expect(cubit.state.isFavorite, isTrue);

          expect(
            cubit.state.favoriteError,
            isNull,
          );
        });
  });

  // ==========================================================
  // Session protection.
  // ==========================================================

  group('Meal favorite session protection', () {
    test('sign out prevents a new favorite write',
            () async {
          await loadMeal();

          await auth.signOut();

          await cubit.toggleFavorite();

          expect(
            controlledFavorites.toggleCalls,
            0,
          );

          expect(await savedFavorite(), isFalse);
        });
  });

  // ==========================================================
  // Lifecycle protection.
  // ==========================================================

  group('Meal favorite lifecycle', () {
    test('closed cubit rejects favorite operations',
            () async {
          await loadMeal();

          await cubit.close();

          await cubit.toggleFavorite();

          expect(
            controlledFavorites.toggleCalls,
            0,
          );
        });

    test('closing during toggle prevents late emissions',
            () async {
          await loadMeal();

          final gate = Completer<void>();

          controlledFavorites.toggleGate = gate;

          final operation = cubit.toggleFavorite();

          await controlledFavorites
              .toggleStarted.future
              .timeout(_timeout);

          await cubit.close();

          gate.complete();

          await operation;

          expect(cubit.isClosed, isTrue);
        });
  });
}
