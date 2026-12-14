
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:nutrivision/core/di/injection_container.dart';

import 'package:nutrivision/features/favorites/domain/entities/favorite_item_entity.dart';
import 'package:nutrivision/features/favorites/domain/repositories/favorites_repository.dart';
import 'package:nutrivision/features/favorites/domain/usecases/toggle_favorite_usecase.dart';

import 'package:nutrivision/features/food_analysis/data/datasources/food_mock_datasource.dart';

import 'package:nutrivision/features/meal_tracking/data/datasources/meal_mock_datasource.dart';
import 'package:nutrivision/features/meal_tracking/data/repositories/meal_repository_impl.dart';
import 'package:nutrivision/features/meal_tracking/domain/entities/meal_entity.dart';
import 'package:nutrivision/features/meal_tracking/domain/mappers/meal_favorite_mapper.dart';
import 'package:nutrivision/features/meal_tracking/domain/usecases/get_meal_details_usecase.dart';
import 'package:nutrivision/features/meal_tracking/domain/usecases/update_meal_usecase.dart';
import 'package:nutrivision/features/meal_tracking/presentation/cubit/meal_details_cubit.dart';
import 'package:nutrivision/features/meal_tracking/presentation/screens/meal_details_screen.dart';

import 'package:nutrivision/l10n/app_localizations.dart';

// ============================================================
// In-memory favorites repository.
// ============================================================

class _TestFavoritesRepository
    implements FavoritesRepository {
  final List<FavoriteItemEntity> _items = [];

  final _controller =
  StreamController<List<FavoriteItemEntity>>.broadcast();

  int toggleCalls = 0;
  int cleanupCalls = 0;

  bool failToggle = false;
  bool failCleanup = false;

  Completer<void>? toggleGate;

  void _notify() {
    if (!_controller.isClosed) {
      _controller.add(
        List.unmodifiable(_items),
      );
    }
  }

  @override
  Future<List<FavoriteItemEntity>> getFavorites() async {
    return List.unmodifiable(_items);
  }

  @override
  Stream<List<FavoriteItemEntity>> watchFavorites() {
    return _controller.stream;
  }

  @override
  Future<bool> isFavorite({
    required String id,
    required FavoriteType type,
  }) async {
    return _items.any(
          (item) =>
      item.id == id &&
          item.type == type,
    );
  }

  @override
  Future<bool> toggleFavorite(
      FavoriteItemEntity item,
      ) async {
    toggleCalls++;

    final gate = toggleGate;

    if (gate != null) {
      await gate.future;
    }

    if (failToggle) {
      throw StateError(
        'Simulated favorite failure.',
      );
    }

    final index = _items.indexWhere(
          (existing) =>
      existing.id == item.id &&
          existing.type == item.type,
    );

    if (index >= 0) {
      _items.removeAt(index);
      _notify();
      return false;
    }

    _items.add(item);
    _notify();

    return true;
  }

  @override
  Future<void> removeFavorite({
    required String id,
    required FavoriteType type,
  }) async {
    cleanupCalls++;

    if (failCleanup) {
      throw StateError(
        'Simulated cleanup failure.',
      );
    }

    _items.removeWhere(
          (item) =>
      item.id == id &&
          item.type == type,
    );

    _notify();
  }

  Future<void> dispose() async {
    await _controller.close();
  }
}

// ============================================================
// Controlled meal repository.
// ============================================================

class _TestMealRepository
    extends MealRepositoryImpl {
  int deleteCalls = 0;

  bool failDelete = false;

  Completer<void>? deleteGate;

  _TestMealRepository({
    required super.mockDataSource,
  });

  @override
  Future<void> deleteMeal(String mealId) async {
    deleteCalls++;

    final gate = deleteGate;

    if (gate != null) {
      await gate.future;
    }

    if (failDelete) {
      throw StateError(
        'Simulated deletion failure.',
      );
    }

    await super.deleteMeal(mealId);
  }
}

