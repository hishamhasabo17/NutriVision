
import 'package:nutrivision/core/services/auth_session_service.dart';

import 'package:nutrivision/features/recommendations/data/datasources/recipe_mock_datasource.dart';
import 'package:nutrivision/features/recommendations/domain/entities/recipe_entity.dart';
import 'package:nutrivision/features/recommendations/domain/repositories/recipe_repository.dart';

class RecipeRepositoryImpl implements RecipeRepository {
  final RecipeMockDataSource mockDataSource;

  const RecipeRepositoryImpl({
    required this.mockDataSource,
  });

  // ==========================================================
  // Validate the original recipe session.
  //
  // Protect both central session tracking and legacy
  // user identity tracking.
  // ==========================================================

  void _ensureSession(
      AuthSessionSnapshot? session,
      String? expectedUserId,
      ) {
    mockDataSource.ensureSession(session);

    if (expectedUserId == null ||
        mockDataSource.activeUserId != expectedUserId) {
      throw const AuthSessionChangedException();
    }
  }

  // ==========================================================
  // Execute a repository operation within the original
  // authentication session.
  //
  // Never return results belonging to an invalidated session.
  // ==========================================================

  Future<T> _runWithSession<T>(
      Future<T> Function() operation,
      ) async {
    final session =
    mockDataSource.captureSession();

    final expectedUserId =
        mockDataSource.activeUserId;

    // Validate before accessing recipe storage.

    _ensureSession(
      session,
      expectedUserId,
    );

    try {
      final result = await operation();

      // Validate again after the asynchronous operation.

      _ensureSession(
        session,
        expectedUserId,
      );

      return result;
    } catch (_) {
      // Authentication failures take precedence over
      // ordinary repository failures.

      _ensureSession(
        session,
        expectedUserId,
      );

      rethrow;
    }
  }

  // ==========================================================
  // Create an immutable recipe snapshot.
  //
  // Prevent callers from modifying cached recipe content.
  // ==========================================================

  static RecipeEntity _snapshotRecipe(
      RecipeEntity recipe,
      ) {
    return RecipeEntity(
      id: recipe.id,
      title: recipe.title,
      description: recipe.description,
      emoji: recipe.emoji,
      prepTimeLabel: recipe.prepTimeLabel,
      difficulty: recipe.difficulty,
      calories: recipe.calories,
      proteinGrams: recipe.proteinGrams,
      carbsGrams: recipe.carbsGrams,
      fatGrams: recipe.fatGrams,
      rating: recipe.rating,
      isAiGenerated: recipe.isAiGenerated,

      ingredients: List<String>.unmodifiable(
        recipe.ingredients,
      ),

      steps: List<String>.unmodifiable(
        recipe.steps,
      ),
    );
  }

  // ==========================================================
  // Validate recipe identity and basic recipe content.
  // ==========================================================

  static bool _isValidRecipe(
      RecipeEntity recipe,
      ) {
    return recipe.id.trim().isNotEmpty &&
        recipe.id == recipe.id.trim() &&
        recipe.title.trim().isNotEmpty &&
        recipe.rating.isFinite &&
        recipe.rating >= 0 &&
        recipe.rating <= 5 &&
        recipe.calories >= 0 &&
        recipe.proteinGrams >= 0 &&
        recipe.carbsGrams >= 0 &&
        recipe.fatGrams >= 0 &&
        recipe.ingredients.isNotEmpty &&
        recipe.steps.isNotEmpty &&
        recipe.ingredients.every(
              (ingredient) =>
          ingredient.trim().isNotEmpty,
        ) &&
        recipe.steps.every(
              (step) => step.trim().isNotEmpty,
        );
  }

  // ==========================================================
  // Retrieve an exact recipe by its identity.
  // ==========================================================

  @override
  Future<RecipeEntity?> getRecipeById(
      String id,
      ) {
    return _runWithSession<RecipeEntity?>(
          () async {
        // Reject invalid or non-canonical identities.

        if (id.trim().isEmpty ||
            id != id.trim()) {
          return null;
        }

        final recipe =
        await mockDataSource.getRecipeById(id);

        // Missing recipes are not repository failures.

        if (recipe == null) {
          return null;
        }

        // Never return a different recipe as a fallback.

        if (recipe.id != id) {
          throw const FormatException(
            'Unexpected recipe identity.',
          );
        }

        if (!_isValidRecipe(recipe)) {
          throw const FormatException(
            'Invalid recipe content.',
          );
        }

        return _snapshotRecipe(recipe);
      },
    );
  }

  // ==========================================================
  // Retrieve an immutable list of valid, unique recipes.
  // ==========================================================

  @override
  Future<List<RecipeEntity>> getRecipes() {
    return _runWithSession<List<RecipeEntity>>(
          () async {
        final recipes =
        await mockDataSource.getRecipes();

        final seenIds = <String>{};

        final snapshots = <RecipeEntity>[];

        for (final recipe in recipes) {
          // Ignore malformed recipe entries.

          if (!_isValidRecipe(recipe)) {
            continue;
          }

          // Preserve unique recipe identities.

          if (!seenIds.add(recipe.id)) {
            continue;
          }

          snapshots.add(
            _snapshotRecipe(recipe),
          );
        }

        return List<RecipeEntity>.unmodifiable(
          snapshots,
        );
      },
    );
  }
}
