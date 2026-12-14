
import 'package:nutrivision/core/services/auth_session_service.dart';

import 'package:nutrivision/features/favorites/domain/entities/favorite_item_entity.dart';
import 'package:nutrivision/features/favorites/domain/repositories/favorites_repository.dart';

import 'package:nutrivision/features/recommendations/domain/entities/recipe_entity.dart';
import 'package:nutrivision/features/recommendations/domain/repositories/recipe_repository.dart';

class GetRecipeDetailsUseCase {
  final RecipeRepository repository;

  final FavoritesRepository? favoritesRepository;

  final AuthSessionService? authSessionService;

  const GetRecipeDetailsUseCase(
      this.repository, {
        this.favoritesRepository,
        this.authSessionService,
      });

  // ==========================================================
  // Resolve recipe details within the original session.
  // ==========================================================

  Future<RecipeEntity?> call(
      String id, {
        RecipeEntity? initialRecipe,
      }) async {
    final service = authSessionService;

    // Preserve compatibility with independently constructed
    // use cases and existing tests.

    if (service == null) {
      return _resolveLegacyRecipe(
        id,
        initialRecipe: initialRecipe,
      );
    }

    // Capture the session before accessing any recipe data.

    final session = service.capture();

    service.ensureCurrent(session);

    try {
      final recipe = await _resolveOwnedRecipe(
        id,
        service: service,
        session: session,
      );

      // Never return data belonging to an old session.

      service.ensureCurrent(session);

      return recipe;
    } catch (_) {
      // Authentication errors take precedence over
      // ordinary repository errors.

      service.ensureCurrent(session);

      rethrow;
    }
  }

  // ==========================================================
  // Resolve a recipe from trusted current-session sources.
  //
  // Do not trust initialRecipe as proof of account ownership.
  // ==========================================================

  Future<RecipeEntity?> _resolveOwnedRecipe(
      String id, {
        required AuthSessionService service,
        required AuthSessionSnapshot session,
      }) async {
    service.ensureCurrent(session);

    if (!_isValidIdentity(id)) {
      return null;
    }

    // ========================================================
    // Source 1: current-session recipe repository.
    //
    // Supports built-in recipes and AI-generated recipes
    // stored inside the protected recipe cache.
    // ========================================================

    final cachedRecipe =
    await repository.getRecipeById(id);

    service.ensureCurrent(session);

    if (cachedRecipe != null) {
      return _validateAndFreeze(
        cachedRecipe,
        id,
      );
    }

    // ========================================================
    // Source 2: current-account favorites.
    //
    // A saved recipe may remain available after the
    // generated recipe cache has been cleared.
    // ========================================================

    final favorites = favoritesRepository;

    if (favorites == null) {
      return null;
    }

    service.ensureCurrent(session);

    final items = await favorites.getFavorites();

    service.ensureCurrent(session);

    RecipeEntity? ownedRecipe;

    for (final item in items) {
      if (item.type != FavoriteType.recipe ||
          item.id != id) {
        continue;
      }

      if (!item.hasRecipeSnapshot) {
        continue;
      }

      final snapshot = item.recipeSnapshot;

      if (snapshot == null ||
          !_isValidSnapshot(snapshot, id)) {
        continue;
      }

      // Reject ambiguous duplicate recipe identities.

      if (ownedRecipe != null) {
        throw const FormatException(
          'Duplicate saved recipe identity.',
        );
      }

      ownedRecipe = snapshot;
    }

    service.ensureCurrent(session);

    if (ownedRecipe == null) {
      return null;
    }

    final snapshot = _freezeRecipe(
      ownedRecipe,
    );

    service.ensureCurrent(session);

    return snapshot;
  }

  // ==========================================================
  // Legacy compatibility.
  //
  // This path does not provide account ownership protection.
  // Production must inject AuthSessionService.
  // ==========================================================

  Future<RecipeEntity?> _resolveLegacyRecipe(
      String id, {
        RecipeEntity? initialRecipe,
      }) async {
    if (!_isValidIdentity(id)) {
      return null;
    }

    if (initialRecipe != null &&
        _isValidSnapshot(initialRecipe, id)) {
      return _freezeRecipe(initialRecipe);
    }

    final recipe =
    await repository.getRecipeById(id);

    if (recipe == null) {
      return null;
    }

    return _validateAndFreeze(
      recipe,
      id,
    );
  }

  // ==========================================================
  // Recipe identity validation.
  // ==========================================================

  static bool _isValidIdentity(
      String id,
      ) {
    return id.trim().isNotEmpty &&
        id == id.trim();
  }

  // ==========================================================
  // Validate repository output before accepting it.
  // ==========================================================

  static RecipeEntity _validateAndFreeze(
      RecipeEntity recipe,
      String expectedId,
      ) {
    if (!_isValidSnapshot(
      recipe,
      expectedId,
    )) {
      throw const FormatException(
        'Invalid recipe details.',
      );
    }

    return _freezeRecipe(recipe);
  }

  // ==========================================================
  // Basic recipe content validation.
  // ==========================================================

  static bool _isValidSnapshot(
      RecipeEntity recipe,
      String expectedId,
      ) {
    return _isValidIdentity(expectedId) &&
        recipe.id == expectedId &&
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
              (step) =>
          step.trim().isNotEmpty,
        );
  }

  // ==========================================================
  // Create an immutable recipe snapshot.
  // ==========================================================

  static RecipeEntity _freezeRecipe(
      RecipeEntity recipe,
      ) {
    return RecipeEntity(
      id: recipe.id,
      title: recipe.title,
      description: recipe.description,
      emoji: recipe.emoji,

      isAiGenerated: recipe.isAiGenerated,

      rating: recipe.rating,

      calories: recipe.calories,

      proteinGrams: recipe.proteinGrams,

      carbsGrams: recipe.carbsGrams,

      fatGrams: recipe.fatGrams,

      prepTimeLabel: recipe.prepTimeLabel,

      difficulty: recipe.difficulty,

      ingredients: List<String>.unmodifiable(
        recipe.ingredients,
      ),

      steps: List<String>.unmodifiable(
        recipe.steps,
      ),
    );
  }
}
