
import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'package:nutrivision/core/services/auth_session_service.dart';
import 'package:nutrivision/features/ai/domain/failures/nutri_ai_failure.dart';

import 'package:nutrivision/features/favorites/domain/entities/favorite_item_entity.dart';
import 'package:nutrivision/features/favorites/domain/repositories/favorites_repository.dart';
import 'package:nutrivision/features/favorites/domain/usecases/toggle_favorite_usecase.dart';

import 'package:nutrivision/features/meal_tracking/domain/entities/meal_entity.dart';
import 'package:nutrivision/features/meal_tracking/domain/repositories/meal_repository.dart';
import 'package:nutrivision/features/meal_tracking/domain/usecases/update_meal_usecase.dart';

import 'package:nutrivision/features/recommendations/domain/entities/recipe_entity.dart';
import 'package:nutrivision/features/recommendations/domain/usecases/get_recipe_details_usecase.dart';
import 'package:nutrivision/features/recommendations/presentation/cubit/recipe_details_state.dart';

class RecipeDetailsCubit extends Cubit<RecipeDetailsState> {
  final GetRecipeDetailsUseCase getRecipeDetailsUseCase;
  final FavoritesRepository favoritesRepository;
  final ToggleFavoriteUseCase toggleFavoriteUseCase;
  final UpdateMealUseCase updateMealUseCase;

  // ==========================================================
  // Central authentication session.
  // ==========================================================

  final AuthSessionService? authSessionService;

  AuthSessionSnapshot? _authSession;

  StreamSubscription<AuthSessionSnapshot>?
  _authSessionSubscription;

  bool _sessionInvalidated = false;
  bool _isClosing = false;

  // ==========================================================
  // Favorite synchronization.
  // ==========================================================

  StreamSubscription<List<FavoriteItemEntity>>?
  _favoritesSub;

  Timer? _favoriteCheckTimer;

  int _favoritesRevision = 0;
  int _favoriteWatchId = 0;

  bool _isTogglingFavorite = false;

  // ==========================================================
  // Planned recipe synchronization.
  // ==========================================================

  StreamSubscription<Set<String>>?
  _plannedRecipeSub;

  Timer? _plannedRecipeCheckTimer;

  int _plannedRecipeWatchId = 0;

  // ==========================================================
  // Request ownership.
  // ==========================================================

  int _requestId = 0;

  String? _requestedRecipeId;
  RecipeEntity? _initialRecipe;

  // Legacy meal session compatibility.

  bool _hasCapturedMealSession = false;
  String? _mealSession;

  RecipeDetailsCubit({
    required this.getRecipeDetailsUseCase,
    required this.favoritesRepository,
    required this.toggleFavoriteUseCase,
    required this.updateMealUseCase,
    this.authSessionService,
  }) : super(const RecipeDetailsState()) {
    _initializeAuthSession();
  }

  // ==========================================================
  // Lifecycle.
  // ==========================================================

  bool get _isAvailable =>
      !isClosed && !_isClosing;

  bool get isTogglingFavorite =>
      _isTogglingFavorite;

  bool get _canInteract =>
      _isAvailable &&
          !_sessionInvalidated &&
          !state.isSessionInvalid &&
          _checkCentralSession();

  // ==========================================================
  // Initialize authentication session tracking.
  // ==========================================================

  void _initializeAuthSession() {
    final service = authSessionService;

    // Compatibility with independently constructed
    // Cubits and existing tests.

    if (service == null) {
      return;
    }

    try {
      _authSession = service.capture();

      _authSessionSubscription =
          service.changes.listen(
                (_) {
              _checkCentralSession();
            },
            onError: (
                Object error,
                StackTrace stackTrace,
                ) {
              _invalidateSession();
            },
            onDone: () {
              _invalidateSession();
            },
          );

      // Revalidate after attaching the subscription.

      _checkCentralSession();
    } catch (error) {
      final failure = _classifyFailure(
        error,
        NutriAiOperation.authentication,
      );

      _invalidateSession(
        failure: failure.invalidatesSession
            ? failure
            : null,
      );
    }
  }

