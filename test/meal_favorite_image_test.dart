
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:nutrivision/core/di/injection_container.dart';
import 'package:nutrivision/core/widgets/food_image_widget.dart';

import 'package:nutrivision/features/favorites/presentation/widgets/meal_favorite_image.dart';

import 'package:nutrivision/features/food_analysis/data/datasources/food_mock_datasource.dart';
import 'package:nutrivision/features/food_analysis/domain/entities/food_item_entity.dart';

import 'package:nutrivision/features/meal_tracking/data/datasources/meal_mock_datasource.dart';
import 'package:nutrivision/features/meal_tracking/data/repositories/meal_repository_impl.dart';
import 'package:nutrivision/features/meal_tracking/domain/entities/meal_entity.dart';
import 'package:nutrivision/features/meal_tracking/domain/repositories/meal_repository.dart';
import 'package:nutrivision/features/meal_tracking/domain/usecases/get_meal_details_usecase.dart';

const _tuna = FoodItemEntity(
  id: 'food_test_tuna',
  name: 'Tuna in Water',
  preparation: 'Canned',
  emoji: '🐟',
  category: 'Tuna',
  servingLabel: '100g serving',
  servingUnit: ServingUnit.grams,
  defaultServingGrams: 100,
  caloriesPer100g: 116,
  proteinPer100g: 25,
  carbsPer100g: 0,
  fatPer100g: 1,
  source: FoodSource.mock,
);

const _banana = FoodItemEntity(
  id: 'food_test_banana',
  name: 'Banana',
  preparation: 'Raw',
  emoji: '🍌',
  category: 'Fruits',
  servingLabel: '100g serving',
  servingUnit: ServingUnit.grams,
  defaultServingGrams: 100,
  caloriesPer100g: 89,
  proteinPer100g: 1.1,
  carbsPer100g: 23,
  fatPer100g: 0.3,
  source: FoodSource.mock,
);

const _manualFood = FoodItemEntity(
  id: 'manual_test_food',
  name: 'Tuna',
  preparation: '',
  emoji: '🍎',
  category: 'Other',
  servingLabel: '100g serving',
  servingUnit: ServingUnit.grams,
  defaultServingGrams: 100,
  caloriesPer100g: 120,
  proteinPer100g: 25,
  carbsPer100g: 0,
  fatPer100g: 2,
  source: FoodSource.manual,
);

const _commercialFood = FoodItemEntity(
  id: 'off_test_product',
  name: 'Canned Tuna',
  preparation: '',
  emoji: '🐟',
  category: 'Tuna',
  servingLabel: '100g serving',
  servingUnit: ServingUnit.grams,
  defaultServingGrams: 100,
  caloriesPer100g: 150,
  proteinPer100g: 20,
  carbsPer100g: 0,
  fatPer100g: 5,
  source: FoodSource.openFoodFacts,
);

MealEntity _makeMeal({
  String id = 'test_meal',
  List<MealFoodItemEntity> items = const [
    MealFoodItemEntity(
      food: _tuna,
      servingGrams: 150,
    ),
  ],
}) {
  return MealEntity(
    id: id,
    name: 'Test Meal',
    mealType: 'Snacks',
    timeLabel: '8:00 PM',
    emoji: '🍎',
    items: items,
  );
}

// ============================================================
// Controlled meal repository.
// ============================================================

class _ImageMealRepository extends MealRepositoryImpl {
  final Map<String, MealEntity> meals = {};

  final Map<String, StreamController<MealEntity>>
  _controllers = {};

  int readCalls = 0;

  int watchCalls = 0;

  bool failRead = false;

  bool invalidSession = false;

  _ImageMealRepository()
      : super(
    mockDataSource: MealMockDataSource(
      foodDataSource: FoodMockDataSource(),
    ),
  );

  StreamController<MealEntity> _controllerFor(
      String mealId,
      ) {
    return _controllers.putIfAbsent(
      mealId,
          () => StreamController<MealEntity>.broadcast(),
    );
  }

  @override
  String? captureSession() {
    return 'test_user';
  }

  @override
  void ensureSession(String? expectedUid) {
    if (invalidSession ||
        expectedUid != 'test_user') {
      throw StateError(
        'Invalid test session.',
      );
    }
  }

  @override
  Future<MealEntity?> getMealById(
      String mealId,
      ) async {
    readCalls++;

    if (failRead) {
      throw StateError(
        'Simulated read failure.',
      );
    }

    return meals[mealId];
  }

  @override
  Stream<MealEntity> watchMeal(
      String mealId,
      ) {
    watchCalls++;

    return _controllerFor(mealId).stream;
  }

