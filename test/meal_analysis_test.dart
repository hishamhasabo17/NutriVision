
import 'dart:async';
import 'dart:typed_data';

import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:firebase_auth_mocks/firebase_auth_mocks.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:nutrivision/core/services/auth_session_service.dart';

import 'package:nutrivision/features/food_analysis/domain/entities/food_item_entity.dart';
import 'package:nutrivision/features/food_analysis/domain/entities/recognized_meal.dart';
import 'package:nutrivision/features/food_analysis/domain/entities/analyzed_meal_item.dart';

import 'package:nutrivision/features/food_analysis/domain/repositories/food_repository.dart';
import 'package:nutrivision/features/food_analysis/domain/repositories/meal_recognition_repository.dart';
import 'package:nutrivision/features/food_analysis/domain/services/meal_nutrition_matching_service.dart';

import 'package:nutrivision/features/food_analysis/presentation/cubit/meal_analysis_cubit.dart';
import 'package:nutrivision/features/food_analysis/presentation/cubit/meal_analysis_state.dart';

import 'package:nutrivision/features/meal_tracking/data/datasources/meal_firestore_datasource.dart';
import 'package:nutrivision/features/meal_tracking/domain/entities/meal_entity.dart';

// ============================================================
// Test fixtures.
// ============================================================

const chicken = FoodItemEntity(
  id: 'usda_1001',
  name: 'Grilled Chicken Breast',
  preparation: 'Grilled',
  emoji: '🍗',
  category: 'Chicken',
  servingLabel: '100 g',
  defaultServingGrams: 100,
  caloriesPer100g: 165,
  proteinPer100g: 31,
  carbsPer100g: 0,
  fatPer100g: 3.6,
  source: FoodSource.usda,
  externalId: '1001',
  dataType: 'SR Legacy',
);

const rice = FoodItemEntity(
  id: 'usda_1002',
  name: 'Cooked White Rice',
  preparation: 'Cooked',
  emoji: '🍚',
  category: 'Rice',
  servingLabel: '100 g',
  defaultServingGrams: 100,
  caloriesPer100g: 130,
  proteinPer100g: 2.7,
  carbsPer100g: 28,
  fatPer100g: 0.3,
  source: FoodSource.usda,
  externalId: '1002',
  dataType: 'SR Legacy',
);

const mockFood = FoodItemEntity(
  id: 'mock_food',
  name: 'Mock Food',
  preparation: '',
  emoji: '🍽️',
  category: 'Other',
  servingLabel: '100 g',
  defaultServingGrams: 100,
  caloriesPer100g: 100,
  proteinPer100g: 5,
  carbsPer100g: 10,
  fatPer100g: 4,
);

RecognizedMeal _recognizedMeal({
  double? grams = 150,
}) {
  return RecognizedMeal(
    status: MealRecognitionStatus.recognized,
    foods: [
      RecognizedFood(
        name: 'Chicken',
        searchQuery: 'Grilled chicken breast',
        estimatedGrams: grams,
      ),
    ],
  );
}

// ============================================================
// Controlled recognition repository.
// ============================================================

class _FakeRecognitionRepository
    implements MealRecognitionRepository {
  int calls = 0;

  Future<RecognizedMeal> Function()? handler;

  @override
  Future<RecognizedMeal> recognize({
    required AuthSessionSnapshot session,
    String? description,
    Uint8List? imageBytes,
    String languageCode = 'en',
  }) async {
    calls++;

    final callback = handler;

    if (callback != null) {
      return callback();
    }

    return _recognizedMeal();
  }
}

// ============================================================
// Controlled food repository.
// ============================================================

class _FakeFoodRepository implements FoodRepository {
  int searchCalls = 0;

  List<FoodItemEntity> results = [chicken, rice];

  Future<List<FoodItemEntity>> Function(String)?
  handler;

  @override
  Future<List<FoodItemEntity>> searchFoods({
    String query = '',
    String? category,
    FoodSortBy sortBy = FoodSortBy.relevance,
  }) async {
    searchCalls++;

    final callback = handler;

    if (callback != null) {
      return callback(query);
    }

    return List<FoodItemEntity>.of(results);
  }

  @override
  Future<FoodItemEntity?> getFoodById(
      String id,
      ) async {
    for (final food in results) {
      if (food.id == id) {
        return food;
      }
    }

    return null;
  }

  @override
  Future<FoodItemEntity?> getFoodByBarcode(
      String barcode,
      ) async {
    return null;
  }

  @override
  List<String> getPopularCategories() => [];
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  // ==========================================================
  // Recognition validation.
  // ==========================================================

