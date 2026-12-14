import 'dart:math';

import 'package:nutrivision/core/services/auth_session_service.dart';
import 'package:nutrivision/features/ai/data/datasources/ai_datasource.dart';
import 'package:nutrivision/features/ai/data/models/meal_plan_model.dart';
import 'package:nutrivision/features/ai/domain/entities/meal_plan_entity.dart';
import 'package:nutrivision/features/recommendations/data/datasources/recipe_mock_datasource.dart';
import 'package:nutrivision/features/recommendations/data/models/recipe_model.dart';
import 'package:nutrivision/features/recommendations/domain/entities/recipe_entity.dart';
import 'package:nutrivision/features/ai/domain/failures/nutri_ai_failure.dart';
class AiDemoDataSource
    implements
        AiDataSource,
        AiRecommendationSwapDataSource,
        AiTargetedMealSwapDataSource {
  final RecipeMockDataSource _recipes;

  AiDemoDataSource({
    RecipeMockDataSource? recipes,
  }) : _recipes = recipes ?? RecipeMockDataSource();

  static final Random _secureRandom = Random.secure();

  // ==========================================================
  // Alternative demo recipes.
  // ==========================================================

  static const List<RecipeModel> _alternativeRecipes = [
    RecipeModel(
      id: 'demo_salmon_quinoa',
      title: 'Salmon Quinoa Bowl',
      description:
      'Salmon served with quinoa and fresh spinach.',
      emoji: '🐟',
      isAiGenerated: true,
      rating: 0,
      calories: 540,
      proteinGrams: 39,
      carbsGrams: 42,
      fatGrams: 24,
      prepTimeLabel: '25m',
      difficulty: 'Easy',
      ingredients: [
        '150g Salmon',
        '180g Cooked quinoa',
        '50g Spinach',
      ],
      steps: [
        'Season and cook the salmon until done.',
        'Prepare quinoa and spinach.',
        'Serve the salmon over the quinoa.',
      ],
    ),
    RecipeModel(
      id: 'demo_beef_rice',
      title: 'Lean Beef Rice Bowl',
      description:
      'Lean beef with rice and steamed broccoli.',
      emoji: '🥩',
      isAiGenerated: true,
      rating: 0,
      calories: 620,
      proteinGrams: 46,
      carbsGrams: 60,
      fatGrams: 22,
      prepTimeLabel: '30m',
      difficulty: 'Medium',
      ingredients: [
        '170g Lean beef',
        '200g Cooked rice',
        '100g Broccoli',
      ],
      steps: [
        'Slice and thoroughly cook the beef.',
        'Prepare rice and steam the broccoli.',
        'Combine all ingredients in a bowl.',
      ],
    ),
    RecipeModel(
      id: 'demo_turkey_pasta',
      title: 'Turkey Whole Wheat Pasta',
      description:
      'Lean turkey with whole wheat pasta and tomatoes.',
      emoji: '🍝',
      isAiGenerated: true,
      rating: 0,
      calories: 580,
      proteinGrams: 48,
      carbsGrams: 61,
      fatGrams: 16,
      prepTimeLabel: '30m',
      difficulty: 'Medium',
      ingredients: [
        '150g Turkey breast',
        '220g Cooked whole wheat pasta',
        '100g Tomatoes',
        '10g Olive oil',
      ],
      steps: [
        'Cook the pasta according to its instructions.',
        'Cook the turkey thoroughly with tomatoes.',
        'Combine with pasta and olive oil.',
      ],
    ),
    RecipeModel(
      id: 'demo_shrimp_salad',
      title: 'Shrimp Avocado Salad',
      description:
      'A light salad with shrimp, avocado and vegetables.',
      emoji: '🍤',
      isAiGenerated: true,
      rating: 0,
      calories: 350,
      proteinGrams: 36,
      carbsGrams: 18,
      fatGrams: 15,
      prepTimeLabel: '20m',
      difficulty: 'Easy',
      ingredients: [
        '150g Shrimp',
        '80g Avocado',
        '100g Cucumber',
        '80g Cherry tomatoes',
      ],
      steps: [
        'Cook shrimp thoroughly.',
        'Chop avocado and vegetables.',
        'Combine and serve the salad.',
      ],
    ),
    RecipeModel(
      id: 'demo_yogurt_oats',
      title: 'Greek Yogurt Oat Bowl',
      description:
      'Greek yogurt with oats and fresh berries.',
      emoji: '🥣',
      isAiGenerated: true,
      rating: 0,
      calories: 360,
      proteinGrams: 26,
      carbsGrams: 47,
      fatGrams: 8,
      prepTimeLabel: '10m',
      difficulty: 'Easy',
      ingredients: [
        '200g Greek yogurt',
        '50g Oats',
        '100g Blueberries',
      ],
      steps: [
        'Place yogurt in a bowl.',
        'Add the oats and stir.',
        'Top with blueberries and serve.',
      ],
    ),
    RecipeModel(
      id: 'demo_egg_spinach',
      title: 'Egg Spinach Toast',
      description:
      'Eggs and spinach served with whole grain toast.',
      emoji: '🍳',
      isAiGenerated: true,
      rating: 0,
      calories: 380,
      proteinGrams: 25,
      carbsGrams: 32,
      fatGrams: 17,
      prepTimeLabel: '15m',
      difficulty: 'Easy',
      ingredients: [
        '150g Eggs',
        '70g Whole grain bread',
        '60g Spinach',
      ],
      steps: [
        'Toast the whole grain bread.',
        'Cook eggs thoroughly with spinach.',
        'Serve the eggs over the toast.',
      ],
    ),
  ];

  // ==========================================================
  // Existing demo meal plan data.
  // ==========================================================

  static const List<String> _mealTypes = [
    'breakfast',
    'lunch',
    'dinner',
  ];

  static const Map<String, List<List<Map<String, dynamic>>>>
  _mealPool = {
    // ========================================================
    // Breakfast variants.
    // ========================================================

    'breakfast': [
      [
        {
          'name': 'Oats',
          'grams': 60.0,
          'calories': 228,
          'proteinGrams': 8.0,
          'carbsGrams': 39.0,
          'fatGrams': 4.0,
        },
        {
          'name': 'Banana',
          'grams': 100.0,
          'calories': 89,
          'proteinGrams': 1.1,
          'carbsGrams': 23.0,
          'fatGrams': 0.3,
        },
        {
          'name': 'Greek yogurt',
          'grams': 170.0,
          'calories': 100,
          'proteinGrams': 17.0,
          'carbsGrams': 6.0,
          'fatGrams': 0.7,
        },
      ],
      [
        {
          'name': 'Boiled eggs',
          'grams': 150.0,
          'calories': 233,
          'proteinGrams': 18.9,
          'carbsGrams': 1.7,
          'fatGrams': 15.9,
        },
        {
          'name': 'Whole wheat toast',
          'grams': 70.0,
          'calories': 175,
          'proteinGrams': 8.4,
          'carbsGrams': 30.0,
          'fatGrams': 2.5,
        },
        {
          'name': 'Avocado',
          'grams': 50.0,
          'calories': 80,
          'proteinGrams': 1.0,
          'carbsGrams': 4.3,
          'fatGrams': 7.3,
        },
      ],
      [
        {
          'name': 'Cottage cheese',
          'grams': 200.0,
          'calories': 196,
          'proteinGrams': 22.0,
          'carbsGrams': 7.0,
          'fatGrams': 8.6,
        },
        {
          'name': 'Whole grain bread',
          'grams': 80.0,
          'calories': 200,
          'proteinGrams': 9.6,
          'carbsGrams': 34.0,
          'fatGrams': 3.0,
        },
        {
          'name': 'Cucumber',
          'grams': 100.0,
          'calories': 15,
          'proteinGrams': 0.7,
          'carbsGrams': 3.6,
          'fatGrams': 0.1,
        },
      ],
      [
        {
          'name': 'Cooked fava beans',
          'grams': 200.0,
          'calories': 220,
          'proteinGrams': 15.2,
          'carbsGrams': 39.0,
          'fatGrams': 0.8,
        },
        {
          'name': 'Whole wheat pita',
          'grams': 80.0,
          'calories': 220,
          'proteinGrams': 7.2,
          'carbsGrams': 44.0,
          'fatGrams': 1.6,
        },
        {
          'name': 'Olive oil',
          'grams': 10.0,
          'calories': 90,
          'proteinGrams': 0.0,
          'carbsGrams': 0.0,
          'fatGrams': 10.0,
        },
      ],
      [
        {
          'name': 'Low-fat milk',
          'grams': 250.0,
          'calories': 115,
          'proteinGrams': 8.5,
          'carbsGrams': 12.0,
          'fatGrams': 3.8,
        },
        {
          'name': 'Rolled oats',
          'grams': 60.0,
          'calories': 228,
          'proteinGrams': 8.0,
          'carbsGrams': 39.0,
          'fatGrams': 4.0,
        },
        {
          'name': 'Peanut butter',
          'grams': 30.0,
          'calories': 177,
          'proteinGrams': 7.5,
          'carbsGrams': 6.0,
          'fatGrams': 15.0,
        },
      ],
    ],

    // ========================================================
    // Lunch variants.
    // ========================================================

    'lunch': [
      [
        {
          'name': 'Grilled chicken breast',
          'grams': 150.0,
          'calories': 248,
          'proteinGrams': 46.0,
          'carbsGrams': 0.0,
          'fatGrams': 5.4,
        },
        {
          'name': 'White rice',
          'grams': 150.0,
          'calories': 195,
          'proteinGrams': 4.0,
          'carbsGrams': 42.0,
          'fatGrams': 0.4,
        },
        {
          'name': 'Steamed broccoli',
          'grams': 100.0,
          'calories': 35,
          'proteinGrams': 2.4,
          'carbsGrams': 7.2,
          'fatGrams': 0.4,
        },
      ],
      [
        {
          'name': 'Tuna in water',
          'grams': 150.0,
          'calories': 165,
          'proteinGrams': 36.3,
          'carbsGrams': 0.0,
          'fatGrams': 1.3,
        },
        {
          'name': 'Baked sweet potato',
          'grams': 250.0,
          'calories': 225,
          'proteinGrams': 4.0,
          'carbsGrams': 52.5,
          'fatGrams': 0.3,
        },
        {
          'name': 'Olive oil',
          'grams': 10.0,
          'calories': 90,
          'proteinGrams': 0.0,
          'carbsGrams': 0.0,
          'fatGrams': 10.0,
        },
      ],
      [
        {
          'name': 'Turkey breast',
          'grams': 150.0,
          'calories': 203,
          'proteinGrams': 43.5,
          'carbsGrams': 0.0,
          'fatGrams': 2.5,
        },
        {
          'name': 'Cooked whole wheat pasta',
          'grams': 220.0,
          'calories': 330,
          'proteinGrams': 12.0,
          'carbsGrams': 66.0,
          'fatGrams': 3.0,
        },
        {
          'name': 'Tomatoes',
          'grams': 100.0,
          'calories': 18,
          'proteinGrams': 0.9,
          'carbsGrams': 3.9,
          'fatGrams': 0.2,
        },
      ],
      [
        {
          'name': 'Cooked lentils',
          'grams': 250.0,
          'calories': 290,
          'proteinGrams': 22.5,
          'carbsGrams': 50.0,
          'fatGrams': 1.0,
        },
        {
          'name': 'Brown rice',
          'grams': 150.0,
          'calories': 168,
          'proteinGrams': 3.9,
          'carbsGrams': 34.5,
          'fatGrams': 1.4,
        },
        {
          'name': 'Carrots',
          'grams': 100.0,
          'calories': 41,
          'proteinGrams': 0.9,
          'carbsGrams': 9.6,
          'fatGrams': 0.2,
        },
      ],
      [
        {
          'name': 'Cooked shrimp',
          'grams': 180.0,
          'calories': 178,
          'proteinGrams': 43.2,
          'carbsGrams': 0.4,
          'fatGrams': 0.5,
        },
        {
          'name': 'Cooked couscous',
          'grams': 200.0,
          'calories': 224,
          'proteinGrams': 7.6,
          'carbsGrams': 46.4,
          'fatGrams': 0.4,
        },
        {
          'name': 'Avocado',
          'grams': 80.0,
          'calories': 128,
          'proteinGrams': 1.6,
          'carbsGrams': 6.9,
          'fatGrams': 11.8,
        },
      ],
    ],

    // ========================================================
    // Dinner variants.
    // ========================================================

    'dinner': [
      [
        {
          'name': 'Grilled salmon',
          'grams': 150.0,
          'calories': 309,
          'proteinGrams': 33.0,
          'carbsGrams': 0.0,
          'fatGrams': 18.6,
        },
        {
          'name': 'Cooked quinoa',
          'grams': 150.0,
          'calories': 180,
          'proteinGrams': 6.6,
          'carbsGrams': 32.0,
          'fatGrams': 2.9,
        },
        {
          'name': 'Spinach',
          'grams': 100.0,
          'calories': 23,
          'proteinGrams': 2.9,
          'carbsGrams': 3.6,
          'fatGrams': 0.4,
        },
      ],
      [
        {
          'name': 'Lean beef',
          'grams': 150.0,
          'calories': 300,
          'proteinGrams': 39.0,
          'carbsGrams': 0.0,
          'fatGrams': 16.0,
        },
        {
          'name': 'Boiled potatoes',
          'grams': 200.0,
          'calories': 174,
          'proteinGrams': 3.8,
          'carbsGrams': 40.0,
          'fatGrams': 0.2,
        },
        {
          'name': 'Mixed vegetables',
          'grams': 150.0,
          'calories': 75,
          'proteinGrams': 3.0,
          'carbsGrams': 14.0,
          'fatGrams': 0.8,
        },
      ],
      [
        {
          'name': 'Grilled tilapia',
          'grams': 180.0,
          'calories': 230,
          'proteinGrams': 47.0,
          'carbsGrams': 0.0,
          'fatGrams': 4.8,
        },
        {
          'name': 'Cooked bulgur',
          'grams': 220.0,
          'calories': 183,
          'proteinGrams': 6.8,
          'carbsGrams': 41.0,
          'fatGrams': 0.5,
        },
        {
          'name': 'Grilled zucchini',
          'grams': 150.0,
          'calories': 26,
          'proteinGrams': 1.8,
          'carbsGrams': 4.7,
          'fatGrams': 0.5,
        },
      ],
      [
        {
          'name': 'Cooked chickpeas',
          'grams': 200.0,
          'calories': 328,
          'proteinGrams': 17.8,
          'carbsGrams': 54.8,
          'fatGrams': 5.2,
        },
        {
          'name': 'Greek yogurt',
          'grams': 150.0,
          'calories': 89,
          'proteinGrams': 15.0,
          'carbsGrams': 5.3,
          'fatGrams': 0.6,
        },
        {
          'name': 'Whole wheat pita',
          'grams': 60.0,
          'calories': 165,
          'proteinGrams': 5.4,
          'carbsGrams': 33.0,
          'fatGrams': 1.2,
        },
      ],
      [
        {
          'name': 'Roasted chicken thigh',
          'grams': 180.0,
          'calories': 376,
          'proteinGrams': 46.8,
          'carbsGrams': 0.0,
          'fatGrams': 19.6,
        },
        {
          'name': 'Roasted pumpkin',
          'grams': 200.0,
          'calories': 80,
          'proteinGrams': 2.0,
          'carbsGrams': 18.0,
          'fatGrams': 0.4,
        },
        {
          'name': 'Green peas',
          'grams': 150.0,
          'calories': 126,
          'proteinGrams': 8.0,
          'carbsGrams': 22.5,
          'fatGrams': 0.6,
        },
      ],
    ],
  };

  // ==========================================================
  // Authentication session protection.
  //
  // Verify both the original UID and session generation.
  // ==========================================================

  void _ensureRecipeSession(
      String? expectedUserId,
      AuthSessionSnapshot? expectedSession,
      ) {
    _recipes.ensureSession(expectedSession);

    if (expectedUserId == null ||
        _recipes.activeUserId != expectedUserId) {
      throw const AuthSessionChangedException();
    }
  }

  // ==========================================================
  // Shared asynchronous operation protection.
  //
  // Preserve the original session across simulated AI delays.
  // ==========================================================


  Future<T> _runWithRecipeSession<T>(
      Future<T> Function(
          String? requestUserId,
          AuthSessionSnapshot? requestSession,
          ) execute, {
        required NutriAiOperation operation,
      }) async {
    AuthSessionSnapshot? requestSession;

    String? requestUserId;

    bool sessionCaptured = false;

    try {
      // ======================================================
      // Capture the original authentication session.
      // ======================================================

      requestSession =
          _recipes.captureSession();

      requestUserId =
          _recipes.activeUserId;

      sessionCaptured = true;

      _ensureRecipeSession(
        requestUserId,
        requestSession,
      );

      // ======================================================
      // Execute the complete demo operation.
      // ======================================================

      final result = await execute(
        requestUserId,
        requestSession,
      );

      // ======================================================
      // Reject results from outdated sessions.
      // ======================================================

      _ensureRecipeSession(
        requestUserId,
        requestSession,
      );

      return result;
    } catch (error, stackTrace) {
      Object effectiveError = error;

      StackTrace effectiveStackTrace =
          stackTrace;

      // ======================================================
      // Authentication failures take precedence over
      // ordinary validation or demo operation failures.
      // ======================================================

      if (sessionCaptured) {
        try {
          _ensureRecipeSession(
            requestUserId,
            requestSession,
          );
        } catch (
        sessionError,
        sessionStackTrace
        ) {
          effectiveError = sessionError;

          effectiveStackTrace =
              sessionStackTrace;
        }
      }

      // ======================================================
      // Convert the failure into the correct typed
      // operation context.
      // ======================================================

      final failure =
      NutriAiFailureMapper.fromError(
        effectiveError,

        operation: operation,
      );

      // ======================================================
      // Preserve the original effective stack trace.
      //
      // Never expose raw exception details to the UI.
      // ======================================================

      Error.throwWithStackTrace(
        failure,
        effectiveStackTrace,
      );
    }
  }


  // ==========================================================
  // Existing meal plan helpers.
  // ==========================================================

  static List<Map<String, dynamic>> _variant(
      String type,
      int index,
      ) {
    final variants = _mealPool[type]!;

    return variants[index % variants.length];
  }

  static PlannedFood _food(
      Map<String, dynamic> json,
      ) {
    return PlannedFood(
      name: json['name'] as String,
      grams: (json['grams'] as num).toDouble(),
      calories: (json['calories'] as num).toInt(),
      proteinGrams:
      (json['proteinGrams'] as num).toDouble(),
      carbsGrams:
      (json['carbsGrams'] as num).toDouble(),
      fatGrams:
      (json['fatGrams'] as num).toDouble(),
    );
  }

  // ==========================================================
  // Generate a protected demo meal plan.
  // ==========================================================

  @override
  Future<MealPlanEntity> generateMealPlan({
    required String prompt,
  }) {
    return _runWithRecipeSession<MealPlanEntity>(
          (requestUserId, requestSession) async {
        final request = prompt.trim();

        if (request.isEmpty) {
          throw ArgumentError('prompt is empty');
        }

        await Future<void>.delayed(
          const Duration(milliseconds: 600),
        );

        _ensureRecipeSession(
          requestUserId,
          requestSession,
        );

        // ====================================================
        // Create a fresh plan identity.
        // ====================================================

        final planId = _generateRecipeId().replaceFirst(
          'ai_recipe_',
          'demo_plan_',
        );

        // ====================================================
        // Select a random starting variant per meal type.
        //
        // Consecutive days use different variants.
        // ====================================================

        final startingVariants = <String, int>{
          for (final type in _mealTypes)
            type: _secureRandom.nextInt(
              _mealPool[type]!.length,
            ),
        };

        // ====================================================
        // Build the plan using strict JSON parsing.
        // ====================================================

        final plan = MealPlanModel.fromJson({
          'id': planId,
          'title': 'Demo meal plan',
          'createdAt':
          DateTime.now().toIso8601String(),
          'days': [
            for (var day = 0; day < 2; day++)
              {
                'dayNumber': day + 1,
                'meals': [
                  for (final type in _mealTypes)
                    {
                      'type': type,
                      'foods': _variant(
                        type,
                        startingVariants[type]! + day,
                      ),
                    },
                ],
              },
          ],
        });

        // ====================================================
        // Validate the complete generated plan.
        // ====================================================

        if (!plan.isValid ||
            plan.dayCount != 2 ||
            plan.mealCount != 6) {
          throw const FormatException(
            'Invalid demo meal plan.',
          );
        }

        for (final day in plan.days) {
          final actualTypes = day.meals
              .map((meal) => meal.normalizedType)
              .toSet();

          if (day.mealCount != _mealTypes.length ||
              actualTypes.length != _mealTypes.length ||
              !actualTypes.containsAll(_mealTypes)) {
            throw const FormatException(
              'Incomplete demo meal plan day.',
            );
          }

          for (final meal in day.meals) {
            _validateDemoPlannedMeal(meal);
          }
        }

        // ====================================================
        // Final original-session verification.
        // ====================================================

        _ensureRecipeSession(
          requestUserId,
          requestSession,
        );

        return plan;
          },
      operation: NutriAiOperation.generatePlan,
    );
  }

  // ==========================================================
  // Protected legacy meal swap.
  // ==========================================================


  @override
  Future<PlannedMeal> swapMeal({
    required String planId,
    required String mealType,
    required List<String> currentFoodNames,
  }) {
    return _runWithRecipeSession<PlannedMeal>(
          (requestUserId, requestSession) async {
        // ====================================================
        // Validate the original plan identity.
        // ====================================================

        if (planId.trim().isEmpty ||
            planId != planId.trim() ||
            planId.contains('/') ||
            planId == '.' ||
            planId == '..' ||
            planId.startsWith('recipe_')) {
          throw ArgumentError(
            'Invalid meal plan identity.',
          );
        }

        // ====================================================
        // Normalize and validate the requested meal type.
        // ====================================================

        final type =
        mealType.trim().toLowerCase();

        if (type.isEmpty) {
          throw ArgumentError(
            'Invalid meal type.',
          );
        }

        final variants =
        _mealPool[type];

        if (variants == null) {
          throw const NutriAiFailure(
            type:
            NutriAiFailureType.unsupportedOperation,

            operation:
            NutriAiOperation.swapPlannedMeal,
          );
        }

        // ====================================================
        // Capture normalized food names.
        //
        // Compare food combinations independently of
        // their ordering and letter casing.
        // ====================================================

        final currentNames =
        Set<String>.unmodifiable(
          currentFoodNames
              .map(_normalizeRecipeText)
              .where(
                (name) => name.isNotEmpty,
          ),
        );

        // ====================================================
        // Simulate the existing asynchronous AI delay.
        // ====================================================

        await Future<void>.delayed(
          const Duration(milliseconds: 400),
        );

        _ensureRecipeSession(
          requestUserId,
          requestSession,
        );

        // ====================================================
        // Build valid alternative candidates.
        // ====================================================

        final candidates =
        <PlannedMeal>[];

        int validVariantCount = 0;

        for (final variant in variants) {
          final candidate = PlannedMeal(
            type: type,

            foods:
            List<PlannedFood>.unmodifiable([
              for (final food in variant)
                _food(food),
            ]),
          );

          // ==================================================
          // Validate the demo nutrition fixture.
          // ==================================================

          try {
            _validateDemoPlannedMeal(
              candidate,

              expectedMealType: type,
            );
          } on FormatException {
            continue;
          }

          validVariantCount++;

          // ==================================================
          // Reject the current food combination.
          // ==================================================

          final candidateNames =
          candidate.foods
              .map(
                (food) =>
                _normalizeRecipeText(
                  food.name,
                ),
          )
              .where(
                (name) =>
            name.isNotEmpty,
          )
              .toSet();

          final isCurrentCombination =
              currentNames.isNotEmpty &&
                  candidateNames.length ==
                      currentNames.length &&
                  candidateNames.containsAll(
                    currentNames,
                  );

          if (isCurrentCombination) {
            continue;
          }

          // ==================================================
          // Reject duplicate alternatives.
          // ==================================================

          final alreadyIncluded =
          candidates.any(
                (existing) =>
                _hasDuplicatePlannedMeal(
                  existing,
                  candidate,
                ),
          );

          if (alreadyIncluded) {
            continue;
          }

          candidates.add(candidate);
        }

        // ====================================================
        // Distinguish invalid demo fixtures from an
        // exhausted alternative pool.
        // ====================================================

        if (variants.isNotEmpty &&
            validVariantCount == 0) {
          throw const FormatException(
            'The demo meal pool contains '
                'no valid meal fixtures.',
          );
        }

        if (candidates.isEmpty) {
          throw const NutriAiFailure(
            type:
            NutriAiFailureType.noAlternatives,

            operation:
            NutriAiOperation.swapPlannedMeal,
          );
        }

        // ====================================================
        // Preserve deterministic legacy selection.
        // ====================================================

        final replacement =
        _snapshotPlannedMeal(
          candidates.first,
        );

        _validateDemoPlannedMeal(
          replacement,

          expectedMealType: type,
        );

        // ====================================================
        // Verify original-session ownership.
        // ====================================================

        _ensureRecipeSession(
          requestUserId,
          requestSession,
        );

        return replacement;
      },

      operation:
      NutriAiOperation.swapPlannedMeal,
    );
  }


  // ==========================================================
  // Protected demo chat.
  // ==========================================================

  @override
  Future<String> sendMessage({
    required String message,
  }) {
    return _runWithRecipeSession<String>(
          (requestUserId, requestSession) async {
        if (message.trim().isEmpty) {
          throw ArgumentError(
            'message is empty',
          );
        }

        await Future<void>.delayed(
          const Duration(milliseconds: 400),
        );

        _ensureRecipeSession(
          requestUserId,
          requestSession,
        );

        return 'This is a demo reply. '
            'A real AI answer is not connected yet. '
            'You asked: $message';
          },
      operation: NutriAiOperation.chat,
    );
  }

  // ==========================================================
  // Unique generated recipe identity.
  // ==========================================================

  static String _generateRecipeId() {
    final bytes = List<int>.generate(
      16,
          (_) => _secureRandom.nextInt(256),
    );

    final token = bytes
        .map(
          (byte) => byte
          .toRadixString(16)
          .padLeft(2, '0'),
    )
        .join();

    return 'ai_recipe_$token';
  }

  // ==========================================================
  // Recipe text normalization.
  // ==========================================================

  static String _normalizeRecipeText(
      String value,
      ) {
    return value
        .trim()
        .toLowerCase()
        .replaceAll(
      RegExp(r'\s+'),
      ' ',
    );
  }

  // ==========================================================
  // Duplicate recipe detection.
  // ==========================================================

  static bool _isDuplicateRecipe(
      RecipeEntity first,
      RecipeEntity second,
      ) {
    if (first.id == second.id) {
      return true;
    }

    if (_normalizeRecipeText(first.title) ==
        _normalizeRecipeText(second.title)) {
      return true;
    }

    final firstIngredients = first.ingredients
        .map(_normalizeRecipeText)
        .where((item) => item.isNotEmpty)
        .toSet();

    final secondIngredients = second.ingredients
        .map(_normalizeRecipeText)
        .where((item) => item.isNotEmpty)
        .toSet();

    if (firstIngredients.isEmpty ||
        secondIngredients.isEmpty) {
      return false;
    }

    return firstIngredients.length ==
        secondIngredients.length &&
        firstIngredients.containsAll(
          secondIngredients,
        );
  }

  // ==========================================================
  // Nutrition goal validation.
  // ==========================================================

  static bool _matchesNutritionGoal(
      RecipeEntity recipe,
      String prompt,
      ) {
    final goal = prompt.toLowerCase();

    final isLowCalorie =
    goal.contains('low-calorie');

    final isMuscleGain =
    goal.contains('muscle gain');

    final isHighProtein =
        goal.contains('high-protein') ||
            goal.contains('high protein');

    final minCalories = isLowCalorie
        ? 300
        : isMuscleGain
        ? 450
        : 300;

    final maxCalories =
    isLowCalorie ? 400 : 700;

    final minProtein = isMuscleGain
        ? 35
        : isHighProtein
        ? 30
        : 0;

    return recipe.calories >= minCalories &&
        recipe.calories <= maxCalories &&
        recipe.proteinGrams >= minProtein;
  }

  // ==========================================================
  // Approximate macro consistency validation.
  // ==========================================================

  static bool _hasConsistentNutrition(
      RecipeEntity recipe,
      ) {
    if (recipe.calories < 0 ||
        recipe.proteinGrams < 0 ||
        recipe.carbsGrams < 0 ||
        recipe.fatGrams < 0) {
      return false;
    }

    final calculatedCalories =
        recipe.proteinGrams * 4 +
            recipe.carbsGrams * 4 +
            recipe.fatGrams * 9;

    final tolerance = max(
      80.0,
      recipe.calories * 0.25,
    );

    return (calculatedCalories - recipe.calories)
        .abs() <=
        tolerance;
  }

  // ==========================================================
  // Create an immutable generated recipe snapshot.
  // ==========================================================

  static RecipeModel _createRecipeSnapshot(
      RecipeEntity template, {
        required String id,
      }) {
    return RecipeModel(
      id: id,
      title: template.title,
      description: template.description,
      emoji: template.emoji,
      isAiGenerated: true,
      rating: 0,
      calories: template.calories,
      proteinGrams: template.proteinGrams,
      carbsGrams: template.carbsGrams,
      fatGrams: template.fatGrams,
      prepTimeLabel: template.prepTimeLabel,
      difficulty: template.difficulty,
      ingredients: List<String>.unmodifiable(
        template.ingredients,
      ),
      steps: List<String>.unmodifiable(
        template.steps,
      ),
    );
  }

  // ==========================================================
  // Generate protected filtered demo recommendations.
  // ==========================================================

  @override
  Future<List<RecipeEntity>> getRecommendations({
    required String prompt,
  }) {
    return _runWithRecipeSession<List<RecipeEntity>>(
          (requestUserId, requestSession) async {
        final request = prompt.trim();

        if (request.isEmpty) {
          throw ArgumentError('prompt is empty');
        }

        // ====================================================
        // Simulate asynchronous recommendation generation.
        // ====================================================

        await Future<void>.delayed(
          const Duration(milliseconds: 500),
        );

        _ensureRecipeSession(
          requestUserId,
          requestSession,
        );

        final storedRecipes =
        await _recipes.getRecipes();

        _ensureRecipeSession(
          requestUserId,
          requestSession,
        );

        // ====================================================
        // Preserve built-in recipe identities.
        // ====================================================

        const builtInIds = <String>{
          'recipe_lemon_herb_chicken_bowl',
          'recipe_tuna_potato_bowl',
        };

        final builtInRecipes = <RecipeEntity>[
          for (final recipe in storedRecipes)
            if (builtInIds.contains(recipe.id))
              recipe,
        ];

        final result = <RecipeEntity>[];

        final generated = <RecipeModel>[];

        // ====================================================
        // Prefer matching built-in recipes.
        // ====================================================

        for (final recipe in builtInRecipes) {
          if (result.length >= 2) {
            break;
          }

          if (_matchesNutritionGoal(
            recipe,
            request,
          )) {
            result.add(recipe);
          }
        }

        // ====================================================
        // Fill remaining slots with valid alternatives.
        // ====================================================

        final usedIds = <String>{
          for (final recipe in storedRecipes)
            recipe.id,
        };

        for (final candidate in _alternativeRecipes) {
          if (result.length >= 2) {
            break;
          }

          if (!_matchesNutritionGoal(
            candidate,
            request,
          ) ||
              !_hasConsistentNutrition(candidate)) {
            continue;
          }

          final duplicate = result.any(
                (recipe) => _isDuplicateRecipe(
              recipe,
              candidate,
            ),
          );

          if (duplicate) {
            continue;
          }

          String id;

          do {
            id = _generateRecipeId();
          } while (!usedIds.add(id));

          final recipe = _createRecipeSnapshot(
            candidate,
            id: id,
          );

          generated.add(recipe);

          result.add(recipe);
        }

        if (result.isEmpty) {
          throw const NutriAiFailure(
            type: NutriAiFailureType.noAlternatives,
            operation: NutriAiOperation.loadRecommendations,
          );
        }

        // ====================================================
        // Verify the original session before caching.
        // ====================================================

        _ensureRecipeSession(
          requestUserId,
          requestSession,
        );

        if (generated.isNotEmpty) {
          _recipes.cacheGeneratedRecipes(
            generated,
            expectedSession: requestSession,
          );
        }

        // ====================================================
        // Final verification after cache publication.
        // ====================================================

        _ensureRecipeSession(
          requestUserId,
          requestSession,
        );

        return List<RecipeEntity>.unmodifiable(
          result,
        );
          },
      operation: NutriAiOperation.loadRecommendations,
    );
  }

  // ==========================================================
  // Protected smart recommendation replacement.
  // ==========================================================

  @override
  Future<RecipeEntity> swapRecommendation({
    required String prompt,
    required RecipeEntity currentRecipe,
    required List<RecipeEntity> excludedRecipes,
  }) {
    return _runWithRecipeSession<RecipeEntity>(
          (requestUserId, requestSession) async {
        final request = prompt.trim();

        if (request.isEmpty) {
          throw ArgumentError('prompt is empty');
        }

        if (currentRecipe.id.trim().isEmpty ||
            currentRecipe.id !=
                currentRecipe.id.trim() ||
            currentRecipe.title.trim().isEmpty) {
          throw ArgumentError(
            'Invalid current recipe.',
          );
        }

        // ====================================================
        // Capture immutable exclusion snapshots.
        // ====================================================

        final exclusionsById = <String, RecipeEntity>{
          currentRecipe.id: _createRecipeSnapshot(
            currentRecipe,
            id: currentRecipe.id,
          ),
        };

        for (final recipe in excludedRecipes) {
          if (recipe.id.trim().isEmpty ||
              recipe.id != recipe.id.trim() ||
              recipe.title.trim().isEmpty) {
            throw ArgumentError(
              'Invalid excluded recipe.',
            );
          }

          exclusionsById.putIfAbsent(
            recipe.id,
                () => _createRecipeSnapshot(
              recipe,
              id: recipe.id,
            ),
          );
        }

        final exclusions =
        List<RecipeEntity>.unmodifiable(
          exclusionsById.values,
        );

        // ====================================================
        // Simulate an asynchronous AI request.
        // ====================================================

        await Future<void>.delayed(
          const Duration(milliseconds: 400),
        );

        _ensureRecipeSession(
          requestUserId,
          requestSession,
        );

        final storedRecipes =
        await _recipes.getRecipes();

        _ensureRecipeSession(
          requestUserId,
          requestSession,
        );

        // ====================================================
        // Select alternatives matching the nutrition goal.
        //
        // Exclude currently visible recipes and duplicates.
        // ====================================================

        final candidates = <RecipeModel>[
          for (final recipe in _alternativeRecipes)
            if (_matchesNutritionGoal(
              recipe,
              request,
            ) &&
                _hasConsistentNutrition(recipe) &&
                !exclusions.any(
                      (excluded) => _isDuplicateRecipe(
                    recipe,
                    excluded,
                  ),
                ))
              recipe,
        ];

        if (candidates.isEmpty) {
          throw const NutriAiFailure(
            type: NutriAiFailureType.noAlternatives,
            operation: NutriAiOperation.swapRecommendation,
          );
        }

        final selected = candidates[
        _secureRandom.nextInt(
          candidates.length,
        )
        ];

        // ====================================================
        // Avoid conflicts with excluded and cached IDs.
        // ====================================================

        final usedIds = <String>{
          ...exclusionsById.keys,
          for (final recipe in storedRecipes)
            recipe.id,
        };

        String recipeId;

        do {
          recipeId = _generateRecipeId();
        } while (!usedIds.add(recipeId));

        final replacement = _createRecipeSnapshot(
          selected,
          id: recipeId,
        );

        // ====================================================
        // Verify the original session before cache writes.
        // ====================================================

        _ensureRecipeSession(
          requestUserId,
          requestSession,
        );

        _recipes.cacheGeneratedRecipes(
          [replacement],
          expectedSession: requestSession,
        );

        // ====================================================
        // Final original-session verification.
        // ====================================================

        _ensureRecipeSession(
          requestUserId,
          requestSession,
        );

        return replacement;
          },
      operation: NutriAiOperation.swapRecommendation,
    );
  }

  // ==========================================================
  // Protected targeted demo meal replacement.
  // ==========================================================

  @override
  Future<PlannedMeal> swapTargetedMeal({
    required String planId,
    required String prompt,
    required int dayNumber,
    required PlannedMeal currentMeal,
    required List<PlannedMeal> excludedMeals,
  }) {
    return _runWithRecipeSession<PlannedMeal>(
          (requestUserId, requestSession) async {
        final request = prompt.trim();

        // ====================================================
        // Validate the request.
        // ====================================================

        if (planId.trim().isEmpty ||
            planId != planId.trim() ||
            planId.contains('/') ||
            planId == '.' ||
            planId == '..' ||
            planId.startsWith('recipe_')) {
          throw ArgumentError(
            'Invalid meal plan identity.',
          );
        }

        if (request.isEmpty) {
          throw ArgumentError(
            'prompt is empty',
          );
        }

        if (dayNumber <= 0) {
          throw ArgumentError(
            'Invalid meal plan day number.',
          );
        }

        if (!currentMeal.isValid) {
          throw ArgumentError(
            'Invalid current planned meal.',
          );
        }

        // ====================================================
        // Capture an immutable snapshot of the selected meal.
        // ====================================================

        final target = _snapshotPlannedMeal(
          currentMeal,
        );

        final expectedMealType =
            target.normalizedType;

        // ====================================================
        // Verify available demo meal variants.
        // ====================================================

        final variants =
        _mealPool[expectedMealType];


        if (variants == null) {
          throw const NutriAiFailure(
            type:
            NutriAiFailureType.unsupportedOperation,

            operation:
            NutriAiOperation.swapPlannedMeal,
          );
        }

        if (variants.isEmpty) {
          throw const NutriAiFailure(
            type:
            NutriAiFailureType.noAlternatives,

            operation:
            NutriAiOperation.swapPlannedMeal,
          );
        }


        // ====================================================
        // Capture immutable exclusion snapshots.
        //
        // Always include the selected meal.
        // ====================================================

        final exclusions = <PlannedMeal>[
          target,
        ];

        for (final meal in excludedMeals) {
          if (!meal.isValid) {
            throw ArgumentError(
              'Invalid excluded planned meal.',
            );
          }

          final snapshot =
          _snapshotPlannedMeal(meal);

          final duplicate = exclusions.any(
                (existing) => _hasDuplicatePlannedMeal(
              existing,
              snapshot,
            ),
          );

          if (!duplicate) {
            exclusions.add(snapshot);
          }
        }

        final immutableExclusions =
        List<PlannedMeal>.unmodifiable(
          exclusions,
        );

        // ====================================================
        // Simulate an asynchronous AI request.
        // ====================================================

        await Future<void>.delayed(
          const Duration(milliseconds: 400),
        );

        _ensureRecipeSession(
          requestUserId,
          requestSession,
        );

        // ====================================================
        // Build a list of valid alternative meals.
        // ====================================================

        final candidates = <PlannedMeal>[];

        int validVariantCount = 0;

        for (final variant in variants) {
          final candidate = PlannedMeal(
            type: expectedMealType,
            foods: List<PlannedFood>.unmodifiable([
              for (final item in variant)
                _food(item),
            ]),
          );

          // Reject invalid demo nutrition fixtures.

          try {
            _validateDemoPlannedMeal(
              candidate,
              expectedMealType:
              expectedMealType,
            );
          } on FormatException {
            continue;
          }

          // Reject the selected meal and excluded meals.

          final isExcluded =
          immutableExclusions.any(
                (excluded) => _hasDuplicatePlannedMeal(
              candidate,
              excluded,
            ),
          );

          if (isExcluded) {
            continue;
          }

          // Prevent duplicate candidates.

          final alreadyIncluded =
          candidates.any(
                (existing) => _hasDuplicatePlannedMeal(
              existing,
              candidate,
            ),
          );

          if (alreadyIncluded) {
            continue;
          }

          candidates.add(candidate);
        }

        // ====================================================
        // Handle an exhausted alternative pool.
        // ====================================================


        if (validVariantCount == 0) {
          throw const FormatException(
            'The demo meal pool contains '
                'no valid meal fixtures.',
          );
        }

        if (candidates.isEmpty) {
          throw const NutriAiFailure(
            type:
            NutriAiFailureType.noAlternatives,

            operation:
            NutriAiOperation.swapPlannedMeal,
          );
        }


        // ====================================================
        // Randomly select one valid alternative.
        // ====================================================

        final selected = candidates[
        _secureRandom.nextInt(
          candidates.length,
        )
        ];

        final replacement =
        _snapshotPlannedMeal(
          selected,
        );

        // ====================================================
        // Final replacement validation.
        // ====================================================

        _validateDemoPlannedMeal(
          replacement,
          expectedMealType:
          expectedMealType,
        );

        _ensureRecipeSession(
          requestUserId,
          requestSession,
        );

        return replacement;
          },
      operation: NutriAiOperation.swapPlannedMeal,
    );
  }

  // ==========================================================
  // Shared demo meal nutrition validation.
  // ==========================================================

  static void _validateDemoPlannedMeal(
      PlannedMeal meal, {
        String? expectedMealType,
      }) {
    if (!meal.isValid ||
        meal.foodCount < 1 ||
        meal.foodCount > 3) {
      throw const FormatException(
        'Invalid demo meal structure.',
      );
    }

    if (expectedMealType != null &&
        meal.normalizedType != expectedMealType) {
      throw const FormatException(
        'The demo replacement meal type '
            'does not match the selected meal.',
      );
    }

    if (meal.calories < 300 ||
        meal.calories > 700) {
      throw const FormatException(
        'Demo meal calories are outside '
            'the supported range.',
      );
    }

    for (final food in meal.foods) {
      if (!food.isValid ||
          food.grams > 1500 ||
          food.calories > 1500 ||
          food.proteinGrams > food.grams ||
          food.carbsGrams > food.grams ||
          food.fatGrams > food.grams) {
        throw const FormatException(
          'Invalid demo food nutrition.',
        );
      }

      final totalMacros =
          food.proteinGrams +
              food.carbsGrams +
              food.fatGrams;

      if (totalMacros > food.grams * 1.05) {
        throw const FormatException(
          'Demo food macronutrients exceed '
              'the serving weight.',
        );
      }

      final estimatedCalories =
          food.proteinGrams * 4 +
              food.carbsGrams * 4 +
              food.fatGrams * 9;

      final tolerance = max(
        50.0,
        food.calories * 0.25,
      );

      if ((estimatedCalories - food.calories)
          .abs() >
          tolerance) {
        throw const FormatException(
          'Inconsistent demo food nutrition.',
        );
      }
    }
  }

  // ==========================================================
  // Duplicate planned meal detection.
  //
  // Food order and portion changes do not create
  // a meaningfully different meal.
  // ==========================================================

  static bool _hasDuplicatePlannedMeal(
      PlannedMeal first,
      PlannedMeal second,
      ) {
    final firstNames = first.foods
        .map(
          (food) => _normalizeRecipeText(
        food.name,
      ),
    )
        .where(
          (name) => name.isNotEmpty,
    )
        .toSet();

    final secondNames = second.foods
        .map(
          (food) => _normalizeRecipeText(
        food.name,
      ),
    )
        .where(
          (name) => name.isNotEmpty,
    )
        .toSet();

    if (firstNames.isEmpty ||
        secondNames.isEmpty) {
      return false;
    }

    return firstNames.length ==
        secondNames.length &&
        firstNames.containsAll(
          secondNames,
        );
  }

  // ==========================================================
  // Immutable planned meal snapshot.
  // ==========================================================

  static PlannedMeal _snapshotPlannedMeal(
      PlannedMeal meal,
      ) {
    return PlannedMeal(
      type: meal.normalizedType,
      foods: List<PlannedFood>.unmodifiable([
        for (final food in meal.foods)
          PlannedFood(
            name: food.name,
            grams: food.grams,
            calories: food.calories,
            proteinGrams: food.proteinGrams,
            carbsGrams: food.carbsGrams,
            fatGrams: food.fatGrams,
          ),
      ]),
    );
  }
}
