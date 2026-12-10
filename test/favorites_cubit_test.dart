
import 'dart:async';

import 'package:flutter_test/flutter_test.dart';

import 'package:nutrivision/features/favorites/domain/entities/favorite_item_entity.dart';
import 'package:nutrivision/features/favorites/domain/repositories/favorites_repository.dart';
import 'package:nutrivision/features/favorites/domain/usecases/get_favorites_usecase.dart';

import 'package:nutrivision/features/favorites/presentation/cubit/favorites_cubit.dart';

const _timeout = Duration(seconds: 5);

const _food = FavoriteItemEntity(
  id: 'food_test',
  type: FavoriteType.food,
  title: 'Chicken Breast',
  subtitle: '165 kcal',
  emoji: '🍗',
  calories: 165,
  proteinGrams: 31,
);

const _recipe = FavoriteItemEntity(
  id: 'recipe_test',
  type: FavoriteType.recipe,
  title: 'Chicken Salad',
  subtitle: '350 kcal',
  emoji: '🥗',
  calories: 350,
  proteinGrams: 30,
);

const _meal = FavoriteItemEntity(
  id: 'meal_test',
  type: FavoriteType.meal,
  title: 'Lunch',
  subtitle: '500 kcal',
  emoji: '🍽️',
  calories: 500,
  proteinGrams: 40,
);

const _sameIdMeal = FavoriteItemEntity(
  id: 'food_test',
  type: FavoriteType.meal,
  title: 'Test Meal',
  subtitle: '330 kcal',
  emoji: '🍗',
  calories: 330,
  proteinGrams: 62,
);

const _emptyId = FavoriteItemEntity(
  id: '',
  type: FavoriteType.food,
  title: 'Invalid Food',
  subtitle: '',
  emoji: '🍽️',
  calories: 0,
  proteinGrams: 0,
);

// ============================================================
// Controlled favorites repository.
// ============================================================

class _TestFavoritesRepository
    implements FavoritesRepository {
  final List<FavoriteItemEntity> items = [];

  final _controller =
  StreamController<List<FavoriteItemEntity>>
      .broadcast();

  int readCalls = 0;
  int watchCalls = 0;
  int removeCalls = 0;

  bool failRead = false;
  bool failRemove = false;

  Completer<List<FavoriteItemEntity>>? readGate;
  Completer<void>? removeGate;

  final readStarted = Completer<void>();
  final removeStarted = Completer<void>();

  void publish(
      List<FavoriteItemEntity> updatedItems,
      ) {
    final snapshot =
    List<FavoriteItemEntity>.of(updatedItems);

    items
      ..clear()
      ..addAll(snapshot);

    if (!_controller.isClosed) {
      _controller.add(
        List.unmodifiable(items),
      );
    }
  }

  void publishError() {
    if (!_controller.isClosed) {
      _controller.addError(
        StateError('Simulated stream error.'),
      );
    }
  }

  @override
  Future<List<FavoriteItemEntity>>
  getFavorites() async {
    readCalls++;

    if (!readStarted.isCompleted) {
      readStarted.complete();
    }

    final gate = readGate;

    if (gate != null) {
      return gate.future;
    }

    if (failRead) {
      throw StateError(
        'Simulated read failure.',
      );
    }

    return List.unmodifiable(items);
  }

  @override
  Stream<List<FavoriteItemEntity>>
  watchFavorites() {
    watchCalls++;

    return _controller.stream;
  }

  @override
  Future<bool> isFavorite({
    required String id,
    required FavoriteType type,
  }) async {
    return items.any(
          (item) =>
      item.id == id &&
          item.type == type,
    );
  }

  @override
  Future<bool> toggleFavorite(
      FavoriteItemEntity item,
      ) async {
    final index = items.indexWhere(
          (existing) => existing == item,
    );

    if (index >= 0) {
      items.removeAt(index);

      publish(items);

      return false;
    }

    items.add(item);

    publish(items);

    return true;
  }

  @override
  Future<void> removeFavorite({
    required String id,
    required FavoriteType type,
  }) async {
    removeCalls++;

    if (!removeStarted.isCompleted) {
      removeStarted.complete();
    }

    final gate = removeGate;

    if (gate != null) {
      await gate.future;
    }

    if (failRemove) {
      throw StateError(
        'Simulated remove failure.',
      );
    }

    items.removeWhere(
          (item) =>
      item.id == id &&
          item.type == type,
    );

    publish(items);
  }

  Future<void> dispose() async {
    await _controller.close();
  }
}

// ============================================================
// Main tests.
// ============================================================