  group('Meal recognition validation', () {
    test('parses valid food recognition JSON', () {
      final result = RecognizedMeal.fromJson({
        'status': 'recognized',
        'foods': [
          {
            'name': 'Chicken',
            'searchQuery': 'Grilled chicken breast',
            'estimatedGrams': 150,
          },
        ],
      });

      expect(result.hasFoods, isTrue);
      expect(result.foods.single.estimatedGrams, 150);
    });

    test('preserves unknown portion estimates', () {
      final result = RecognizedMeal.fromJson({
        'status': 'recognized',
        'foods': [
          {
            'name': 'Chicken',
            'searchQuery': 'Chicken breast',
            'estimatedGrams': null,
          },
        ],
      });

      expect(
        result.foods.single.estimatedGrams,
        isNull,
      );
    });

    test('rejects negative estimated portions', () {
      expect(
            () => RecognizedFood.fromJson({
          'name': 'Chicken',
          'searchQuery': 'Chicken breast',
          'estimatedGrams': -100,
        }),
        throwsFormatException,
      );
    });

    test('rejects inconsistent recognition status', () {
      expect(
            () => RecognizedMeal.fromJson({
          'status': 'recognized',
          'foods': [],
        }),
        throwsFormatException,
      );
    });

    test('calculates nutrition from selected food data', () {
      final item = AnalyzedMealItem(
        food: chicken,
        grams: 150,
      );

      expect(item.calories, closeTo(247.5, 0.001));
      expect(item.protein, closeTo(46.5, 0.001));
      expect(item.carbs, 0);
      expect(item.fat, closeTo(5.4, 0.001));
    });

    test('rejects invalid confirmed portion', () {
      expect(
            () => AnalyzedMealItem(
          food: chicken,
          grams: double.nan,
        ),
        throwsArgumentError,
      );
    });
  });

  // ==========================================================
  // Recognition and matching workflow.
  // ==========================================================

  group('Meal Analysis Cubit', () {
    late AuthSessionService session;

    late _FakeRecognitionRepository recognition;

    late _FakeFoodRepository foodRepository;

    late MealAnalysisCubit cubit;

    setUp(() {
      session = AuthSessionService.mock();

      recognition = _FakeRecognitionRepository();

      foodRepository = _FakeFoodRepository();

      cubit = MealAnalysisCubit(
        recognitionRepository: recognition,
        matchingService: MealNutritionMatchingService(
          foodRepository: foodRepository,
          authSessionService: session,
        ),
        authSessionService: session,
      );
    });

    tearDown(() async {
      await cubit.close();
      await session.dispose();
    });

    test(
      'rejects empty input without calling recognition',
          () async {
        await cubit.analyze(description: '   ');

        expect(cubit.state.isFailure, isTrue);
        expect(
          cubit.state.error,
          MealAnalysisError.invalidInput,
        );
        expect(recognition.calls, 0);
      },
    );

    test(
      'returns review without selecting nutrition automatically',
          () async {
        await cubit.analyze(
          description: 'Grilled chicken',
        );

        expect(cubit.state.isReview, isTrue);
        expect(cubit.state.entries, hasLength(1));

        expect(
          cubit.state.entries.single.selectedFood,
          isNull,
        );

        expect(cubit.state.canConfirm, isFalse);
        expect(foodRepository.searchCalls, 1);
      },
    );

    test(
      'calculates nutrition after explicit food selection',
          () async {
        await cubit.analyze(
          description: 'Grilled chicken',
        );

        cubit.selectCandidate(
          index: 0,
          foodId: chicken.id,
        );

        expect(cubit.state.canConfirm, isTrue);

        expect(
          cubit.state.totalCalories,
          closeTo(247.5, 0.001),
        );

        cubit.updateGrams(
          index: 0,
          grams: 200,
        );

        expect(cubit.state.totalCalories, 330);
        expect(cubit.state.totalProtein, 62);

        expect(
          cubit.getConfirmedItems().single.grams,
          200,
        );
      },
    );

    test(
      'requires a portion when the estimate is unknown',
          () async {
        recognition.handler = () async =>
            _recognizedMeal(grams: null);

        await cubit.analyze(
          description: 'Chicken',
        );

        cubit.selectCandidate(
          index: 0,
          foodId: chicken.id,
        );

        expect(cubit.state.canConfirm, isFalse);

        cubit.updateGrams(
          index: 0,
          grams: 100,
        );

        expect(cubit.state.canConfirm, isTrue);
      },
    );

    test(
      'rejects food IDs outside the candidate list',
          () async {
        await cubit.analyze(
          description: 'Chicken',
        );

        cubit.selectCandidate(
          index: 0,
          foodId: 'unknown_food',
        );

        expect(
          cubit.state.entries.single.selectedFood,
          isNull,
        );

        expect(cubit.state.canConfirm, isFalse);
      },
    );

    test(
      'filters mock foods and duplicate USDA identities',
          () async {
        foodRepository.results = [
          mockFood,
          chicken,
          chicken,
          rice,
        ];

        await cubit.analyze(
          description: 'Chicken',
        );

        final candidates =
            cubit.state.entries.single.match.candidates;

        expect(
          candidates.map((food) => food.id),
          [chicken.id, rice.id],
        );
      },
    );

    test(
      'reports no food without calling nutrition search',
          () async {
        recognition.handler = () async =>
            RecognizedMeal(
              status: MealRecognitionStatus.noFood,
              foods: const [],
            );

        await cubit.analyze(
          description: 'Empty plate',
        );

        expect(
          cubit.state.error,
          MealAnalysisError.noFood,
        );

        expect(foodRepository.searchCalls, 0);
      },
    );

    test(
      'supports another search after nutrition lookup fails',
          () async {
        foodRepository.handler = (_) async {
          throw StateError('Search unavailable');
        };

        await cubit.analyze(
          description: 'Chicken',
        );

        expect(cubit.state.isReview, isTrue);

        expect(
          cubit.state.entries.single.match.hasFailed,
          isTrue,
        );

        expect(cubit.state.canConfirm, isFalse);

        foodRepository.handler = null;

        await cubit.retryMatch(
          index: 0,
          query: 'Grilled chicken breast',
        );

        expect(
          cubit.state.entries.single.match.hasCandidates,
          isTrue,
        );

        expect(
          cubit.state.entries.single.selectedFood,
          isNull,
        );
      },
    );

    test(
      'excludes unresolved items but rejects an empty meal',
          () async {
        await cubit.analyze(
          description: 'Chicken',
        );

        cubit.setExcluded(
          index: 0,
          excluded: true,
        );

        expect(cubit.state.unresolvedCount, 0);
        expect(cubit.state.selectedItems, isEmpty);
        expect(cubit.state.canConfirm, isFalse);

        cubit.setExcluded(
          index: 0,
          excluded: false,
        );

        expect(cubit.state.unresolvedCount, 1);
      },
    );

    test(
      'prevents overlapping recognition requests',
          () async {
        final pending =
        Completer<RecognizedMeal>();

        recognition.handler = () => pending.future;

        final first = cubit.analyze(
          description: 'Chicken',
        );

        await cubit.analyze(
          description: 'Rice',
        );

        expect(recognition.calls, 1);

        pending.complete(_recognizedMeal());

        await first;

        expect(cubit.state.isReview, isTrue);
      },
    );

    test(
      'discards recognition result after session invalidation',
          () async {
        final pending =
        Completer<RecognizedMeal>();

        recognition.handler = () => pending.future;

        final operation = cubit.analyze(
          description: 'Chicken',
        );

        session.invalidate();

        pending.complete(_recognizedMeal());

        await operation;

        expect(cubit.state.isSessionInvalid, isTrue);
        expect(cubit.state.entries, isEmpty);
        expect(foodRepository.searchCalls, 0);
      },
    );
  });

