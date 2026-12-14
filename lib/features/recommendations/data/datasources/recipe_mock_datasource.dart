
import 'dart:async';

import 'package:flutter/foundation.dart' show listEquals;

import 'package:nutrivision/core/services/auth_session_service.dart';
import 'package:nutrivision/features/recommendations/data/models/recipe_model.dart';

class RecipeMockDataSource {
  static const int maxCachedRecipes = 100;

  final String? Function()? currentUserId;

  final AuthSessionService? authSessionService;

  StreamSubscription<AuthSessionSnapshot>?
  _sessionSubscription;

  AuthSessionSnapshot? _cacheSession;

  bool _disposed = false;

  Future<void>? _disposeFuture;

  RecipeMockDataSource({
    this.currentUserId,
    this.authSessionService,
  }) {
    _initializeSessionTracking();
  }

  // ==========================================================
  // Built-in recipes.
  // ==========================================================

  static const List<RecipeModel> _recipes = [
    RecipeModel(
      id: 'recipe_lemon_herb_chicken_bowl',
      title: 'Lemon Herb Chicken Bowl',
      description:
      'High-protein grilled chicken bowl tossed with zesty lemon, herbs, and steamed rice.',
      emoji: '🍗',
      isAiGenerated: true,
      rating: 4.8,
      calories: 480,
      proteinGrams: 52,
      prepTimeLabel: '20m',
      difficulty: 'Easy',
      ingredients: [
        '200g Chicken breast',
        '150g Cooked rice',
        '1 Lemon, juiced',
      ],
      steps: [
        'Season chicken with lemon and herbs.',
        'Grill 6 min each side.',
        'Serve over rice with salad.',
      ],
    ),
    RecipeModel(
      id: 'recipe_tuna_potato_bowl',
      title: 'Tuna Potato Bowl',
      description:
      'Balanced high-protein dinner pairing flaky tuna with roasted sweet potato and greens.',
      emoji: '🐟',
      isAiGenerated: true,
      rating: 4.7,
      calories: 460,
      proteinGrams: 42,
      prepTimeLabel: '25m',
      difficulty: 'Easy',
      ingredients: [
        '150g Tuna in water',
        '150g Baked sweet potato',
        '100g Steamed broccoli',
      ],
      steps: [
        'Roast cubed sweet potato until tender.',
        'Drain tuna and flake with lemon juice.',
        'Assemble bowl with steamed broccoli.',
      ],
    ),
  ];

  // ==========================================================
  // Generated recipe cache.
  // ==========================================================

  final Map<String, RecipeModel> _generated = {};

  String? _cacheUserId;

  // ==========================================================
  // Active user identity.
  //
  // The central authentication service takes precedence
  // over the legacy UID callback when provided.
  // ==========================================================

  String? get activeUserId {
    if (_disposed) {
      return null;
    }

    final service = authSessionService;

    if (service != null) {
      try {
        return service.capture().uid;
      } catch (_) {
        return null;
      }
    }

    return currentUserId == null
        ? 'nutrivision_local_recipe_store'
        : currentUserId!();
  }

  int get cachedRecipeCount {
    _synchronizeSession();

    return _generated.length;
  }

  // ==========================================================
  // Initialize central session tracking.
  // ==========================================================

  void _initializeSessionTracking() {
    final service = authSessionService;

    if (service == null) {
      return;
    }

    _synchronizeSession();

    _sessionSubscription = service.changes.listen(
          (_) {
        if (_disposed) {
          return;
        }

        _synchronizeSession();
      },
      onError: (
          Object error,
          StackTrace stackTrace,
          ) {
        _clearCacheSession();
      },
      onDone: _clearCacheSession,
    );

    // Revalidate after subscribing.

    _synchronizeSession();
  }

  // ==========================================================
  // Cache lifecycle protection.
  // ==========================================================

  void _ensureAvailable() {
    if (_disposed) {
      throw StateError(
        'RecipeMockDataSource has been disposed.',
      );
    }
  }

  // ==========================================================
  // Capture the original authentication session before
  // starting asynchronous AI generation.
  //
  // Null is returned only for legacy stores that do not
  // use the central authentication session service.
  // ==========================================================

  AuthSessionSnapshot? captureSession() {
    _ensureAvailable();

    _synchronizeSession();

    final service = authSessionService;

    if (service == null) {
      if (activeUserId == null) {
        throw StateError(
          'An authenticated user is required.',
        );
      }

      return null;
    }

    final session = service.capture();

    service.ensureCurrent(session);

    return session;
  }

  // ==========================================================
  // Validate the originally captured session.
  // ==========================================================

  void ensureSession(
      AuthSessionSnapshot? session,
      ) {
    _ensureAvailable();

    _synchronizeSession();

    final service = authSessionService;

    if (service == null) {
      if (session != null) {
        throw const AuthSessionChangedException();
      }

      if (activeUserId == null) {
        throw StateError(
          'An authenticated user is required.',
        );
      }

      return;
    }

    if (session == null) {
      throw const AuthSessionChangedException();
    }

    service.ensureCurrent(session);

    if (_cacheSession != session) {
      throw const AuthSessionChangedException();
    }
  }

  // ==========================================================
  // Clear generated recipes and their session ownership.
  //
  // Built-in recipes are never modified.
  // ==========================================================

  void _clearCacheSession() {
    _generated.clear();

    _cacheUserId = null;

    _cacheSession = null;
  }

  // ==========================================================
  // Session isolation.
  //
  // Central mode compares the complete session snapshot,
  // including its UID, generation and service ownership.
  //
  // Legacy mode preserves existing UID-based behavior.
  // ==========================================================