// ============================================================
// Main tests.
// ============================================================

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late _TestMealRepository mealRepository;

  late _TestFavoritesRepository favoritesRepository;

  late MealDetailsCubit cubit;

  late MealEntity meal;

  setUp(() async {
    await sl.reset();

    mealRepository = _TestMealRepository(
      mockDataSource: MealMockDataSource(
        foodDataSource: FoodMockDataSource(),
      ),
    );

    favoritesRepository =
        _TestFavoritesRepository();

    meal = (await mealRepository.getMealById(
      MealMockDataSource.defaultMealId,
    ))!;

    cubit = MealDetailsCubit(
      getMealDetailsUseCase:
      GetMealDetailsUseCase(
        mealRepository,
      ),

      updateMealUseCase:
      UpdateMealUseCase(
        mealRepository,
      ),

      favoritesRepository:
      favoritesRepository,

      toggleFavoriteUseCase:
      ToggleFavoriteUseCase(
        favoritesRepository,
      ),
    );

    sl.registerFactory<MealDetailsCubit>(
          () => cubit,
    );
  });

  tearDown(() async {
    final favoriteGate =
        favoritesRepository.toggleGate;

    if (favoriteGate != null &&
        !favoriteGate.isCompleted) {
      favoriteGate.complete();
    }

    final deleteGate =
        mealRepository.deleteGate;

    if (deleteGate != null &&
        !deleteGate.isCompleted) {
      deleteGate.complete();
    }

    if (!cubit.isClosed) {
      await cubit.close();
    }

    await favoritesRepository.dispose();

    await sl.reset();
  });

  // ==========================================================
  // Widget helpers.
  // ==========================================================

  Future<void> openMeal(
      WidgetTester tester, {
        Locale locale = const Locale('en'),
        Brightness brightness = Brightness.light,
      }) async {
    await tester.pumpWidget(
      MaterialApp(
        locale: locale,

        localizationsDelegates:
        AppLocalizations.localizationsDelegates,

        supportedLocales:
        AppLocalizations.supportedLocales,

        theme: ThemeData(
          brightness: brightness,
        ),

        home: Builder(
          builder: (context) {
            return Scaffold(
              body: Center(
                child: ElevatedButton(
                  onPressed: () {
                    Navigator.of(context).push<void>(
                      MaterialPageRoute<void>(
                        builder: (_) =>
                            MealDetailsScreen(
                              mealId: meal.id,
                            ),
                      ),
                    );
                  },

                  child: const Text('Open Meal'),
                ),
              ),
            );
          },
        ),
      ),
    );

    await tester.pumpAndSettle();

    await tester.tap(
      find.text('Open Meal'),
    );

    await tester.pumpAndSettle();
  }

  AppLocalizations localizations(
      WidgetTester tester,
      ) {
    return AppLocalizations.of(
      tester.element(
        find.byType(MealDetailsScreen),
      ),
    );
  }

  Future<void> tapVisible(
      WidgetTester tester,
      Finder finder,
      ) async {
    await tester.ensureVisible(finder);
    await tester.pumpAndSettle();
    await tester.tap(finder);
    await tester.pumpAndSettle();
  }

  Finder favoriteButton() {
    return find.byIcon(
      Icons.favorite_border_rounded,
    );
  }

  Finder savedFavoriteButton() {
    return find.byIcon(
      Icons.favorite_rounded,
    );
  }

  Finder deleteButton() {
    return find.widgetWithText(
      OutlinedButton,
      'Delete Meal',
    );
  }

  Finder confirmDeleteButton() {
    return find.widgetWithText(
      FilledButton,
      'Delete',
    );
  }

  Future<bool> isSaved() {
    return favoritesRepository.isFavorite(
      id: meal.id,
      type: FavoriteType.meal,
    );
  }

  // ==========================================================
  // Initial screen.
  // ==========================================================

  group('Meal actions initial UI', () {
    testWidgets(
      'renders favorite button',
          (tester) async {
        await openMeal(tester);

        expect(
          favoriteButton(),
          findsOneWidget,
        );

        expect(
          tester.takeException(),
          isNull,
        );
      },
    );

    testWidgets(
      'renders delete meal button',
          (tester) async {
        await openMeal(tester);

        expect(
          deleteButton(),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      'preserves edit and change serving actions',
          (tester) async {
        await openMeal(tester);

        final l10n = localizations(tester);

        expect(
          find.text(l10n.editMeal),
          findsWidgets,
        );

        expect(
          find.text(l10n.changeServing),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      'shows saved heart for existing favorite',
          (tester) async {
        await favoritesRepository.toggleFavorite(
          MealFavoriteMapper.fromMeal(meal),
        );

        await openMeal(tester);

        expect(
          savedFavoriteButton(),
          findsOneWidget,
        );

        expect(
          favoriteButton(),
          findsNothing,
        );
      },
    );
  });

  // ==========================================================
  // Favorite actions.
  // ==========================================================

  group('Meal favorite UI actions', () {
    testWidgets(
      'favorite button saves the meal',
          (tester) async {
        await openMeal(tester);

        await tapVisible(
          tester,
          favoriteButton(),
        );

        expect(await isSaved(), isTrue);

        expect(
          savedFavoriteButton(),
          findsOneWidget,
        );

        expect(
          favoritesRepository.toggleCalls,
          1,
        );
      },
    );

    testWidgets(
      'saved heart removes the favorite',
          (tester) async {
        await openMeal(tester);

        await tapVisible(
          tester,
          favoriteButton(),
        );

        await tapVisible(
          tester,
          savedFavoriteButton(),
        );

        expect(await isSaved(), isFalse);

        expect(
          favoriteButton(),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      'external favorite addition updates UI',
          (tester) async {
        await openMeal(tester);

        await favoritesRepository.toggleFavorite(
          MealFavoriteMapper.fromMeal(meal),
        );

        await tester.pumpAndSettle();

        expect(
          savedFavoriteButton(),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      'external favorite removal updates UI',
          (tester) async {
        await favoritesRepository.toggleFavorite(
          MealFavoriteMapper.fromMeal(meal),
        );

        await openMeal(tester);

        await favoritesRepository.removeFavorite(
          id: meal.id,
          type: FavoriteType.meal,
        );

        await tester.pumpAndSettle();

        expect(
          favoriteButton(),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      'failed favorite write keeps heart unchanged',
          (tester) async {
        await openMeal(tester);

        favoritesRepository.failToggle = true;

        await tapVisible(
          tester,
          favoriteButton(),
        );

        expect(await isSaved(), isFalse);

        expect(
          favoriteButton(),
          findsOneWidget,
        );

        expect(
          find.byType(SnackBar),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      'repeated taps do not duplicate favorite writes',
          (tester) async {
        await openMeal(tester);

        final gate = Completer<void>();

        favoritesRepository.toggleGate = gate;

        await tester.ensureVisible(
          favoriteButton(),
        );

        await tester.pumpAndSettle();

        await tester.tap(
          favoriteButton(),
        );

        await tester.pump();

        expect(
          cubit.state.isTogglingFavorite,
          isTrue,
        );

        await tester.tap(
          favoriteButton(),
          warnIfMissed: false,
        );

        await tester.pump();

        expect(
          favoritesRepository.toggleCalls,
          1,
        );

        gate.complete();

        await tester.pumpAndSettle();

        expect(await isSaved(), isTrue);
      },
    );
  });

  // ==========================================================
  // Delete confirmation.
  // ==========================================================

  group('Meal deletion confirmation', () {
    testWidgets(
      'delete button opens confirmation dialog',
          (tester) async {
        await openMeal(tester);

        await tapVisible(
          tester,
          deleteButton(),
        );

        expect(
          find.byType(AlertDialog),
          findsOneWidget,
        );

        expect(
          confirmDeleteButton(),
          findsOneWidget,
        );

        expect(
          mealRepository.deleteCalls,
          0,
        );
      },
    );

    testWidgets(
      'cancel closes dialog without deleting meal',
          (tester) async {
        await openMeal(tester);

        await tapVisible(
          tester,
          deleteButton(),
        );

        await tester.tap(
          find.widgetWithText(
            TextButton,
            'Cancel',
          ),
        );

        await tester.pumpAndSettle();

        expect(
          find.byType(AlertDialog),
          findsNothing,
        );

        expect(
          mealRepository.deleteCalls,
          0,
        );

        expect(
          await mealRepository.getMealById(
            meal.id,
          ),
          isNotNull,
        );
      },
    );

    testWidgets(
      'confirm deletes meal and returns to previous route',
          (tester) async {
        await openMeal(tester);

        await tapVisible(
          tester,
          deleteButton(),
        );

        await tester.tap(
          confirmDeleteButton(),
        );

        await tester.pumpAndSettle();

        expect(
          mealRepository.deleteCalls,
          1,
        );

        expect(
          await mealRepository.getMealById(
            meal.id,
          ),
          isNull,
        );

        expect(
          find.byType(MealDetailsScreen),
          findsNothing,
        );

        expect(
          find.text('Open Meal'),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      'confirmed deletion removes saved favorite',
          (tester) async {
        await favoritesRepository.toggleFavorite(
          MealFavoriteMapper.fromMeal(meal),
        );

        await openMeal(tester);

        await tapVisible(
          tester,
          deleteButton(),
        );

        await tester.tap(
          confirmDeleteButton(),
        );

        await tester.pumpAndSettle();

        expect(await isSaved(), isFalse);

        expect(
          favoritesRepository.cleanupCalls,
          1,
        );
      },
    );

    testWidgets(
      'failed deletion keeps details screen visible',
          (tester) async {
        await openMeal(tester);

        mealRepository.failDelete = true;

        await tapVisible(
          tester,
          deleteButton(),
        );

        await tester.tap(
          confirmDeleteButton(),
        );

        await tester.pumpAndSettle();

        expect(
          find.byType(MealDetailsScreen),
          findsOneWidget,
        );

        expect(
          await mealRepository.getMealById(
            meal.id,
          ),
          isNotNull,
        );

        expect(
          find.text(
            'Unable to confirm meal deletion.',
          ),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      'cleanup failure displays a warning',
          (tester) async {
        await favoritesRepository.toggleFavorite(
          MealFavoriteMapper.fromMeal(meal),
        );

        favoritesRepository.failCleanup = true;

        await openMeal(tester);

        await tapVisible(
          tester,
          deleteButton(),
        );

        await tester.tap(
          confirmDeleteButton(),
        );

        await tester.pumpAndSettle();

        expect(
          await mealRepository.getMealById(
            meal.id,
          ),
          isNull,
        );

        expect(await isSaved(), isTrue);

        expect(
          find.text(
            'Meal deleted, but favorite cleanup failed.',
          ),
          findsOneWidget,
        );
      },
    );
  });

  // ==========================================================
  // Busy operation protection.
  // ==========================================================

  group('Meal actions busy protection', () {
    testWidgets(
      'delete button is disabled during favorite write',
          (tester) async {
        await openMeal(tester);

        final gate = Completer<void>();

        favoritesRepository.toggleGate = gate;

        await tester.ensureVisible(
          favoriteButton(),
        );

        await tester.pumpAndSettle();

        await tester.tap(
          favoriteButton(),
        );

        await tester.pump();

        final button =
        tester.widget<OutlinedButton>(
          deleteButton(),
        );

        expect(button.onPressed, isNull);

        expect(
          mealRepository.deleteCalls,
          0,
        );

        gate.complete();

        await tester.pumpAndSettle();
      },
    );

    testWidgets(
      'delete button is disabled during deletion',
          (tester) async {
        await openMeal(tester);

        final gate = Completer<void>();

        mealRepository.deleteGate = gate;

        await tapVisible(
          tester,
          deleteButton(),
        );

        await tester.tap(
          confirmDeleteButton(),
        );

        await tester.pump();

        await tester.pump(
          const Duration(milliseconds: 400),
        );

        expect(
          cubit.state.isDeleting,
          isTrue,
        );

        final button =
        tester.widget<OutlinedButton>(
          deleteButton(),
        );

        expect(button.onPressed, isNull);

        expect(
          mealRepository.deleteCalls,
          1,
        );

        gate.complete();

        await tester.pumpAndSettle();
      },
    );
  });

  // ==========================================================
  // Localization and appearance.
  // ==========================================================

  group('Meal actions localization', () {
    testWidgets(
      'Arabic screen renders meal deletion action',
          (tester) async {
        await openMeal(
          tester,
          locale: const Locale('ar'),
        );

        expect(
          find.widgetWithText(
            OutlinedButton,
            'حذف الوجبة',
          ),
          findsOneWidget,
        );

        expect(
          tester.takeException(),
          isNull,
        );
      },
    );

    testWidgets(
      'Arabic delete dialog supports cancellation',
          (tester) async {
        await openMeal(
          tester,
          locale: const Locale('ar'),
        );

        await tapVisible(
          tester,
          find.widgetWithText(
            OutlinedButton,
            'حذف الوجبة',
          ),
        );

        expect(
          find.widgetWithText(
            FilledButton,
            'حذف',
          ),
          findsOneWidget,
        );

        await tester.tap(
          find.widgetWithText(
            TextButton,
            'إلغاء',
          ),
        );

        await tester.pumpAndSettle();

        expect(
          mealRepository.deleteCalls,
          0,
        );
      },
    );

    testWidgets(
      'meal actions render in dark mode',
          (tester) async {
        await openMeal(
          tester,
          brightness: Brightness.dark,
        );

        expect(
          favoriteButton(),
          findsOneWidget,
        );

        expect(
          deleteButton(),
          findsOneWidget,
        );

        expect(
          tester.takeException(),
          isNull,
        );
      },
    );
  });
}