  // ==========================================================
  // Verify the originally captured authentication session.
  // ==========================================================

  bool _checkCentralSession() {
    if (!_isAvailable ||
        _sessionInvalidated ||
        state.isSessionInvalid) {
      return false;
    }

    final service = authSessionService;

    if (service == null) {
      return true;
    }

    final session = _authSession;

    try {
      if (session != null &&
          service.isCurrent(session)) {
        return true;
      }
    } catch (_) {
      // Treat tracking failures as invalid sessions.
    }

    _invalidateSession();

    return false;
  }

  // ==========================================================
  // Typed failure classification.
  // ==========================================================

  NutriAiFailure _classifyFailure(
      Object error,
      NutriAiOperation operation,
      ) {
    return NutriAiFailureMapper.fromError(
      error,
      operation: operation,
    );
  }

  bool _handleSessionFailure(
      NutriAiFailure failure,
      ) {
    if (!failure.invalidatesSession) {
      return false;
    }

    _invalidateSession(failure: failure);

    return true;
  }

  // ==========================================================
  // Safe subscription cancellation.
  // ==========================================================

  Future<void> _cancelSubscription(
      StreamSubscription<dynamic>? subscription,
      ) async {
    try {
      await subscription?.cancel();
    } catch (_) {
      debugPrint(
        '[RecipeDetails] Subscription cancellation failed',
      );
    }
  }

  void _cancelTimers() {
    _favoriteCheckTimer?.cancel();
    _favoriteCheckTimer = null;

    _plannedRecipeCheckTimer?.cancel();
    _plannedRecipeCheckTimer = null;
  }

  // ==========================================================
  // Permanently invalidate the original session.
  //
  // Never allow this Cubit to adopt a different account.
  // ==========================================================

  void _invalidateSession({
    NutriAiFailure? failure,
  }) {
    if (!_isAvailable || _sessionInvalidated) {
      return;
    }

    _sessionInvalidated = true;

    // Reject all outstanding asynchronous results.

    _requestId++;
    _favoritesRevision++;
    _favoriteWatchId++;
    _plannedRecipeWatchId++;

    // Clear all session-owned data.

    _authSession = null;

    _requestedRecipeId = null;
    _initialRecipe = null;

    _mealSession = null;
    _hasCapturedMealSession = false;

    _isTogglingFavorite = false;

    _cancelTimers();

    final authSubscription =
        _authSessionSubscription;

    final favoritesSubscription =
        _favoritesSub;

    final plannedSubscription =
        _plannedRecipeSub;

    _authSessionSubscription = null;
    _favoritesSub = null;
    _plannedRecipeSub = null;

    // Replace the entire presentation state.

    emit(
      RecipeDetailsState.invalidated(
        failure: failure,
      ),
    );

    unawaited(
      _cancelSubscription(authSubscription),
    );

    unawaited(
      _cancelSubscription(favoritesSubscription),
    );

    unawaited(
      _cancelSubscription(plannedSubscription),
    );
  }

  // ==========================================================
  // Legacy meal session protection.
  // ==========================================================

  MealSessionGuard? get _mealSessionGuard {
    final repository = updateMealUseCase.repository;

    return repository is MealSessionGuard
        ? repository as MealSessionGuard
        : null;
  }

  void _captureMealSession() {
    if (_hasCapturedMealSession) {
      return;
    }

    final session =
    _mealSessionGuard?.captureSession();

    _mealSessionGuard?.ensureSession(session);

    _mealSession = session;
    _hasCapturedMealSession = true;
  }

  void _ensureMealSession() {
    if (!_hasCapturedMealSession) {
      throw const AuthSessionChangedException();
    }

    _mealSessionGuard?.ensureSession(
      _mealSession,
    );
  }

  bool _verifyMealSession({
    required NutriAiOperation operation,
  }) {
    try {
      _ensureMealSession();

      return true;
    } catch (error) {
      final failure = _classifyFailure(
        error,
        operation,
      );

      _invalidateSession(
        failure: failure.invalidatesSession
            ? failure
            : NutriAiFailure(
          type: NutriAiFailureType.sessionChanged,
          operation: operation,
        ),
      );

      return false;
    }
  }