  void _synchronizeSession() {
    if (_disposed) {
      _clearCacheSession();

      return;
    }

    final service = authSessionService;

    if (service != null) {
      AuthSessionSnapshot session;

      try {
        session = service.capture();
      } catch (_) {
        _clearCacheSession();

        return;
      }

      if (_cacheSession != session) {
        _generated.clear();

        _cacheSession = session;

        _cacheUserId = session.uid;
      }

      return;
    }

    final userId = activeUserId;

    if (_cacheUserId != userId) {
      _generated.clear();

      _cacheUserId = userId;
    }
  }

  // ==========================================================
  // Explicitly clear generated recipes.
  // ==========================================================

  void clearGeneratedRecipes() {
    _ensureAvailable();

    _clearCacheSession();

    _synchronizeSession();
  }

  // ==========================================================
  // Cache generated recipes.
  //
  // The original session must be provided when using
  // the central authentication session service.
  //
  // Validate the entire batch before committing changes.
  // ==========================================================

  void cacheGeneratedRecipes(
      Iterable<RecipeModel> recipes, {
        AuthSessionSnapshot? expectedSession,
      }) {
    _ensureAvailable();

    _synchronizeSession();

    // Capture the legacy UID for compatibility with
    // independently constructed recipe stores.

    final expectedUserId = activeUserId;

    if (expectedUserId == null) {
      throw const AuthSessionRequiredException();
    }

    ensureSession(expectedSession);

    // ========================================================
    // Prepare an isolated pending cache.
    // ========================================================

    final pending = Map<String, RecipeModel>.from(
      _generated,
    );

    // ========================================================
    // Validate and freeze every generated recipe.
    // ========================================================

    for (final recipe in recipes) {
      if (!_isValidGeneratedRecipe(recipe)) {
        throw const FormatException(
          'Invalid generated recipe.',
        );
      }

      final conflictsWithBuiltIn = _recipes.any(
            (item) => item.id == recipe.id,
      );

      if (conflictsWithBuiltIn) {
        throw StateError(
          'Generated recipe conflicts with a built-in recipe.',
        );
      }

      final existing = pending[recipe.id];

      if (existing != null) {
        if (!_hasSameContent(existing, recipe)) {
          throw StateError(
            'Generated recipe identity conflict.',
          );
        }

        // An identical recipe does not need another entry.

        continue;
      }

      pending[recipe.id] = _freezeRecipe(recipe);
    }

    // ========================================================
    // Enforce the bounded cache size.
    //
    // Remove the oldest inserted recipes first.
    // ========================================================

    while (pending.length > maxCachedRecipes) {
      pending.remove(
        pending.keys.first,
      );
    }

    // ========================================================
    // Final session verification before committing.
    //
    // Never publish generated recipes belonging to
    // a different authentication session.
    // ========================================================

    ensureSession(expectedSession);

    if (activeUserId != expectedUserId) {
      throw const AuthSessionChangedException();
    }

    // ========================================================
    // Commit the entire validated batch atomically.
    // ========================================================

    _generated
      ..clear()
      ..addAll(pending);
  }

  // ==========================================================
  // Get all available recipes.
  // ==========================================================

  Future<List<RecipeModel>> getRecipes() async {
    _ensureAvailable();

    _synchronizeSession();

    return [
      ..._recipes,
      ..._generated.values,
    ];
  }

  // ==========================================================
  // Retrieve a recipe by its exact ID.
  // ==========================================================

  Future<RecipeModel?> getRecipeById(
      String id,
      ) async {
    _ensureAvailable();

    _synchronizeSession();

    if (id.trim().isEmpty) {
      return null;
    }

    for (final recipe in _recipes) {
      if (recipe.id == id) {
        return recipe;
      }
    }

    return _generated[id];
  }

  // ==========================================================
  // Validate generated recipe identity and data.
  // ==========================================================

  static bool _isValidGeneratedRecipe(
      RecipeModel recipe,
      ) {
    return recipe.id.trim().isNotEmpty &&
        recipe.title.trim().isNotEmpty &&
        recipe.isAiGenerated &&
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
              (item) => item.trim().isNotEmpty,
        ) &&
        recipe.steps.every(
              (item) => item.trim().isNotEmpty,
        );
  }

  // ==========================================================
  // Detect conflicting recipe identities.
  // ==========================================================

  static bool _hasSameContent(
      RecipeModel first,
      RecipeModel second,
      ) {
    return first.id == second.id &&
        first.title == second.title &&
        first.description == second.description &&
        first.emoji == second.emoji &&
        first.isAiGenerated == second.isAiGenerated &&
        first.rating == second.rating &&
        first.calories == second.calories &&
        first.proteinGrams == second.proteinGrams &&
        first.carbsGrams == second.carbsGrams &&
        first.fatGrams == second.fatGrams &&
        first.prepTimeLabel == second.prepTimeLabel &&
        first.difficulty == second.difficulty &&
        listEquals(
          first.ingredients,
          second.ingredients,
        ) &&
        listEquals(
          first.steps,
          second.steps,
        );
  }

  // ==========================================================
  // Protect cached recipe lists from external mutation.
  // ==========================================================

  static RecipeModel _freezeRecipe(
      RecipeModel recipe,
      ) {
    return RecipeModel(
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

  // ==========================================================
  // Dispose session tracking and generated cache.
  //
  // Multiple dispose calls share the same future.
  // ==========================================================

  Future<void> dispose() {
    return _disposeFuture ??= _disposeInternal();
  }

  Future<void> _disposeInternal() async {
    _disposed = true;

    _clearCacheSession();

    final subscription = _sessionSubscription;

    _sessionSubscription = null;

    await subscription?.cancel();
  }
}