  // ==========================================================
  // Atomic Firestore meal integration.
  // ==========================================================

  group('Analyzed meal batch persistence', () {
    late FakeFirebaseFirestore firestore;

    late MockFirebaseAuth auth;

    late MealFirestoreDataSource datasource;

    setUp(() {
      firestore = FakeFirebaseFirestore();

      auth = MockFirebaseAuth(
        signedIn: true,
        mockUser: MockUser(
          uid: 'analysis_test_user',
          email: 'analysis@example.com',
        ),
      );

      datasource = MealFirestoreDataSource(
        firestore: firestore,
        auth: auth,
      );
    });

    Future<MealEntity> createInitialMeal() {
      return datasource.createMeal(
        MealEntity(
          id: '',
          name: 'Lunch',
          mealType: 'Lunch',
          timeLabel: '1:00 PM',
          emoji: '🍽️',
          loggedAt: DateTime.utc(2026, 12, 12, 11),
          items: const [
            MealFoodItemEntity(
              food: chicken,
              servingGrams: 100,
            ),
          ],
        ),
      );
    }

    test(
      'adds several foods to the same meal',
          () async {
        final meal = await createInitialMeal();

        await datasource.addFoodsToMeal(
          mealId: meal.id,
          items: const [
            MealFoodItemEntity(
              food: chicken,
              servingGrams: 50,
            ),
            MealFoodItemEntity(
              food: rice,
              servingGrams: 100,
            ),
          ],
        );

        final saved =
        await datasource.getMealById(meal.id);

        expect(saved, isNotNull);
        expect(saved!.items, hasLength(2));

        final savedChicken = saved.items.firstWhere(
              (item) => item.food.id == chicken.id,
        );

        final savedRice = saved.items.firstWhere(
              (item) => item.food.id == rice.id,
        );

        expect(savedChicken.servingGrams, 150);
        expect(savedRice.servingGrams, 100);
      },
    );

    test(
      'rejects invalid batch without partial changes',
          () async {
        final meal = await createInitialMeal();

        await expectLater(
          Future.sync(
                () => datasource.addFoodsToMeal(
              mealId: meal.id,
              items: const [
                MealFoodItemEntity(
                  food: rice,
                  servingGrams: 100,
                ),
                MealFoodItemEntity(
                  food: chicken,
                  servingGrams: -50,
                ),
              ],
            ),
          ),
          throwsArgumentError,
        );

        final saved =
        await datasource.getMealById(meal.id);

        expect(saved, isNotNull);
        expect(saved!.items, hasLength(1));

        expect(
          saved.items.single.food.id,
          chicken.id,
        );

        expect(
          saved.items.single.servingGrams,
          100,
        );
      },
    );
  });
}