  // ==========================================================
  // Request ownership protection.
  // ==========================================================

  bool _isCurrentRequest(int requestId) {
    return _canInteract &&
        requestId == _requestId;
  }

  bool _isCurrentRecipe(
      int requestId,
      RecipeEntity recipe,
      ) {
    return _isCurrentRequest(requestId) &&
        _requestedRecipeId == recipe.id &&
        identical(state.recipe, recipe);
  }

  // ==========================================================
  // Validate recipe identity and basic content.
  // ==========================================================

  static bool _isValidRecipe(
      RecipeEntity recipe,
      String expectedId,
      ) {
    return recipe.id == expectedId &&
        recipe.id.trim().isNotEmpty &&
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
              (item) => item.trim().isNotEmpty,
        ) &&
        recipe.steps.every(
              (item) => item.trim().isNotEmpty,
        );
  }

  // ==========================================================
  // Create an immutable recipe snapshot.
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
  // Recipe loading.
  // ==========================================================

  Future<void> loadRecipe(
      String recipeId, {
        RecipeEntity? initialRecipe,
      }) async {
    if (!_canInteract ||
        state.isAddingToMealPlan ||
        _isTogglingFavorite) {
      return;
    }

    final requestId = ++_requestId;

    _favoritesRevision++;
    _favoriteWatchId++;
    _plannedRecipeWatchId++;

    _cancelTimers();

    _requestedRecipeId = recipeId;
    _initialRecipe = null;

    final previousFavorites = _favoritesSub;
    final previousPlanned = _plannedRecipeSub;

    _favoritesSub = null;
    _plannedRecipeSub = null;

    emit(
      const RecipeDetailsState(
        isLoading: true,
        favoriteStatus:
        RecipeFavoriteCheckStatus.checking,
        plannedRecipeStatus:
        PlannedRecipeCheckStatus.checking,
      ),
    );

    try {
      // Stop observing the previous recipe.

      await Future.wait<void>([
        _cancelSubscription(previousFavorites),
        _cancelSubscription(previousPlanned),
      ]);

      if (!_isCurrentRequest(requestId)) {
        return;
      }

      // Reject empty or non-canonical recipe IDs.

      if (recipeId.trim().isEmpty ||
          recipeId != recipeId.trim()) {
        throw ArgumentError(
          'Invalid recipe identity.',
        );
      }

      // Capture the original meal session before loading.

      try {
        _captureMealSession();
        _ensureMealSession();
      } catch (error) {
        final failure = _classifyFailure(
          error,
          NutriAiOperation.recipeDetails,
        );

        _invalidateSession(
          failure: failure.invalidatesSession
              ? failure
              : null,
        );

        return;
      }

      // Validate the supplied initial recipe.


      // Only retain caller-provided snapshots in
      // legacy mode. Production resolves account-owned
      // recipe content through the protected use case.

      if (authSessionService == null &&
          initialRecipe != null &&
          _isValidRecipe(
            initialRecipe,
            recipeId,
          )) {
        _initialRecipe =
            _snapshotRecipe(initialRecipe);
      }


      final recipe = await getRecipeDetailsUseCase(
        recipeId,
        initialRecipe: _initialRecipe,
      );

      if (!_isCurrentRequest(requestId)) {
        return;
      }

      if (!_verifyMealSession(
        operation: NutriAiOperation.recipeDetails,
      )) {
        return;
      }

      // A missing recipe is distinct from a
      // malformed response or a network failure.

      if (recipe == null || recipe.id != recipeId) {
        _initialRecipe = null;

        emit(
          state.copyWith(
            isLoading: false,
            clearRecipe: true,
            isRecipeUnavailable: true,
            errorMessage:
            'Recipe could not be found.',
          ),
        );

        return;
      }

      if (!_isValidRecipe(recipe, recipeId)) {
        _initialRecipe = null;

        throw const FormatException(
          'Invalid recipe details.',
        );
      }

      final snapshot = _snapshotRecipe(recipe);

      if (!_isCurrentRequest(requestId)) {
        return;
      }

      _initialRecipe = snapshot;

      // Display accepted content independently of
      // favorite and meal plan status.

      emit(
        state.copyWith(
          isLoading: false,
          recipe: snapshot,
          isRecipeUnavailable: false,
          isSaved: false,
          isAddedToMealPlan: false,
          favoriteStatus:
          RecipeFavoriteCheckStatus.checking,
          plannedRecipeStatus:
          updateMealUseCase
              .supportsPlannedRecipeStatus
              ? PlannedRecipeCheckStatus.checking
              : PlannedRecipeCheckStatus.confirmed,
          clearError: true,
          clearFavoriteFailure: true,
          clearMealPlanFailure: true,
        ),
      );

      // Synchronize independent statuses concurrently.

      await Future.wait<void>([
        _loadFavoriteStatus(
          recipe: snapshot,
          requestId: requestId,
        ),
        _watchPlannedRecipeStatus(),
      ]);
    } catch (error) {
      if (!_isCurrentRequest(requestId)) {
        return;
      }

      final failure = _classifyFailure(
        error,
        NutriAiOperation.recipeDetails,
      );

      if (_handleSessionFailure(failure)) {
        return;
      }

      if (_hasCapturedMealSession &&
          !_verifyMealSession(
            operation:
            NutriAiOperation.recipeDetails,
          )) {
        return;
      }

      debugPrint(
        '[RecipeDetails] Load failed: '
            '${failure.type.name}',
      );

      emit(
        state.copyWith(
          isLoading: false,
          failure: failure,
        ),
      );
    }
  }

  // ==========================================================
  // Retry the originally requested recipe.
  // ==========================================================

  Future<void> retryRecipe() async {
    if (!_canInteract ||
        !state.canRetryRecipe ||
        _isTogglingFavorite) {
      return;
    }

    final recipeId = _requestedRecipeId;

    if (recipeId == null ||
        recipeId.trim().isEmpty) {
      return;
    }

    await loadRecipe(
      recipeId,
      initialRecipe: _initialRecipe,
    );
  }

  // ==========================================================
  // Public favorite status refresh.
  // ==========================================================

  Future<void> refreshFavoriteStatus() async {
    if (!_canInteract ||
        !state.canRefreshFavoriteStatus) {
      return;
    }

    final recipe = state.recipe;

    if (recipe == null) {
      return;
    }

    await _loadFavoriteStatus(
      recipe: recipe,
      requestId: _requestId,
    );
  }

  // ==========================================================
  // Reactive favorite status synchronization.
  // ==========================================================

  Future<void> _loadFavoriteStatus({
    required RecipeEntity recipe,
    required int requestId,
  }) async {
    if (!_isCurrentRecipe(requestId, recipe)) {
      return;
    }

    final watchId = ++_favoriteWatchId;

    final revision = ++_favoritesRevision;

    bool isCurrentWatch() {
      return _isCurrentRecipe(
        requestId,
        recipe,
      ) &&
          watchId == _favoriteWatchId;
    }

    void markUnknown(
        NutriAiFailure failure,
        ) {
      if (!isCurrentWatch()) {
        return;
      }

      if (_handleSessionFailure(failure)) {
        return;
      }

      _favoritesRevision++;

      _favoriteCheckTimer?.cancel();
      _favoriteCheckTimer = null;

      final existingFailure =
          state.favoriteFailure;

      final preserveToggleFailure =
          existingFailure?.operation ==
              NutriAiOperation.toggleRecipeFavorite;

      emit(
        state.copyWith(
          isSaved: false,
          favoriteStatus:
          RecipeFavoriteCheckStatus.unknown,
          favoriteFailure: preserveToggleFailure
              ? existingFailure
              : failure,
        ),
      );
    }

    void handleError(Object error) {
      if (!isCurrentWatch()) {
        return;
      }

      final failure = _classifyFailure(
        error,
        NutriAiOperation.syncRecipeFavorite,
      );

      if (_handleSessionFailure(failure)) {
        return;
      }

      if (!_verifyMealSession(
        operation:
        NutriAiOperation.syncRecipeFavorite,
      )) {
        return;
      }

      markUnknown(failure);
    }

    _favoriteCheckTimer?.cancel();
    _favoriteCheckTimer = null;

    final existingFailure =
        state.favoriteFailure;

    emit(
      state.copyWith(
        isSaved: false,
        favoriteStatus:
        RecipeFavoriteCheckStatus.checking,
        clearFavoriteFailure:
        existingFailure?.operation ==
            NutriAiOperation.syncRecipeFavorite,
      ),
    );

    try {
      final previous = _favoritesSub;

      _favoritesSub = null;

      await _cancelSubscription(previous);

      if (!isCurrentWatch()) {
        return;
      }

      if (!_verifyMealSession(
        operation:
        NutriAiOperation.syncRecipeFavorite,
      )) {
        return;
      }

      // Avoid waiting indefinitely for favorite status.

      _favoriteCheckTimer = Timer(
        const Duration(seconds: 10),
            () {
          markUnknown(
            const NutriAiFailure(
              type: NutriAiFailureType.timeout,
              operation:
              NutriAiOperation.syncRecipeFavorite,
            ),
          );
        },
      );

      _favoritesSub =
          favoritesRepository.watchFavorites().listen(
                (items) {
              if (!isCurrentWatch()) {
                return;
              }

              if (!_verifyMealSession(
                operation:
                NutriAiOperation.syncRecipeFavorite,
              )) {
                return;
              }

              _favoritesRevision++;

              _favoriteCheckTimer?.cancel();
              _favoriteCheckTimer = null;

              final saved = items.any(
                    (item) =>
                item.id == recipe.id &&
                    item.type == FavoriteType.recipe,
              );

              emit(
                state.copyWith(
                  isSaved: saved,
                  favoriteStatus:
                  RecipeFavoriteCheckStatus.confirmed,
                  clearFavoriteFailure:
                  state.favoriteFailure?.operation ==
                      NutriAiOperation.syncRecipeFavorite,
                ),
              );
            },
            onError: (
                Object error,
                StackTrace stackTrace,
                ) {
              handleError(error);
            },
            onDone: () {
              markUnknown(
                const NutriAiFailure(
                  type: NutriAiFailureType.persistence,
                  operation:
                  NutriAiOperation.syncRecipeFavorite,
                ),
              );
            },
          );

      // Initial read fallback.
      //
      // A newer stream result always takes precedence.

      final saved =
      await favoritesRepository.isFavorite(
        id: recipe.id,
        type: FavoriteType.recipe,
      );

      if (!isCurrentWatch() ||
          revision != _favoritesRevision) {
        return;
      }

      if (!_verifyMealSession(
        operation:
        NutriAiOperation.syncRecipeFavorite,
      )) {
        return;
      }

      _favoriteCheckTimer?.cancel();
      _favoriteCheckTimer = null;

      emit(
        state.copyWith(
          isSaved: saved,
          favoriteStatus:
          RecipeFavoriteCheckStatus.confirmed,
          clearFavoriteFailure:
          state.favoriteFailure?.operation ==
              NutriAiOperation.syncRecipeFavorite,
        ),
      );
    } catch (error) {
      if (!isCurrentWatch()) {
        return;
      }

      final failure = _classifyFailure(
        error,
        NutriAiOperation.syncRecipeFavorite,
      );

      // Authentication failures must not be ignored
      // merely because a newer favorite event arrived.

      if (_handleSessionFailure(failure)) {
        return;
      }

      if (revision != _favoritesRevision) {
        return;
      }

      handleError(error);
    }
  }

  // ==========================================================
  // Save or remove a recipe favorite.
  // ==========================================================

  Future<bool> toggleSaveRecipe() async {
    if (!_canInteract ||
        !state.canToggleFavorite ||
        _isTogglingFavorite) {
      return state.isSaved;
    }

    final recipe = state.recipe;

    if (recipe == null ||
        recipe.id != _requestedRecipeId) {
      return false;
    }

    final requestId = _requestId;

    final revision = _favoritesRevision;

    final wasSaved = state.isSaved;

    bool persistenceAttempted = false;

    _isTogglingFavorite = true;

    emit(
      state.copyWith(
        isTogglingFavorite: true,
        clearError: true,
        clearFavoriteFailure: true,
      ),
    );

    try {
      if (!_verifyMealSession(
        operation:
        NutriAiOperation.toggleRecipeFavorite,
      )) {
        return false;
      }

      final favoriteItem = FavoriteItemEntity(
        id: recipe.id,
        type: FavoriteType.recipe,
        title: recipe.title,
        subtitle:
        '${recipe.calories} kcal · '
            '${recipe.proteinGrams}g protein',
        emoji: recipe.emoji,
        calories: recipe.calories,
        proteinGrams: recipe.proteinGrams,
        recipeSnapshot: recipe,
      );

      // Invalid snapshots must not be saved.

      if (!wasSaved &&
          !favoriteItem.hasRecipeSnapshot) {
        throw ArgumentError(
          'Invalid favorite recipe snapshot.',
        );
      }

      if (!_isCurrentRecipe(
        requestId,
        recipe,
      )) {
        return false;
      }

      persistenceAttempted = true;

      final isNowSaved =
      await toggleFavoriteUseCase(
        favoriteItem,
      );

      if (!_isCurrentRecipe(
        requestId,
        recipe,
      )) {
        return false;
      }

      if (!_verifyMealSession(
        operation:
        NutriAiOperation.toggleRecipeFavorite,
      )) {
        return false;
      }

      // Do not overwrite a newer reactive status.

      if (revision == _favoritesRevision) {
        emit(
          state.copyWith(
            isSaved: isNowSaved,
            favoriteStatus:
            RecipeFavoriteCheckStatus.confirmed,
            clearFavoriteFailure: true,
          ),
        );
      } else if (
      !state.hasConfirmedFavoriteStatus) {
        // A newer synchronization error occurred.
        // Reconcile rather than trusting stale status.

        await _loadFavoriteStatus(
          recipe: recipe,
          requestId: requestId,
        );
      }

      if (!_isCurrentRecipe(
        requestId,
        recipe,
      )) {
        return false;
      }

      return state.isConfirmedSaved;
    } catch (error) {
      if (!_isCurrentRecipe(
        requestId,
        recipe,
      )) {
        return false;
      }

      final failure = _classifyFailure(
        error,
        NutriAiOperation.toggleRecipeFavorite,
      );

      if (_handleSessionFailure(failure)) {
        return false;
      }

      if (!_verifyMealSession(
        operation:
        NutriAiOperation.toggleRecipeFavorite,
      )) {
        return false;
      }

      debugPrint(
        '[RecipeDetails] Favorite toggle failed: '
            '${failure.type.name}',
      );

      if (persistenceAttempted) {
        // Do not repeat a non-idempotent toggle while
        // its previous result remains uncertain.

        emit(
          state.copyWith(
            isSaved: false,
            favoriteStatus:
            RecipeFavoriteCheckStatus.unknown,
            favoriteFailure: failure,
          ),
        );

        await _loadFavoriteStatus(
          recipe: recipe,
          requestId: requestId,
        );

        if (!_isCurrentRecipe(
          requestId,
          recipe,
        )) {
          return false;
        }
      } else {
        emit(
          state.copyWith(
            favoriteFailure: failure,
          ),
        );
      }

      return state.isConfirmedSaved;
    } finally {
      if (_isCurrentRecipe(
        requestId,
        recipe,
      )) {
        _isTogglingFavorite = false;

        emit(
          state.copyWith(
            isTogglingFavorite: false,
          ),
        );
      }
    }
  }

  // ==========================================================
  // Public planned recipe status refresh.
  // ==========================================================

  Future<void> refreshPlannedRecipeStatus() async {
    if (!_canInteract ||
        state.isBusy ||
        !state.hasValidRecipe) {
      return;
    }

    await _watchPlannedRecipeStatus();
  }

  // ==========================================================
  // Reactive planned recipe synchronization.
  //
  // The private method may also be called while an
  // accepted add operation awaits confirmation.
  // ==========================================================

  Future<void> _watchPlannedRecipeStatus() async {
    final recipe = state.recipe;

    if (!_canInteract ||
        recipe == null ||
        state.isLoading ||
        !updateMealUseCase
            .supportsPlannedRecipeStatus) {
      return;
    }

    final requestId = _requestId;

    final watchId = ++_plannedRecipeWatchId;

    bool isCurrentWatch() {
      return _isCurrentRecipe(
        requestId,
        recipe,
      ) &&
          watchId == _plannedRecipeWatchId;
    }

    void markUnknown(
        NutriAiFailure failure,
        ) {
      if (!isCurrentWatch()) {
        return;
      }

      if (_handleSessionFailure(failure)) {
        return;
      }

      _plannedRecipeCheckTimer?.cancel();
      _plannedRecipeCheckTimer = null;

      final existingFailure =
          state.mealPlanFailure;

      final preserveAddFailure =
          existingFailure?.operation ==
              NutriAiOperation.addRecommendation;

      emit(
        state.copyWith(
          isAddedToMealPlan: false,
          plannedRecipeStatus:
          PlannedRecipeCheckStatus.unknown,
          mealPlanFailure: preserveAddFailure
              ? existingFailure
              : failure,
        ),
      );
    }

    void handleWatchError(Object error) {
      if (!isCurrentWatch()) {
        return;
      }

      final failure = _classifyFailure(
        error,
        NutriAiOperation.syncPlannedRecipes,
      );

      if (_handleSessionFailure(failure)) {
        return;
      }

      if (!_verifyMealSession(
        operation:
        NutriAiOperation.syncPlannedRecipes,
      )) {
        return;
      }

      markUnknown(failure);
    }

    _plannedRecipeCheckTimer?.cancel();
    _plannedRecipeCheckTimer = null;

    emit(
      state.copyWith(
        isAddedToMealPlan: false,
        plannedRecipeStatus:
        PlannedRecipeCheckStatus.checking,
        clearMealPlanFailure:
        state.mealPlanFailure?.operation ==
            NutriAiOperation.syncPlannedRecipes,
      ),
    );

    try {
      final previous = _plannedRecipeSub;

      _plannedRecipeSub = null;

      await _cancelSubscription(previous);

      if (!isCurrentWatch()) {
        return;
      }

      if (!_verifyMealSession(
        operation:
        NutriAiOperation.syncPlannedRecipes,
      )) {
        return;
      }

      _plannedRecipeCheckTimer = Timer(
        const Duration(seconds: 10),
            () {
          markUnknown(
            const NutriAiFailure(
              type: NutriAiFailureType.timeout,
              operation:
              NutriAiOperation.syncPlannedRecipes,
            ),
          );
        },
      );

      _plannedRecipeSub =
          updateMealUseCase
              .watchPlannedRecipeIds()
              .listen(
                (recipeIds) {
              if (!isCurrentWatch()) {
                return;
              }

              if (!_verifyMealSession(
                operation:
                NutriAiOperation.syncPlannedRecipes,
              )) {
                return;
              }

              _plannedRecipeCheckTimer?.cancel();
              _plannedRecipeCheckTimer = null;

              emit(
                state.copyWith(
                  isAddedToMealPlan:
                  recipeIds.contains(recipe.id),
                  plannedRecipeStatus:
                  PlannedRecipeCheckStatus.confirmed,
                  clearMealPlanFailure:
                  state.mealPlanFailure?.operation ==
                      NutriAiOperation.syncPlannedRecipes,
                ),
              );
            },
            onError: (
                Object error,
                StackTrace stackTrace,
                ) {
              handleWatchError(error);
            },
            onDone: () {
              markUnknown(
                const NutriAiFailure(
                  type: NutriAiFailureType.persistence,
                  operation:
                  NutriAiOperation.syncPlannedRecipes,
                ),
              );
            },
          );
    } catch (error) {
      handleWatchError(error);
    }
  }

  // ==========================================================
  // Add the exact accepted recipe to the meal plan.
  // ==========================================================

  Future<MealEntity?> addToMealPlan() async {
    if (!_canInteract ||
        !state.canAddToMealPlan) {
      return null;
    }

    final recipe = state.recipe;

    if (recipe == null ||
        recipe.id != _requestedRecipeId ||
        !_isValidRecipe(recipe, recipe.id)) {
      return null;
    }

    final requestId = _requestId;

    bool persistenceAttempted = false;

    emit(
      state.copyWith(
        isAddingToMealPlan: true,
        clearError: true,
        clearMealPlanFailure: true,
      ),
    );

    try {
      if (!_verifyMealSession(
        operation:
        NutriAiOperation.addRecommendation,
      )) {
        return null;
      }

      if (!_isCurrentRecipe(
        requestId,
        recipe,
      )) {
        return null;
      }

      // Mark the write before invoking persistence.

      persistenceAttempted = true;

      final meal =
      await updateMealUseCase.addRecipeToMealPlan(
        recipe,
      );

      if (!_isCurrentRecipe(
        requestId,
        recipe,
      )) {
        return null;
      }

      if (!_verifyMealSession(
        operation:
        NutriAiOperation.addRecommendation,
      )) {
        return null;
      }

      final supportsStatus =
          updateMealUseCase
              .supportsPlannedRecipeStatus;

      if (!supportsStatus) {
        // Compatibility with legacy repositories.

        emit(
          state.copyWith(
            isAddedToMealPlan: true,
            plannedRecipeStatus:
            PlannedRecipeCheckStatus.confirmed,
            clearMealPlanFailure: true,
          ),
        );
      } else if (
      !state.hasConfirmedMealPlanAddition) {
        // Do not enable another add operation
        // while awaiting storage confirmation.

        await _watchPlannedRecipeStatus();

        if (!_isCurrentRecipe(
          requestId,
          recipe,
        )) {
          return null;
        }
      }

      if (!_verifyMealSession(
        operation:
        NutriAiOperation.addRecommendation,
      )) {
        return null;
      }

      return meal;
    } catch (error) {
      if (!_isCurrentRecipe(
        requestId,
        recipe,
      )) {
        return null;
      }

      final failure = _classifyFailure(
        error,
        NutriAiOperation.addRecommendation,
      );

      if (_handleSessionFailure(failure)) {
        return null;
      }

      if (!_verifyMealSession(
        operation:
        NutriAiOperation.addRecommendation,
      )) {
        return null;
      }

      debugPrint(
        '[RecipeDetails] Add to plan failed: '
            '${failure.type.name}',
      );

      if (persistenceAttempted) {
        // A failed response does not prove the
        // server rejected the write.

        emit(
          state.copyWith(
            isAddedToMealPlan: false,
            plannedRecipeStatus:
            PlannedRecipeCheckStatus.unknown,
            mealPlanFailure: failure,
          ),
        );

        if (updateMealUseCase
            .supportsPlannedRecipeStatus) {
          await _watchPlannedRecipeStatus();
        }
      } else {
        emit(
          state.copyWith(
            mealPlanFailure: failure,
          ),
        );
      }

      return null;
    } finally {
      if (_isCurrentRecipe(
        requestId,
        recipe,
      )) {
        emit(
          state.copyWith(
            isAddingToMealPlan: false,
          ),
        );
      }
    }
  }

  // ==========================================================
  // Dispose subscriptions and invalidate pending requests.
  // ==========================================================

  @override
  Future<void> close() async {
    _isClosing = true;
    _sessionInvalidated = true;

    _requestId++;
    _favoritesRevision++;
    _favoriteWatchId++;
    _plannedRecipeWatchId++;

    _authSession = null;

    _requestedRecipeId = null;
    _initialRecipe = null;

    _mealSession = null;
    _hasCapturedMealSession = false;

    _isTogglingFavorite = false;

    _cancelTimers();

    final authSubscription =
        _authSessionSubscription;

    final favoritesSubscription =
        _favoritesSub;

    final plannedSubscription =
        _plannedRecipeSub;

    _authSessionSubscription = null;
    _favoritesSub = null;
    _plannedRecipeSub = null;

    try {
      await Future.wait<void>([
        _cancelSubscription(
          authSubscription,
        ),
        _cancelSubscription(
          favoritesSubscription,
        ),
        _cancelSubscription(
          plannedSubscription,
        ),
      ]);
    } finally {
      await super.close();
    }
  }
}
