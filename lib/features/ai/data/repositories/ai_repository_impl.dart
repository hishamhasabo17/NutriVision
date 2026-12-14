
import 'package:nutrivision/core/services/auth_session_service.dart';

import 'package:nutrivision/features/ai/data/datasources/ai_datasource.dart';
import 'package:nutrivision/features/ai/data/mappers/nutri_ai_exception_mapper.dart';
import 'package:nutrivision/features/ai/data/models/meal_plan_model.dart';

import 'package:nutrivision/features/ai/domain/entities/meal_plan_entity.dart';
import 'package:nutrivision/features/ai/domain/failures/nutri_ai_failure.dart';
import 'package:nutrivision/features/ai/domain/repositories/ai_repository.dart';
import 'package:nutrivision/features/ai/domain/validators/meal_plan_validator.dart';

import 'package:nutrivision/features/recommendations/domain/entities/recipe_entity.dart';

class AiRepositoryImpl
    implements
        AiRepository,
        AiRecommendationSwapRepository,
        AiTargetedMealSwapRepository {
  final AiDataSource _dataSource;

  final AuthSessionService? authSessionService;

  AiRepositoryImpl(
      this._dataSource, {
        this.authSessionService,
      });

  // ==========================================================
  // Central authentication and error protection.
  //
  // The complete repository operation must remain associated
  // with the original authentication session.
  //
  // This includes:
  //
  // - Input validation.
  // - Data source execution.
  // - Response validation.
  // - Immutable snapshot creation.
  // - Final session verification.
  // ==========================================================

  Future<T> _runWithSession<T>(
      Future<T> Function() execute, {
        required NutriAiOperation operation,
      }) async {
    final service = authSessionService;

    AuthSessionSnapshot? session;

    try {
      // ======================================================
      // Capture the original authentication session.
      //
      // Preserve compatibility with independently
      // constructed repositories.
      // ======================================================

      if (service != null) {
        final capturedSession =
        service.capture();

        session = capturedSession;

        service.ensureCurrent(
          capturedSession,
        );

        if (!capturedSession.isAuthenticated) {
          throw const AuthSessionRequiredException();
        }
      }

      // ======================================================
      // Execute the complete repository operation.
      // ======================================================

      final result = await execute();

      // ======================================================
      // Reject successful results from outdated sessions.
      // ======================================================

      if (service != null && session != null) {
        service.ensureCurrent(session);
      }

      return result;
    } catch (error, stackTrace) {
      Object effectiveError = error;

      StackTrace effectiveStackTrace =
          stackTrace;

      // ======================================================
      // Authentication failures take precedence over
      // ordinary network, response or validation failures.
      // ======================================================

      if (service != null && session != null) {
        try {
          service.ensureCurrent(session);
        } catch (
        sessionError,
        sessionStackTrace
        ) {
          effectiveError =
              sessionError;

          effectiveStackTrace =
              sessionStackTrace;
        }
      }

      // ======================================================
      // Preserve existing typed failures.
      //
      // Classify unhandled infrastructure exceptions
      // using the correct operation context.
      // ======================================================

      final failure =
      NutriAiExceptionMapper.fromError(
        effectiveError,

        operation: operation,
      );

      // ======================================================
      // Preserve the effective stack trace without
      // exposing raw exception details to the UI.
      // ======================================================

      Error.throwWithStackTrace(
        failure,

        effectiveStackTrace,
      );
    }
  }

  // ==========================================================
  // Shared input validation.
  // ==========================================================

  static String _requireNonEmptyText(
      String value,
      String field,
      ) {
    final normalized = value.trim();

    if (normalized.isEmpty) {
      throw ArgumentError(
        'Invalid $field.',
      );
    }

    return normalized;
  }

  // ==========================================================
  // Validate meal plan identities.
  // ==========================================================

  static void _validatePlanId(
      String planId,
      ) {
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
  }

  // ==========================================================
  // Generate a complete validated meal plan.
  // ==========================================================

  @override
  Future<MealPlanEntity> generateMealPlan({
    required String prompt,
  }) {
    return _runWithSession<MealPlanEntity>(
          () async {
        // ====================================================
        // Validate the original input.
        // ====================================================

        final request =
        _requireNonEmptyText(
          prompt,
          'prompt',
        );

        // ====================================================
        // Request a generated meal plan.
        // ====================================================

        final generatedPlan =
        await _dataSource.generateMealPlan(
          prompt: request,
        );

        // ====================================================
        // Validate the generated response.
        // ====================================================

        MealPlanValidator.validateGeneratedPlan(
          generatedPlan,
        );

        // ====================================================
        // Create an immutable plan snapshot.
        // ====================================================

        final snapshot =
        MealPlanModel.snapshot(
          generatedPlan,
        );

        // ====================================================
        // Validate the final immutable result.
        // ====================================================

        MealPlanValidator.validateGeneratedPlan(
          snapshot,
        );

        return snapshot;
      },

      operation:
      NutriAiOperation.generatePlan,
    );
  }

  // ==========================================================
  // AI chat.
  //
  // Validate both the input and the returned text.
  // ==========================================================

  @override
  Future<String> sendMessage({
    required String message,
  }) {
    return _runWithSession<String>(
          () async {
        final request =
        _requireNonEmptyText(
          message,
          'message',
        );

        final response =
        await _dataSource.sendMessage(
          message: request,
        );

        final reply =
        response.trim();

        if (reply.isEmpty) {
          throw const FormatException(
            'The AI reply was empty.',
          );
        }

        return reply;
      },

      operation:
      NutriAiOperation.chat,
    );
  }

  // ==========================================================
  // Get recommendations.
  //
  // Return only validated and immutable recipe snapshots.
  //
  // Do not silently interpret malformed recipe data
  // as an exhausted alternative pool.
  // ==========================================================

  @override
  Future<List<RecipeEntity>> getRecommendations({
    required String prompt,
  }) {
    return _runWithSession<List<RecipeEntity>>(
          () async {
        final request =
        _requireNonEmptyText(
          prompt,
          'prompt',
        );

        final recipes =
        await _dataSource.getRecommendations(
          prompt: request,
        );

        // ====================================================
        // An empty result does not independently establish
        // that no alternatives are available.
        //
        // The data source must explicitly report a typed
        // noAlternatives failure when appropriate.
        // ====================================================

        if (recipes.isEmpty) {
          throw const FormatException(
            'The recommendation response was empty.',
          );
        }

        final result =
        <RecipeEntity>[];

        final seenIds =
        <String>{};

        // ====================================================
        // Validate each returned recipe.
        // ====================================================

        for (final recipe in recipes) {
          _validateRecipe(
            recipe,

            isResponse: true,
          );

          final snapshot =
          _snapshotRecipe(recipe);

          _validateRecipe(
            snapshot,

            isResponse: true,
          );

          // ==================================================
          // Prevent duplicate recommendation identities.
          // ==================================================

          if (!seenIds.add(snapshot.id)) {
            throw const FormatException(
              'Duplicate recommendation identity.',
            );
          }

          result.add(snapshot);
        }

        return List<RecipeEntity>.unmodifiable(
          result,
        );
      },

      operation:
      NutriAiOperation.loadRecommendations,
    );
  }

  // ==========================================================
  // Smart recommendation replacement capability.
  // ==========================================================

  @override
  bool get supportsRecommendationSwap =>
      _dataSource is AiRecommendationSwapDataSource;

  // ==========================================================
  // Smart recommendation replacement.
  //
  // Protect the complete operation, including validation
  // of the original input and the replacement response.
  // ==========================================================

  @override
  Future<RecipeEntity> swapRecommendation({
    required String prompt,
    required RecipeEntity currentRecipe,
    required List<RecipeEntity> excludedRecipes,
  }) {
    return _runWithSession<RecipeEntity>(
          () async {
        final request =
        _requireNonEmptyText(
          prompt,
          'prompt',
        );

        // ====================================================
        // Validate the original selected recipe.
        // ====================================================

        _validateRecipe(
          currentRecipe,

          isResponse: false,
        );

        // ====================================================
        // Verify data source capability.
        // ====================================================

        final dataSource =
            _dataSource;

        if (dataSource
        is! AiRecommendationSwapDataSource) {
          throw UnsupportedError(
            'Smart recommendation swap '
                'is not supported.',
          );
        }

        final swapDataSource =
        dataSource
        as AiRecommendationSwapDataSource;

        // ====================================================
        // Capture immutable exclusion snapshots.
        //
        // Always exclude the currently displayed recipe.
        // ====================================================

        final excludedById =
        <String, RecipeEntity>{
          currentRecipe.id:
          _snapshotRecipe(
            currentRecipe,
          ),
        };

        for (final recipe in excludedRecipes) {
          _validateRecipe(
            recipe,

            isResponse: false,
          );

          excludedById.putIfAbsent(
            recipe.id,

                () => _snapshotRecipe(
              recipe,
            ),
          );
        }

        final exclusions =
        List<RecipeEntity>.unmodifiable(
          excludedById.values,
        );

        // ====================================================
        // Request the replacement.
        // ====================================================

        final replacement =
        await swapDataSource.swapRecommendation(
          prompt: request,

          currentRecipe:
          excludedById[currentRecipe.id]!,

          excludedRecipes: exclusions,
        );

        // ====================================================
        // Validate the returned replacement.
        //
        // Response validation failures must be classified
        // as invalidResponse instead of invalidInput.
        // ====================================================

        _validateRecipe(
          replacement,

          isResponse: true,
        );

        // ====================================================
        // Reject duplicate identities and recipe content.
        // ====================================================

        for (final excluded in exclusions) {
          if (replacement.id == excluded.id ||
              _hasDuplicateContent(
                replacement,

                excluded,
              )) {
            throw const FormatException(
              'The replacement duplicates '
                  'an existing recipe.',
            );
          }
        }

        // ====================================================
        // Preserve the requested low-calorie goal.
        // ====================================================

        if (request
            .toLowerCase()
            .contains('low-calorie') &&
            (replacement.calories < 300 ||
                replacement.calories > 400)) {
          throw const FormatException(
            'The replacement does not match '
                'the low-calorie goal.',
          );
        }

        // ====================================================
        // Freeze and validate the replacement.
        // ====================================================

        final snapshot =
        _snapshotRecipe(
          replacement,
        );

        _validateRecipe(
          snapshot,

          isResponse: true,
        );

        return snapshot;
      },

      operation:
      NutriAiOperation.swapRecommendation,
    );
  }

  // ==========================================================
  // Recipe validation.
  //
  // The same validation rules are used for input
  // and response entities.
  //
  // The exception category depends on the origin
  // of the invalid data.
  // ==========================================================

  static void _validateRecipe(
      RecipeEntity recipe, {
        required bool isResponse,
      }) {
    if (recipe.id.trim().isEmpty ||
        recipe.id != recipe.id.trim() ||
        recipe.title.trim().isEmpty) {
      _throwRecipeValidationError(
        'Invalid recipe identity.',

        isResponse: isResponse,
      );
    }

    if (!recipe.calories.isFinite ||
        !recipe.proteinGrams.isFinite ||
        !recipe.carbsGrams.isFinite ||
        !recipe.fatGrams.isFinite ||
        recipe.calories < 0 ||
        recipe.proteinGrams < 0 ||
        recipe.carbsGrams < 0 ||
        recipe.fatGrams < 0 ||
        !recipe.rating.isFinite ||
        recipe.rating < 0 ||
        recipe.rating > 5) {
      _throwRecipeValidationError(
        'Invalid recipe nutrition or rating.',

        isResponse: isResponse,
      );
    }

    // ========================================================
    // Reject incomplete recipe content.
    // ========================================================

    if (recipe.ingredients.isEmpty ||
        recipe.steps.isEmpty ||
        recipe.ingredients.any(
              (ingredient) =>
          ingredient.trim().isEmpty,
        ) ||
        recipe.steps.any(
              (step) =>
          step.trim().isEmpty,
        )) {
      _throwRecipeValidationError(
        'Invalid recipe content.',

        isResponse: isResponse,
      );
    }
  }

  // ==========================================================
  // Throw the correct validation exception.
  // ==========================================================

  static Never _throwRecipeValidationError(
      String message, {
        required bool isResponse,
      }) {
    if (isResponse) {
      throw FormatException(message);
    }

    throw ArgumentError(message);
  }

  // ==========================================================
  // Shared text normalization.
  // ==========================================================

  static String _normalizeText(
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
  // Duplicate recipe protection.
  // ==========================================================

  static bool _hasDuplicateContent(
      RecipeEntity first,
      RecipeEntity second,
      ) {
    // ========================================================
    // Reject duplicate normalized titles.
    // ========================================================

    if (_normalizeText(first.title) ==
        _normalizeText(second.title)) {
      return true;
    }

    // ========================================================
    // Compare ingredient combinations independently
    // of their ordering and letter casing.
    // ========================================================

    final firstIngredients =
    first.ingredients
        .map(_normalizeText)
        .where(
          (item) => item.isNotEmpty,
    )
        .toSet();

    final secondIngredients =
    second.ingredients
        .map(_normalizeText)
        .where(
          (item) => item.isNotEmpty,
    )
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
  // Immutable recipe snapshot.
  // ==========================================================

  static RecipeEntity _snapshotRecipe(
      RecipeEntity recipe,
      ) {
    return RecipeEntity(
      id: recipe.id,

      title: recipe.title,

      description: recipe.description,

      emoji: recipe.emoji,

      isAiGenerated:
      recipe.isAiGenerated,

      rating: recipe.rating,

      calories: recipe.calories,

      proteinGrams:
      recipe.proteinGrams,

      carbsGrams:
      recipe.carbsGrams,

      fatGrams:
      recipe.fatGrams,

      prepTimeLabel:
      recipe.prepTimeLabel,

      difficulty:
      recipe.difficulty,

      ingredients:
      List<String>.unmodifiable(
        recipe.ingredients,
      ),

      steps:
      List<String>.unmodifiable(
        recipe.steps,
      ),
    );
  }

  // ==========================================================
  // Legacy meal swap.
  //
  // Preserve the existing public interface while applying
  // shared replacement nutrition and identity validation.
  // ==========================================================

  @override
  Future<PlannedMeal> swapMeal({
    required String planId,
    required String mealType,
    required List<String> currentFoodNames,
  }) {
    return _runWithSession<PlannedMeal>(
          () async {
        // ====================================================
        // Validate the original request.
        // ====================================================

        _validatePlanId(planId);

        final normalizedType =
        _requireNonEmptyText(
          mealType,
          'meal type',
        ).toLowerCase();

        final expectedMealType =
        normalizedType == 'snacks'
            ? 'snack'
            : normalizedType;

        // ====================================================
        // Capture original food names before awaiting.
        // ====================================================

        final foodNames =
        List<String>.unmodifiable(
          currentFoodNames,
        );

        final currentNames =
        foodNames
            .map(_normalizeText)
            .where(
              (name) =>
          name.isNotEmpty,
        )
            .toSet();

        // ====================================================
        // Request a replacement meal.
        // ====================================================

        final replacement =
        await _dataSource.swapMeal(
          planId: planId,

          mealType: expectedMealType,

          currentFoodNames: foodNames,
        );

        // ====================================================
        // Apply the shared replacement validation rules.
        //
        // The legacy operation provides food names rather
        // than complete excluded meal entities.
        // ====================================================

        MealPlanValidator.validateReplacement(
          replacement,

          expectedMealType:
          expectedMealType,

          excludedMeals:
          const <PlannedMeal>[],
        );

        // ====================================================
        // Reject the original food combination.
        // ====================================================

        final replacementNames =
        replacement.foods
            .map(
              (food) =>
              _normalizeText(
                food.name,
              ),
        )
            .where(
              (name) =>
          name.isNotEmpty,
        )
            .toSet();

        if (currentNames.isNotEmpty &&
            replacementNames.length ==
                currentNames.length &&
            replacementNames.containsAll(
              currentNames,
            )) {
          throw const FormatException(
            'The replacement duplicates '
                'the original meal.',
          );
        }

        // ====================================================
        // Freeze and validate the returned meal.
        // ====================================================

        final snapshot =
        _snapshotMeal(
          replacement,
        );

        MealPlanValidator.validateReplacement(
          snapshot,

          expectedMealType:
          expectedMealType,

          excludedMeals:
          const <PlannedMeal>[],
        );

        return snapshot;
      },

      operation:
      NutriAiOperation.swapPlannedMeal,
    );
  }

  // ==========================================================
  // Targeted meal swap capability.
  // ==========================================================

  @override
  bool get supportsTargetedMealSwap =>
      _dataSource is AiTargetedMealSwapDataSource;

  // ==========================================================
  // Targeted meal replacement.
  //
  // Validate and freeze the complete request and response
  // within the original authentication session.
  // ==========================================================

  @override
  Future<PlannedMeal> swapTargetedMeal({
    required String planId,
    required String prompt,
    required int dayNumber,
    required PlannedMeal currentMeal,
    required List<PlannedMeal> excludedMeals,
  }) {
    return _runWithSession<PlannedMeal>(
          () async {
        // ====================================================
        // Validate the original request.
        // ====================================================

        _validatePlanId(
          planId,
        );

        final request =
        _requireNonEmptyText(
          prompt,
          'prompt',
        );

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
        // Verify data source capability.
        // ====================================================

        final dataSource =
            _dataSource;

        if (dataSource
        is! AiTargetedMealSwapDataSource) {
          throw UnsupportedError(
            'Targeted meal swap '
                'is not supported.',
          );
        }

        final swapDataSource =
        dataSource
        as AiTargetedMealSwapDataSource;

        // ====================================================
        // Capture an immutable target meal.
        // ====================================================

        final target =
        _snapshotMeal(
          currentMeal,
        );

        // ====================================================
        // Capture immutable exclusion snapshots.
        //
        // The original target is always excluded.
        // ====================================================

        final exclusions =
        <PlannedMeal>[
          target,
        ];

        for (final meal in excludedMeals) {
          if (!meal.isValid) {
            throw ArgumentError(
              'Invalid excluded planned meal.',
            );
          }

          final snapshot =
          _snapshotMeal(
            meal,
          );

          final duplicate =
          exclusions.any(
                (existing) =>
                MealPlanValidator
                    .haveDuplicateMealContent(
                  existing,

                  snapshot,
                ),
          );

          if (!duplicate) {
            exclusions.add(
              snapshot,
            );
          }
        }

        final immutableExclusions =
        List<PlannedMeal>.unmodifiable(
          exclusions,
        );

        // ====================================================
        // Request a targeted replacement.
        // ====================================================

        final replacement =
        await swapDataSource.swapTargetedMeal(
          planId: planId,

          prompt: request,

          dayNumber: dayNumber,

          currentMeal: target,

          excludedMeals:
          immutableExclusions,
        );

        // ====================================================
        // Validate replacement identity, meal type,
        // nutrition and excluded meal combinations.
        // ====================================================

        MealPlanValidator.validateReplacement(
          replacement,

          expectedMealType:
          target.normalizedType,

          excludedMeals:
          immutableExclusions,
        );

        // ====================================================
        // Freeze and validate the final replacement.
        // ====================================================

        final snapshot =
        _snapshotMeal(
          replacement,
        );

        MealPlanValidator.validateReplacement(
          snapshot,

          expectedMealType:
          target.normalizedType,

          excludedMeals:
          immutableExclusions,
        );

        return snapshot;
      },

      operation:
      NutriAiOperation.swapPlannedMeal,
    );
  }

  // ==========================================================
  // Immutable meal snapshot.
  // ==========================================================

  static PlannedMeal _snapshotMeal(
      PlannedMeal meal,
      ) {
    return PlannedMeal(
      type:
      meal.normalizedType,

      foods:
      List<PlannedFood>.unmodifiable([
        for (final food in meal.foods)
          PlannedFood(
            name: food.name,

            grams: food.grams,

            calories: food.calories,

            proteinGrams:
            food.proteinGrams,

            carbsGrams:
            food.carbsGrams,

            fatGrams:
            food.fatGrams,
          ),
      ]),
    );
  }
}