void main() {
  late _TestFavoritesRepository repository;

  late FavoritesCubit cubit;

  setUp(() {
    repository = _TestFavoritesRepository();

    cubit = FavoritesCubit(
      getFavoritesUseCase:
      GetFavoritesUseCase(repository),

      favoritesRepository:
      repository,
    );
  });

  tearDown(() async {
    final readGate = repository.readGate;

    if (readGate != null &&
        !readGate.isCompleted) {
      readGate.complete(
        const <FavoriteItemEntity>[],
      );
    }

    final removeGate = repository.removeGate;

    if (removeGate != null &&
        !removeGate.isCompleted) {
      removeGate.complete();
    }

    if (!cubit.isClosed) {
      await cubit.close();
    }

    await repository.dispose();
  });

  Future<void> flushUpdates() async {
    await Future<void>.delayed(Duration.zero);
  }

  Future<void> loadFavorites() async {
    repository.items.addAll([
      _food,
      _recipe,
      _meal,
    ]);

    await cubit.loadFavorites();
  }

  // ==========================================================
  // Initial state.
  // ==========================================================

  group('FavoritesCubit initial state', () {
    test('defaults to food tab', () {
      expect(
        cubit.state.selectedTab,
        FavoriteType.food,
      );

      expect(
        cubit.state.isLoading,
        isFalse,
      );

      expect(
        cubit.state.allFavorites,
        isEmpty,
      );

      expect(
        cubit.state.errorMessage,
        isNull,
      );
    });

    for (final type in FavoriteType.values) {
      test(
        'supports initial ${type.name} tab',
            () async {
          final initialCubit = FavoritesCubit(
            getFavoritesUseCase:
            GetFavoritesUseCase(repository),

            favoritesRepository:
            repository,

            initialTab: type,
          );

          try {
            expect(
              initialCubit.state.selectedTab,
              type,
            );
          } finally {
            await initialCubit.close();
          }
        },
      );
    }
  });

  // ==========================================================
  // Loading and filtering.
  // ==========================================================

  group('FavoritesCubit loading and filtering', () {
    test('loads all favorites', () async {
      await loadFavorites();

      expect(
        cubit.state.allFavorites,
        [_food, _recipe, _meal],
      );

      expect(
        cubit.state.isLoading,
        isFalse,
      );
    });

    test('food tab only shows food', () async {
      await loadFavorites();

      expect(
        cubit.state.visibleFavorites,
        [_food],
      );
    });

    test('recipe tab only shows recipes', () async {
      await loadFavorites();

      cubit.selectTab(FavoriteType.recipe);

      expect(
        cubit.state.visibleFavorites,
        [_recipe],
      );
    });

    test('meal tab only shows meals', () async {
      await loadFavorites();

      cubit.selectTab(FavoriteType.meal);

      expect(
        cubit.state.visibleFavorites,
        [_meal],
      );
    });

    test('changing tab does not reload storage',
            () async {
          await loadFavorites();

          final reads = repository.readCalls;

          cubit.selectTab(FavoriteType.recipe);

          cubit.selectTab(FavoriteType.meal);

          cubit.selectTab(FavoriteType.food);

          expect(
            repository.readCalls,
            reads,
          );
        });

    test('selecting the same tab does not emit',
            () async {
          await loadFavorites();

          final states = <Object>[];

          final subscription =
          cubit.stream.listen(states.add);

          try {
            cubit.selectTab(FavoriteType.food);

            await flushUpdates();

            expect(states, isEmpty);
          } finally {
            await subscription.cancel();
          }
        });

    test('reload preserves selected tab', () async {
      await loadFavorites();

      cubit.selectTab(FavoriteType.meal);

      await cubit.loadFavorites();

      expect(
        cubit.state.selectedTab,
        FavoriteType.meal,
      );

      expect(
        cubit.state.visibleFavorites,
        [_meal],
      );
    });

    test('loaded favorites cannot be mutated',
            () async {
          await loadFavorites();

          expect(
                () => cubit.state.allFavorites.clear(),
            throwsUnsupportedError,
          );
        });
  });

  // ==========================================================
  // Live updates.
  // ==========================================================

  group('FavoritesCubit live synchronization', () {
    test('external additions update visible items',
            () async {
          await cubit.loadFavorites();

          repository.publish([_food]);

          await flushUpdates();

          expect(
            cubit.state.visibleFavorites,
            [_food],
          );
        });

    test('external removal updates visible items',
            () async {
          await loadFavorites();

          repository.publish([
            _recipe,
            _meal,
          ]);

          await flushUpdates();

          expect(
            cubit.state.visibleFavorites,
            isEmpty,
          );

          expect(
            cubit.state.allFavorites.length,
            2,
          );
        });

    test('live updates preserve the selected tab',
            () async {
          await loadFavorites();

          cubit.selectTab(FavoriteType.recipe);

          repository.publish([
            _food,
            _recipe,
            _meal,
            _sameIdMeal,
          ]);

          await flushUpdates();

          expect(
            cubit.state.selectedTab,
            FavoriteType.recipe,
          );

          expect(
            cubit.state.visibleFavorites,
            [_recipe],
          );
        });

    test('new stream data overrides delayed initial read',
            () async {
          final gate =
          Completer<List<FavoriteItemEntity>>();

          repository.readGate = gate;

          final operation = cubit.loadFavorites();

          await repository.readStarted.future
              .timeout(_timeout);

          repository.publish([
            _food,
            _meal,
          ]);

          await flushUpdates();

          gate.complete([_recipe]);

          await operation;

          expect(
            cubit.state.allFavorites,
            [_food, _meal],
          );
        });

    test('late read failure preserves live data',
            () async {
          final gate =
          Completer<List<FavoriteItemEntity>>();

          repository.readGate = gate;

          final operation = cubit.loadFavorites();

          await repository.readStarted.future
              .timeout(_timeout);

          repository.publish([_food]);

          await flushUpdates();

          gate.completeError(
            StateError('Late read failure.'),
          );

          await operation;

          expect(
            cubit.state.allFavorites,
            [_food],
          );

          expect(
            cubit.state.errorMessage,
            isNull,
          );
        });

    test('published favorites are immutable',
            () async {
          await cubit.loadFavorites();

          repository.publish([_food]);

          await flushUpdates();

          expect(
                () => cubit.state.allFavorites.clear(),
            throwsUnsupportedError,
          );
        });
  });

  // ==========================================================
  // Favorite removal.
  // ==========================================================

  group('FavoritesCubit removal', () {
    test('removes selected food', () async {
      await loadFavorites();

      await cubit.removeFavorite(_food);

      await flushUpdates();

      expect(
        cubit.state.allFavorites,
        [_recipe, _meal],
      );

      expect(repository.removeCalls, 1);
    });

    test('removes selected recipe', () async {
      await loadFavorites();

      await cubit.removeFavorite(_recipe);

      await flushUpdates();

      expect(
        cubit.state.allFavorites,
        [_food, _meal],
      );
    });

    test('removes selected meal', () async {
      await loadFavorites();

      await cubit.removeFavorite(_meal);

      await flushUpdates();

      expect(
        cubit.state.allFavorites,
        [_food, _recipe],
      );
    });

    test('preserves other favorite types with same ID',
            () async {
          repository.items.addAll([
            _food,
            _sameIdMeal,
          ]);

          await cubit.loadFavorites();

          await cubit.removeFavorite(_food);

          await flushUpdates();

          expect(
            cubit.state.allFavorites,
            [_sameIdMeal],
          );
        });

    test('rejects empty ID without repository write',
            () async {
          await loadFavorites();

          await cubit.removeFavorite(_emptyId);

          expect(repository.removeCalls, 0);
        });

    test('removal preserves selected tab', () async {
      await loadFavorites();

      cubit.selectTab(FavoriteType.recipe);

      await cubit.removeFavorite(_recipe);

      await flushUpdates();

      expect(
        cubit.state.selectedTab,
        FavoriteType.recipe,
      );

      expect(
        cubit.state.visibleFavorites,
        isEmpty,
      );
    });
  });

  // ==========================================================
  // Duplicate operations.
  // ==========================================================

  group('FavoritesCubit concurrency', () {
    test('blocks repeated removal of same favorite',
            () async {
          await loadFavorites();

          final gate = Completer<void>();

          repository.removeGate = gate;

          final first =
          cubit.removeFavorite(_food);

          await repository.removeStarted.future
              .timeout(_timeout);

          expect(
            cubit.isRemoving(_food),
            isTrue,
          );

          await cubit.removeFavorite(_food);

          expect(repository.removeCalls, 1);

          gate.complete();

          await first;

          await flushUpdates();

          expect(
            cubit.isRemoving(_food),
            isFalse,
          );
        });

    test('allows removing different favorites',
            () async {
          await loadFavorites();

          final gate = Completer<void>();

          repository.removeGate = gate;

          final first =
          cubit.removeFavorite(_food);

          final second =
          cubit.removeFavorite(_recipe);

          expect(repository.removeCalls, 2);

          expect(
            cubit.isRemoving(_food),
            isTrue,
          );

          expect(
            cubit.isRemoving(_recipe),
            isTrue,
          );

          gate.complete();

          await Future.wait([
            first,
            second,
          ]);

          await flushUpdates();

          expect(
            cubit.state.allFavorites,
            [_meal],
          );
        });

    test('removal identity includes favorite type',
            () async {
          repository.items.addAll([
            _food,
            _sameIdMeal,
          ]);

          await cubit.loadFavorites();

          final gate = Completer<void>();

          repository.removeGate = gate;

          final first =
          cubit.removeFavorite(_food);

          expect(
            cubit.isRemoving(_food),
            isTrue,
          );

          expect(
            cubit.isRemoving(_sameIdMeal),
            isFalse,
          );

          final second =
          cubit.removeFavorite(_sameIdMeal);

          expect(repository.removeCalls, 2);

          gate.complete();

          await Future.wait([
            first,
            second,
          ]);
        });

    test('blocks removal while favorites are loading',
            () async {
          final gate =
          Completer<List<FavoriteItemEntity>>();

          repository.readGate = gate;

          final operation =
          cubit.loadFavorites();

          await repository.readStarted.future
              .timeout(_timeout);

          expect(
            cubit.state.isLoading,
            isTrue,
          );

          await cubit.removeFavorite(_food);

          expect(repository.removeCalls, 0);

          gate.complete([_food]);

          await operation;
        });

    test('isRemoving resets after repository failure',
            () async {
          await loadFavorites();

          repository.failRemove = true;

          await cubit.removeFavorite(_food);

          expect(
            cubit.isRemoving(_food),
            isFalse,
          );
        });
  });

  // ==========================================================
  // Error handling.
  // ==========================================================

  group('FavoritesCubit error handling', () {
    test('handles initial load failure', () async {
      repository.failRead = true;

      await cubit.loadFavorites();

      expect(
        cubit.state.isLoading,
        isFalse,
      );

      expect(
        cubit.state.errorMessage,
        'Failed to load favorites.',
      );

      expect(
        cubit.state.allFavorites,
        isEmpty,
      );
    });

    test('can retry after loading failure', () async {
      repository.failRead = true;

      await cubit.loadFavorites();

      repository.failRead = false;

      repository.items.add(_food);

      await cubit.loadFavorites();

      expect(
        cubit.state.errorMessage,
        isNull,
      );

      expect(
        cubit.state.allFavorites,
        [_food],
      );
    });

    test('handles favorites stream failure',
            () async {
          await loadFavorites();

          repository.publishError();

          await flushUpdates();

          expect(
            cubit.state.errorMessage,
            'Failed to load favorites.',
          );

          expect(
            cubit.state.isLoading,
            isFalse,
          );
        });

    test('recovers after a new successful stream update',
            () async {
          await loadFavorites();

          repository.publishError();

          await flushUpdates();

          repository.publish([_recipe]);

          await flushUpdates();

          expect(
            cubit.state.errorMessage,
            isNull,
          );

          expect(
            cubit.state.allFavorites,
            [_recipe],
          );
        });

    test('failed removal preserves existing favorites',
            () async {
          await loadFavorites();

          repository.failRemove = true;

          await cubit.removeFavorite(_food);

          expect(
            cubit.state.errorMessage,
            'Failed to remove favorite.',
          );

          expect(
            cubit.state.allFavorites,
            [_food, _recipe, _meal],
          );
        });

    test('removal can be retried after failure',
            () async {
          await loadFavorites();

          repository.failRemove = true;

          await cubit.removeFavorite(_food);

          repository.failRemove = false;

          await cubit.removeFavorite(_food);

          await flushUpdates();

          expect(
            cubit.state.errorMessage,
            isNull,
          );

          expect(
            cubit.state.allFavorites,
            [_recipe, _meal],
          );
        });
  });

  // ==========================================================
  // Lifecycle protection.
  // ==========================================================

  group('FavoritesCubit lifecycle', () {
    test('closed cubit rejects loading', () async {
      await cubit.close();

      await cubit.loadFavorites();

      expect(repository.readCalls, 0);
    });

    test('closed cubit rejects removal', () async {
      await loadFavorites();

      await cubit.close();

      await cubit.removeFavorite(_food);

      expect(repository.removeCalls, 0);
    });

    test('closed cubit rejects tab changes', () async {
      await cubit.close();

      cubit.selectTab(FavoriteType.meal);

      expect(
        cubit.state.selectedTab,
        FavoriteType.food,
      );
    });

    test('ignores late read after closing',
            () async {
          final gate =
          Completer<List<FavoriteItemEntity>>();

          repository.readGate = gate;

          final operation =
          cubit.loadFavorites();

          await repository.readStarted.future
              .timeout(_timeout);

          await cubit.close();

          gate.complete([_food]);

          await operation;

          expect(cubit.isClosed, isTrue);
        });

    test('ignores late removal failure after closing',
            () async {
          await loadFavorites();

          final gate = Completer<void>();

          repository.removeGate = gate;

          repository.failRemove = true;

          final operation =
          cubit.removeFavorite(_food);

          await repository.removeStarted.future
              .timeout(_timeout);

          await cubit.close();

          gate.complete();

          await operation;

          expect(cubit.isClosed, isTrue);
        });

    test('ignores stream updates after closing',
            () async {
          await loadFavorites();

          await cubit.close();

          repository.publish([]);

          await flushUpdates();

          expect(
            cubit.state.allFavorites,
            [_food, _recipe, _meal],
          );
        });
  });
}
