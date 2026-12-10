
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:nutrivision/features/food_analysis/data/datasources/food_mock_datasource.dart';
import 'package:nutrivision/features/food_analysis/data/datasources/manual_food_local_datasource.dart';

import 'package:nutrivision/features/food_analysis/data/repositories/food_repository_impl.dart';
import 'package:nutrivision/features/food_analysis/data/repositories/manual_food_repository_impl.dart';

import 'package:nutrivision/features/food_analysis/domain/entities/food_item_entity.dart';
import 'package:nutrivision/features/food_analysis/domain/entities/food_search_page.dart';
import 'package:nutrivision/features/food_analysis/domain/entities/manual_food_input.dart';

// --------------------------------------------------
// Test input helper.
// --------------------------------------------------

ManualFoodInput createInput({
  String name = 'Homemade sandwich',
  String category = 'Other',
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
    category: category,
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

List<FoodItemEntity> manualFoodsOnly(
    List<FoodItemEntity> foods,
    ) {
  return foods.where(
        (food) => food.source == FoodSource.manual,
  ).toList();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late SharedPreferences preferences;

  late FoodMockDataSource mockDataSource;

  late ManualFoodLocalDataSource localDataSource;

  late ManualFoodRepositoryImpl manualRepository;

  late FoodRepositoryImpl repository;

  late String? currentUserId;

  late int nextId;

  const userA = 'manual_search_user_a';

  const userB = 'manual_search_user_b';

  setUp(() async {
    SharedPreferences.setMockInitialValues({});

    preferences =
    await SharedPreferences.getInstance();

    mockDataSource = FoodMockDataSource();

    localDataSource = ManualFoodLocalDataSource(
      preferences: preferences,
    );

    currentUserId = userA;

    nextId = 0;

    manualRepository = ManualFoodRepositoryImpl(
      localDataSource: localDataSource,

      currentUserId: () => currentUserId,

      idGenerator: () => 'manual_search_${++nextId}',
    );

    repository = FoodRepositoryImpl(
      mockDataSource: mockDataSource,

      manualFoodRepository: manualRepository,

      currentManualUserId: () => currentUserId,
    );
  });

  // --------------------------------------------------
  // Manual food identity lookup.
  // --------------------------------------------------

  group('Manual Food Identity Lookup', () {
    test('resolves manual food through unified repository',
            () async {
          final created = await manualRepository.createFood(
            createInput(),
          );

          final restored = await repository.getFoodById(
            created.id,
          );

          expect(restored, isNotNull);

          expect(restored!.id, created.id);

          expect(
            restored.source,
            FoodSource.manual,
          );

          expect(restored.name, created.name);
        });

    test('returns null for unknown manual food',
            () async {
          final food = await repository.getFoodById(
            'manual_unknown_food',
          );

          expect(food, isNull);
        });

    test('preserves exact nutrition during ID lookup',
            () async {
          final created = await manualRepository.createFood(
            createInput(),
          );

          final restored = await repository.getFoodById(
            created.id,
          );

          expect(restored, isNotNull);

          expect(
            restored!.exactCaloriesForGrams(150),
            closeTo(350, 0.000001),
          );

          expect(
            restored.exactProteinForGrams(150),
            closeTo(25, 0.000001),
          );
        });

    test('preserves liquid identity during ID lookup',
            () async {
          final created = await manualRepository.createFood(
            createInput(
              name: 'Homemade drink',
              servingAmount: 250,
              servingUnit: ServingUnit.milliliters,
            ),
          );

          final restored = await repository.getFoodById(
            created.id,
          );

          expect(restored, isNotNull);

          expect(restored!.isLiquid, isTrue);

          expect(
            restored.servingUnit,
            ServingUnit.milliliters,
          );

          expect(restored.defaultServingAmount, 250);
        });

    test('preserves existing mock food lookup',
            () async {
          final food = await repository.getFoodById(
            'food_chicken_breast',
          );

          expect(food, isNotNull);

          expect(
            food!.source,
            FoodSource.mock,
          );
        });
  });

  // --------------------------------------------------
  // Search query matching.
  // --------------------------------------------------

  group('Manual Food Query Matching', () {
    test('finds manual food by exact name', () async {
      final created = await manualRepository.createFood(
        createInput(),
      );

      final results = await repository.searchFoods(
        query: 'Homemade sandwich',
      );

      expect(
        results.any(
              (food) => food.id == created.id,
        ),
        isTrue,
      );
    });

    test('finds manual food by partial name', () async {
      final created = await manualRepository.createFood(
        createInput(),
      );

      final results = await repository.searchFoods(
        query: 'sandwich',
      );

      expect(
        results.any(
              (food) => food.id == created.id,
        ),
        isTrue,
      );
    });

    test('matches manual food case-insensitively',
            () async {
          final created = await manualRepository.createFood(
            createInput(),
          );

          final results = await repository.searchFoods(
            query: 'HOMEMADE SANDWICH',
          );

          expect(
            results.any(
                  (food) => food.id == created.id,
            ),
            isTrue,
          );
        });

    test('trims whitespace from manual search query',
            () async {
          final created = await manualRepository.createFood(
            createInput(),
          );

          final results = await repository.searchFoods(
            query: '   homemade sandwich   ',
          );

          expect(
            results.any(
                  (food) => food.id == created.id,
            ),
            isTrue,
          );
        });

    test('finds manual food using Arabic name',
            () async {
          final created = await manualRepository.createFood(
            createInput(
              name: 'ساندوتش دجاج منزلي',
            ),
          );

          final results = await repository.searchFoods(
            query: 'ساندوتش دجاج منزلي',
          );

          expect(
            results.any(
                  (food) => food.id == created.id,
            ),
            isTrue,
          );
        });

    test('finds manual food using partial Arabic name',
            () async {
          final created = await manualRepository.createFood(
            createInput(
              name: 'وجبة منزلية بالبروتين',
            ),
          );

          final results = await repository.searchFoods(
            query: 'منزلية',
          );

          expect(
            results.any(
                  (food) => food.id == created.id,
            ),
            isTrue,
          );
        });

    test('excludes unrelated manual foods', () async {
      await manualRepository.createFood(
        createInput(
          name: 'Homemade sandwich',
        ),
      );

      final results = await repository.searchFoods(
        query: 'completely_unrelated_query',
      );

      expect(
        manualFoodsOnly(results),
        isEmpty,
      );
    });

    test('finds all matching manual foods', () async {
      await manualRepository.createFood(
        createInput(
          name: 'Homemade sandwich',
        ),
      );

      await manualRepository.createFood(
        createInput(
          name: 'Homemade salad',
        ),
      );

      await manualRepository.createFood(
        createInput(
          name: 'Protein shake',
        ),
      );

      final results = await repository.searchFoods(
        query: 'homemade',
      );

      expect(
        manualFoodsOnly(results),
        hasLength(2),
      );
    });
  });

  // --------------------------------------------------
  // Unified search identity and deduplication.
  // --------------------------------------------------

  group('Manual Food Unified Search', () {
    test('includes manual and mock foods together',
            () async {
          final created = await manualRepository.createFood(
            createInput(
              name: 'Chicken breast',
              category: 'Chicken',
            ),
          );

          final results = await repository.searchFoods(
            query: 'chicken',
          );

          expect(
            results.any(
                  (food) => food.id == created.id,
            ),
            isTrue,
          );

          expect(
            results.any(
                  (food) => food.source == FoodSource.mock,
            ),
            isTrue,
          );
        });

    test('prioritizes matching manual foods by relevance',
            () async {
          final created = await manualRepository.createFood(
            createInput(
              name: 'Chicken breast',
            ),
          );

          final results = await repository.searchFoods(
            query: 'chicken',
            sortBy: FoodSortBy.relevance,
          );

          expect(results, isNotEmpty);

          expect(results.first.id, created.id);
        });

    test('preserves manual foods with identical names',
            () async {
          final first = await manualRepository.createFood(
            createInput(
              name: 'Custom sandwich',
              calories: 300,
            ),
          );

          final second = await manualRepository.createFood(
            createInput(
              name: 'Custom sandwich',
              calories: 450,
            ),
          );

          final results = await repository.searchFoods(
            query: 'Custom sandwich',
          );

          final manualResults = manualFoodsOnly(results);

          expect(manualResults, hasLength(2));

          expect(
            manualResults.map((food) => food.id),
            unorderedEquals([
              first.id,
              second.id,
            ]),
          );
        });

    test('does not replace mock food with same-name manual food',
            () async {
          final created = await manualRepository.createFood(
            createInput(
              name: 'Chicken breast',
            ),
          );

          final results = await repository.searchFoods(
            query: 'chicken breast',
          );

          expect(
            results.any(
                  (food) => food.id == created.id,
            ),
            isTrue,
          );

          expect(
            results.any(
                  (food) =>
              food.id == 'food_chicken_breast',
            ),
            isTrue,
          );
        });

    test('returns unique food IDs in merged results',
            () async {
          await manualRepository.createFood(
            createInput(
              name: 'Chicken breast',
            ),
          );

          await manualRepository.createFood(
            createInput(
              name: 'Chicken sandwich',
            ),
          );

          final results = await repository.searchFoods(
            query: 'chicken',
          );

          final ids = results.map(
                (food) => food.id,
          ).toList();

          expect(
            ids.toSet().length,
            ids.length,
          );
        });
  });

  // --------------------------------------------------
  // Category filtering.
  // --------------------------------------------------

  group('Manual Food Category Filtering', () {
    test('includes manual food in matching category',
            () async {
          final created = await manualRepository.createFood(
            createInput(
              name: 'Custom chicken meal',
              category: 'Chicken',
            ),
          );

          final results = await repository.searchFoods(
            query: 'custom',
            category: 'Chicken',
          );

          expect(
            results.any(
                  (food) => food.id == created.id,
            ),
            isTrue,
          );
        });

    test('excludes manual food from unrelated category',
            () async {
          await manualRepository.createFood(
            createInput(
              name: 'Custom chicken meal',
              category: 'Chicken',
            ),
          );

          final results = await repository.searchFoods(
            query: 'custom',
            category: 'Rice',
          );

          expect(
            manualFoodsOnly(results),
            isEmpty,
          );
        });

    test('matches category without search query',
            () async {
          final created = await manualRepository.createFood(
            createInput(
              name: 'Custom chicken meal',
              category: 'Chicken',
            ),
          );

          final results = await repository.searchFoods(
            category: 'Chicken',
          );

          expect(
            results.any(
                  (food) => food.id == created.id,
            ),
            isTrue,
          );
        });

    test('normalizes category case and whitespace',
            () async {
          final created = await manualRepository.createFood(
            createInput(
              category: 'Chicken',
            ),
          );

          final results = await repository.searchFoods(
            category: '  CHICKEN  ',
          );

          expect(
            results.any(
                  (food) => food.id == created.id,
            ),
            isTrue,
          );
        });

    test('matches manual food by category text',
            () async {
          final created = await manualRepository.createFood(
            createInput(
              name: 'Custom meal',
              category: 'Chicken',
            ),
          );

          final results = await repository.searchFoods(
            query: 'Chicken',
          );

          expect(
            results.any(
                  (food) => food.id == created.id,
            ),
            isTrue,
          );
        });
  });

  // --------------------------------------------------
  // Nutrition sorting.
  // --------------------------------------------------

  group('Manual Food Nutrition Sorting', () {
    test('sorts manual foods by serving calories',
            () async {
          final low = await manualRepository.createFood(
            createInput(
              name: 'Custom low calorie meal',
              calories: 100,
            ),
          );

          final high = await manualRepository.createFood(
            createInput(
              name: 'Custom high calorie meal',
              calories: 500,
            ),
          );

          final results = manualFoodsOnly(
            await repository.searchFoods(
              query: 'custom',
              sortBy: FoodSortBy.calories,
            ),
          );

          expect(
            results.map((food) => food.id),
            orderedEquals([
              high.id,
              low.id,
            ]),
          );
        });

    test('sorts manual foods by serving protein',
            () async {
          final low = await manualRepository.createFood(
            createInput(
              name: 'Custom low protein meal',
              protein: 10,
            ),
          );

          final high = await manualRepository.createFood(
            createInput(
              name: 'Custom high protein meal',
              protein: 40,
            ),
          );

          final results = manualFoodsOnly(
            await repository.searchFoods(
              query: 'custom',
              sortBy: FoodSortBy.protein,
            ),
          );

          expect(
            results.map((food) => food.id),
            orderedEquals([
              high.id,
              low.id,
            ]),
          );
        });

    test('sorts manual foods by serving carbs',
            () async {
          final low = await manualRepository.createFood(
            createInput(
              name: 'Custom low carb meal',
              carbs: 10,
            ),
          );

          final high = await manualRepository.createFood(
            createInput(
              name: 'Custom high carb meal',
              carbs: 60,
            ),
          );

          final results = manualFoodsOnly(
            await repository.searchFoods(
              query: 'custom',
              sortBy: FoodSortBy.carbs,
            ),
          );

          expect(
            results.map((food) => food.id),
            orderedEquals([
              high.id,
              low.id,
            ]),
          );
        });

    test('sorts manual foods by serving fat',
            () async {
          final low = await manualRepository.createFood(
            createInput(
              name: 'Custom low fat meal',
              fat: 2,
            ),
          );

          final high = await manualRepository.createFood(
            createInput(
              name: 'Custom high fat meal',
              fat: 20,
            ),
          );

          final results = manualFoodsOnly(
            await repository.searchFoods(
              query: 'custom',
              sortBy: FoodSortBy.fat,
            ),
          );

          expect(
            results.map((food) => food.id),
            orderedEquals([
              high.id,
              low.id,
            ]),
          );
        });

    test('sorts by serving nutrition instead of per 100g',
            () async {
          final smallerServing =
          await manualRepository.createFood(
            createInput(
              name: 'Custom smaller serving',
              servingAmount: 50,
              calories: 200,
            ),
          );

          final largerServing =
          await manualRepository.createFood(
            createInput(
              name: 'Custom larger serving',
              servingAmount: 300,
              calories: 350,
            ),
          );

          expect(
            smallerServing.caloriesPer100g,
            greaterThan(
              largerServing.caloriesPer100g,
            ),
          );

          final results = manualFoodsOnly(
            await repository.searchFoods(
              query: 'custom',
              sortBy: FoodSortBy.calories,
            ),
          );

          expect(
            results.first.id,
            largerServing.id,
          );
        });

    test('uses exact nutrition before rounding',
            () async {
          final low = await manualRepository.createFood(
            createInput(
              name: 'Custom decimal low',
              servingAmount: 100,
              calories: 100.1,
            ),
          );

          final high = await manualRepository.createFood(
            createInput(
              name: 'Custom decimal high',
              servingAmount: 100,
              calories: 100.4,
            ),
          );

          expect(
            low.defaultCalories,
            high.defaultCalories,
          );

          final results = manualFoodsOnly(
            await repository.searchFoods(
              query: 'custom decimal',
              sortBy: FoodSortBy.calories,
            ),
          );

          expect(
            results.first.id,
            high.id,
          );
        });
  });

  // --------------------------------------------------
  // Featured foods compatibility.
  // --------------------------------------------------

  group('Manual Food Featured Compatibility', () {
    test('does not insert manual foods into default catalog',
            () async {
          await manualRepository.createFood(
            createInput(),
          );

          final results = await repository.searchFoods();

          expect(
            manualFoodsOnly(results),
            isEmpty,
          );

          expect(results, isNotEmpty);
        });

    test('does not insert manual foods into blank search',
            () async {
          await manualRepository.createFood(
            createInput(),
          );

          final results = await repository.searchFoods(
            query: '   ',
          );

          expect(
            manualFoodsOnly(results),
            isEmpty,
          );
        });

    test('preserves existing default catalog results',
            () async {
          final before = await repository.searchFoods();

          await manualRepository.createFood(
            createInput(),
          );

          final after = await repository.searchFoods();

          expect(
            after.map((food) => food.id),
            orderedEquals(
              before.map((food) => food.id),
            ),
          );
        });
  });

  // --------------------------------------------------
  // Paginated search integration.
  // --------------------------------------------------

  group('Manual Food Paginated Search', () {
    test('includes manual food in first search page',
            () async {
          final created = await manualRepository.createFood(
            createInput(),
          );

          final page = await repository.searchFoodsPage(
            query: 'homemade',
          );

          expect(
            page.results.any(
                  (food) => food.id == created.id,
            ),
            isTrue,
          );
        });

    test('preserves manual food nutrition in page results',
            () async {
          final created = await manualRepository.createFood(
            createInput(),
          );

          final page = await repository.searchFoodsPage(
            query: 'homemade',
          );

          final restored = page.results.firstWhere(
                (food) => food.id == created.id,
          );

          expect(
            restored.exactCaloriesForGrams(150),
            closeTo(350, 0.000001),
          );

          expect(
            restored.source,
            FoodSource.manual,
          );
        });

    test('respects category in paginated search',
            () async {
          await manualRepository.createFood(
            createInput(
              category: 'Chicken',
            ),
          );

          final page = await repository.searchFoodsPage(
            query: 'homemade',
            category: 'Rice',
          );

          expect(
            manualFoodsOnly(page.results),
            isEmpty,
          );
        });

    test('respects nutrition sort in paginated search',
            () async {
          final low = await manualRepository.createFood(
            createInput(
              name: 'Custom meal low',
              calories: 100,
            ),
          );

          final high = await manualRepository.createFood(
            createInput(
              name: 'Custom meal high',
              calories: 500,
            ),
          );

          final page = await repository.searchFoodsPage(
            query: 'custom meal',
            sortBy: FoodSortBy.calories,
          );

          final results = manualFoodsOnly(
            page.results,
          );

          expect(
            results.map((food) => food.id),
            orderedEquals([
              high.id,
              low.id,
            ]),
          );
        });

    test('returns no continuation in explicit mock mode',
            () async {
          await manualRepository.createFood(
            createInput(),
          );

          final page = await repository.searchFoodsPage(
            query: 'homemade',
          );

          expect(page.hasMore, isFalse);

          expect(page.nextCursor, isNull);
        });

    test('keeps manual foods out of default featured page',
            () async {
          await manualRepository.createFood(
            createInput(),
          );

          final page = await repository.searchFoodsPage();

          expect(
            manualFoodsOnly(page.results),
            isEmpty,
          );
        });

    test('respects cancelled search requests',
            () async {
          await manualRepository.createFood(
            createInput(),
          );

          final cancellation = FoodSearchCancellation();

          cancellation.cancel();

          await expectLater(
            repository.searchFoodsPage(
              query: 'homemade',
              cancellation: cancellation,
            ),
            throwsA(anything),
          );
        });
  });

  // --------------------------------------------------
  // Account isolation in unified search.
  // --------------------------------------------------

  group('Manual Food Search Account Isolation', () {
    test('does not expose previous account search results',
            () async {
          await manualRepository.createFood(
            createInput(
              name: 'Private homemade food',
            ),
          );

          currentUserId = userB;

          final results = await repository.searchFoods(
            query: 'Private homemade food',
          );

          expect(
            manualFoodsOnly(results),
            isEmpty,
          );
        });

    test('does not resolve previous account manual IDs',
            () async {
          final created = await manualRepository.createFood(
            createInput(),
          );

          currentUserId = userB;

          final restored = await repository.getFoodById(
            created.id,
          );

          expect(restored, isNull);
        });

    test('does not expose manual foods after logout',
            () async {
          await manualRepository.createFood(
            createInput(),
          );

          currentUserId = null;

          final results = await repository.searchFoods(
            query: 'homemade',
          );

          expect(
            manualFoodsOnly(results),
            isEmpty,
          );
        });

    test('does not resolve manual food IDs after logout',
            () async {
          final created = await manualRepository.createFood(
            createInput(),
          );

          currentUserId = null;

          expect(
            await repository.getFoodById(created.id),
            isNull,
          );
        });

    test('restores search results after switching back',
            () async {
          final created = await manualRepository.createFood(
            createInput(),
          );

          currentUserId = userB;

          final otherResults =
          await repository.searchFoods(
            query: 'homemade',
          );

          expect(
            manualFoodsOnly(otherResults),
            isEmpty,
          );

          currentUserId = userA;

          final restoredResults =
          await repository.searchFoods(
            query: 'homemade',
          );

          expect(
            restoredResults.any(
                  (food) => food.id == created.id,
            ),
            isTrue,
          );
        });

    test('isolates manual foods in paginated search',
            () async {
          await manualRepository.createFood(
            createInput(
              name: 'Private homemade meal',
            ),
          );

          currentUserId = userB;

          final page = await repository.searchFoodsPage(
            query: 'Private homemade meal',
          );

          expect(
            manualFoodsOnly(page.results),
            isEmpty,
          );
        });
  });

  // --------------------------------------------------
  // Search refresh and deletion.
  // --------------------------------------------------

  group('Manual Food Search Refresh', () {
    test('finds newly created food on next search',
            () async {
          final before = await repository.searchFoods(
            query: 'unique homemade recipe',
          );

          expect(
            manualFoodsOnly(before),
            isEmpty,
          );

          final created = await manualRepository.createFood(
            createInput(
              name: 'Unique homemade recipe',
            ),
          );

          final after = await repository.searchFoods(
            query: 'unique homemade recipe',
          );

          expect(
            after.any(
                  (food) => food.id == created.id,
            ),
            isTrue,
          );
        });

    test('removes deleted food from subsequent search',
            () async {
          final created = await manualRepository.createFood(
            createInput(),
          );

          await manualRepository.deleteFood(
            created.id,
          );

          final results = await repository.searchFoods(
            query: 'homemade',
          );

          expect(
            results.any(
                  (food) => food.id == created.id,
            ),
            isFalse,
          );
        });

    test('returns null for deleted food ID', () async {
      final created = await manualRepository.createFood(
        createInput(),
      );

      await manualRepository.deleteFood(
        created.id,
      );

      expect(
        await repository.getFoodById(created.id),
        isNull,
      );
    });

    test('finds persisted food after repository recreation',
            () async {
          final created = await manualRepository.createFood(
            createInput(),
          );

          final recreatedLocalDataSource =
          ManualFoodLocalDataSource(
            preferences: preferences,
          );

          final recreatedManualRepository =
          ManualFoodRepositoryImpl(
            localDataSource: recreatedLocalDataSource,

            currentUserId: () => currentUserId,
          );

          final recreatedRepository =
          FoodRepositoryImpl(
            mockDataSource: mockDataSource,

            manualFoodRepository:
            recreatedManualRepository,

            currentManualUserId:
                () => currentUserId,
          );

          final results =
          await recreatedRepository.searchFoods(
            query: 'homemade',
          );

          expect(
            results.any(
                  (food) => food.id == created.id,
            ),
            isTrue,
          );
        });
  });
}