  void emitMeal(MealEntity meal) {
    meals[meal.id] = meal;

    _controllerFor(meal.id).add(meal);
  }

  void emitError(String mealId) {
    _controllerFor(mealId).addError(
      StateError('Simulated stream failure.'),
    );
  }

  Future<void> dispose() async {
    for (final controller in _controllers.values) {
      await controller.close();
    }

    _controllers.clear();
  }
}

// ============================================================
// Main tests.
// ============================================================

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late _ImageMealRepository repository;

  setUp(() async {
    await sl.reset();

    repository = _ImageMealRepository();

    sl.registerSingleton<MealRepository>(
      repository,
    );

    sl.registerSingleton<GetMealDetailsUseCase>(
      GetMealDetailsUseCase(repository),
    );
  });

  tearDown(() async {
    await repository.dispose();

    await sl.reset();
  });

  Future<void> showImage(
      WidgetTester tester, {
        String mealId = 'test_meal',
        Brightness brightness = Brightness.light,
      }) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData(
          brightness: brightness,
        ),

        home: Scaffold(
          body: Center(
            child: MealFavoriteImage(
              mealId: mealId,
            ),
          ),
        ),
      ),
    );

    await tester.pumpAndSettle();
  }

  FoodImageWidget currentImage(
      WidgetTester tester,
      ) {
    return tester.widget<FoodImageWidget>(
      find.byType(FoodImageWidget),
    );
  }

  // ==========================================================
  // Image resolution.
  // ==========================================================

  group('Meal favorite image resolution', () {
    testWidgets(
      'uses the actual tuna asset',
          (tester) async {
        repository.meals['test_meal'] = _makeMeal();

        await showImage(tester);

        final image = currentImage(tester);

        expect(
          image.assetPath,
          'assets/images/foods/tuna.webp',
        );

        expect(image.emoji, '🐟');
      },
    );

    testWidgets(
      'does not use the meal type apple emoji',
          (tester) async {
        repository.meals['test_meal'] = _makeMeal();

        await showImage(tester);

        expect(
          currentImage(tester).emoji,
          isNot('🍎'),
        );
      },
    );

    testWidgets(
      'uses the first food for multiple-item meals',
          (tester) async {
        repository.meals['test_meal'] = _makeMeal(
          items: const [
            MealFoodItemEntity(
              food: _banana,
              servingGrams: 100,
            ),
            MealFoodItemEntity(
              food: _tuna,
              servingGrams: 150,
            ),
          ],
        );

        await showImage(tester);

        expect(
          currentImage(tester).assetPath,
          'assets/images/foods/banana.webp',
        );
      },
    );

    testWidgets(
      'keeps the correct image dimensions',
          (tester) async {
        repository.meals['test_meal'] = _makeMeal();

        await showImage(tester);

        final image = currentImage(tester);

        expect(image.width, 54);
        expect(image.height, 54);
        expect(image.borderRadius, 14);
      },
    );

    testWidgets(
      'uses cover fit for generic food',
          (tester) async {
        repository.meals['test_meal'] = _makeMeal();

        await showImage(tester);

        expect(
          currentImage(tester).fit,
          BoxFit.cover,
        );
      },
    );

    testWidgets(
      'uses contain fit for commercial food',
          (tester) async {
        repository.meals['test_meal'] = _makeMeal(
          items: const [
            MealFoodItemEntity(
              food: _commercialFood,
              servingGrams: 100,
            ),
          ],
        );

        await showImage(tester);

        expect(
          currentImage(tester).fit,
          BoxFit.contain,
        );

        expect(
          currentImage(tester).assetPath,
          isNull,
        );

        expect(
          currentImage(tester).emoji,
          '📦',
        );
      },
    );

    testWidgets(
      'does not guess an image for manual food',
          (tester) async {
        repository.meals['test_meal'] = _makeMeal(
          items: const [
            MealFoodItemEntity(
              food: _manualFood,
              servingGrams: 100,
            ),
          ],
        );

        await showImage(tester);

        expect(
          currentImage(tester).assetPath,
          isNull,
        );

        expect(
          currentImage(tester).emoji,
          '🍽️',
        );
      },
    );
  });

  // ==========================================================
  // Safe fallbacks.
  // ==========================================================

  group('Meal favorite image fallbacks', () {
    testWidgets(
      'empty meal uses neutral fallback',
          (tester) async {
        repository.meals['test_meal'] = _makeMeal(
          items: const [],
        );

        await showImage(tester);

        expect(
          currentImage(tester).assetPath,
          isNull,
        );

        expect(
          currentImage(tester).emoji,
          '🍽️',
        );
      },
    );

    testWidgets(
      'missing meal uses neutral fallback',
          (tester) async {
        await showImage(tester);

        expect(
          currentImage(tester).emoji,
          '🍽️',
        );

        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'blank meal ID does not access repository',
          (tester) async {
        await showImage(
          tester,
          mealId: '   ',
        );

        expect(repository.readCalls, 0);

        expect(repository.watchCalls, 0);

        expect(
          currentImage(tester).emoji,
          '🍽️',
        );
      },
    );

    testWidgets(
      'failed initial read uses safe fallback',
          (tester) async {
        repository.failRead = true;

        await showImage(tester);

        expect(
          currentImage(tester).emoji,
          '🍽️',
        );

        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'stream error uses safe fallback',
          (tester) async {
        repository.meals['test_meal'] = _makeMeal();

        await showImage(tester);

        repository.emitError('test_meal');

        await tester.pumpAndSettle();

        expect(
          currentImage(tester).emoji,
          '🍽️',
        );

        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'missing dependency uses safe fallback',
          (tester) async {
        await sl.reset();

        await showImage(tester);

        expect(
          currentImage(tester).emoji,
          '🍽️',
        );

        expect(tester.takeException(), isNull);
      },
    );
  });

  // ==========================================================
  // Live updates and identity.
  // ==========================================================

  group('Meal favorite image synchronization', () {
    testWidgets(
      'updates image when the primary food changes',
          (tester) async {
        repository.meals['test_meal'] = _makeMeal();

        await showImage(tester);

        expect(
          currentImage(tester).assetPath,
          'assets/images/foods/tuna.webp',
        );

        repository.emitMeal(
          _makeMeal(
            items: const [
              MealFoodItemEntity(
                food: _banana,
                servingGrams: 100,
              ),
            ],
          ),
        );

        await tester.pumpAndSettle();

        expect(
          currentImage(tester).assetPath,
          'assets/images/foods/banana.webp',
        );
      },
    );

    testWidgets(
      'clears food image when meal becomes empty',
          (tester) async {
        repository.meals['test_meal'] = _makeMeal();

        await showImage(tester);

        repository.emitMeal(
          _makeMeal(items: const []),
        );

        await tester.pumpAndSettle();

        expect(
          currentImage(tester).assetPath,
          isNull,
        );

        expect(
          currentImage(tester).emoji,
          '🍽️',
        );
      },
    );

    testWidgets(
      'rebuild does not repeat repository reads',
          (tester) async {
        repository.meals['test_meal'] = _makeMeal();

        await showImage(tester);

        await showImage(tester);

        expect(repository.readCalls, 1);

        expect(repository.watchCalls, 1);
      },
    );

    testWidgets(
      'changing meal ID loads the correct image',
          (tester) async {
        repository.meals['test_meal'] = _makeMeal();

        repository.meals['another_meal'] = _makeMeal(
          id: 'another_meal',
          items: const [
            MealFoodItemEntity(
              food: _banana,
              servingGrams: 100,
            ),
          ],
        );

        await showImage(tester);

        await showImage(
          tester,
          mealId: 'another_meal',
        );

        expect(
          currentImage(tester).assetPath,
          'assets/images/foods/banana.webp',
        );

        expect(repository.readCalls, 2);
      },
    );

    testWidgets(
      'invalid session prevents showing old food image',
          (tester) async {
        repository.meals['test_meal'] = _makeMeal();

        await showImage(tester);

        repository.invalidSession = true;

        repository.emitMeal(_makeMeal());

        await tester.pumpAndSettle();

        expect(
          currentImage(tester).assetPath,
          isNull,
        );

        expect(
          currentImage(tester).emoji,
          '🍽️',
        );
      },
    );
  });

  // ==========================================================
  // Appearance and lifecycle.
  // ==========================================================

  group('Meal favorite image appearance', () {
    testWidgets(
      'renders correct image in dark mode',
          (tester) async {
        repository.meals['test_meal'] = _makeMeal();

        await showImage(
          tester,
          brightness: Brightness.dark,
        );

        expect(
          currentImage(tester).assetPath,
          'assets/images/foods/tuna.webp',
        );

        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'disposing image ignores later stream updates',
          (tester) async {
        repository.meals['test_meal'] = _makeMeal();

        await showImage(tester);

        await tester.pumpWidget(
          const SizedBox.shrink(),
        );

        repository.emitMeal(_makeMeal());

        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
      },
    );
  });
}
