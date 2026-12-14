import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';

import 'package:nutrivision/core/services/auth_session_service.dart';

import 'package:nutrivision/features/favorites/domain/entities/favorite_item_entity.dart';
import 'package:nutrivision/features/favorites/domain/repositories/favorites_repository.dart';
import 'package:nutrivision/features/favorites/domain/usecases/toggle_favorite_usecase.dart';

import 'package:nutrivision/features/food_analysis/domain/entities/food_item_entity.dart';
import 'package:nutrivision/features/food_analysis/domain/entities/serving_size_policy.dart';
import 'package:nutrivision/features/food_analysis/domain/usecases/get_food_details_usecase.dart';
import 'package:nutrivision/features/food_analysis/presentation/cubit/food_details_state.dart';

import 'package:nutrivision/features/meal_tracking/data/datasources/meal_mock_datasource.dart';
import 'package:nutrivision/features/meal_tracking/domain/entities/meal_entity.dart';
import 'package:nutrivision/features/meal_tracking/domain/repositories/meal_repository.dart';
import 'package:nutrivision/features/meal_tracking/domain/usecases/update_meal_usecase.dart';

// ============================================================
// Food details presentation controller.
// ============================================================

class FoodDetailsCubit extends Cubit<FoodDetailsState> {
  final GetFoodDetailsUseCase getFoodDetailsUseCase;

  final FavoritesRepository favoritesRepository;

  final ToggleFavoriteUseCase toggleFavoriteUseCase;

  final UpdateMealUseCase updateMealUseCase;

  final AuthSessionService? authSessionService;

  // ==========================================================
  // Authentication session.
  // ==========================================================

  AuthSessionSnapshot? _authSession;

  StreamSubscription<AuthSessionSnapshot>?
  _authSessionSubscription;

  bool _sessionInvalidated = false;

  bool _isClosing = false;

  // ==========================================================
  // Legacy meal session protection.
  // ==========================================================

  bool _hasCapturedMealSession = false;

  String? _mealSession;

  // ==========================================================
  // Favorite synchronization.
  // ==========================================================

  StreamSubscription<List<FavoriteItemEntity>>?
  _favoritesSub;

  Timer? _favoriteCheckTimer;

  int _favoritesRevision = 0;

  int _favoriteWatchId = 0;

  bool _isTogglingFavorite = false;

  bool _hasConfirmedFavoriteStatus = false;

  bool _isCheckingFavoriteStatus = false;

  // ==========================================================
  // Food request ownership.
  // ==========================================================

  int _requestId = 0;

  String? _requestedFoodId;

  // ==========================================================
  // Constructor.
  // ==========================================================

  FoodDetailsCubit({
    required this.getFoodDetailsUseCase,
    required this.favoritesRepository,
    required this.toggleFavoriteUseCase,
    required this.updateMealUseCase,
    this.authSessionService,
  }) : super(const FoodDetailsState()) {
    _initializeAuthSession();
  }

  // ==========================================================
  // Public operation status.
  // ==========================================================

  bool get isSessionInvalidated =>
      _sessionInvalidated;

  bool get isTogglingFavorite =>
      _isTogglingFavorite;

  bool get isCheckingFavoriteStatus =>
      !_sessionInvalidated &&
          _isCheckingFavoriteStatus;

  bool get hasConfirmedFavoriteStatus =>
      !_sessionInvalidated &&
          _hasConfirmedFavoriteStatus;

  bool get isFavoriteStatusUnknown =>
      !_sessionInvalidated &&
          state.food != null &&
          !_isCheckingFavoriteStatus &&
          !_hasConfirmedFavoriteStatus;

  bool get canToggleFavorite =>
      _isAvailable &&
          !_sessionInvalidated &&
          !state.isLoading &&
          !state.isAddingToMeal &&
          !_isTogglingFavorite &&
          !_isCheckingFavoriteStatus &&
          _hasConfirmedFavoriteStatus &&
          state.food != null;

  bool get canRefreshFavoriteStatus =>
      _isAvailable &&
          !_sessionInvalidated &&
          !state.isLoading &&
          !state.isAddingToMeal &&
          !_isTogglingFavorite &&
          isFavoriteStatusUnknown;

  // ==========================================================
  // Lifecycle availability.
  // ==========================================================

  bool get _isAvailable =>
      !isClosed && !_isClosing;

  bool get _canInteract =>
      _isAvailable &&
          !_sessionInvalidated &&
          _checkAuthSession();

  // ==========================================================
  // Initialize central authentication session tracking.
  //
  // A FoodDetailsCubit belongs to one original session.
  // It must never adopt a different account.
  // ==========================================================

  void _initializeAuthSession() {
    final service = authSessionService;

    // Preserve independently constructed Cubits
    // and existing legacy test constructors.

    if (service == null) {
      return;
    }

    try {
      _authSession = service.capture();

      _authSessionSubscription =
          service.changes.listen(
                (_) {
              _checkAuthSession();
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

      // Revalidate after attaching the listener.

      _checkAuthSession();
    } catch (_) {
      _invalidateSession();
    }
  }

  // ==========================================================
  // Validate the originally captured session.
  // ==========================================================

  bool _checkAuthSession() {
    if (!_isAvailable ||
        _sessionInvalidated) {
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
      // Authentication tracking failure must not
      // leave previous account information active.
    }

    _invalidateSession();

    return false;
  }

  // ==========================================================
  // Validate authentication before account mutations.
  //
  // Reading public food information and changing
  // account-owned data are different operations.
  // ==========================================================

  bool _ensureAuthenticatedMutation() {
    if (!_canInteract) {
      return false;
    }

    final service = authSessionService;

    if (service == null) {
      return true;
    }

    final session = _authSession;

    if (session == null ||
        !session.isAuthenticated) {
      emit(
        state.copyWith(
          errorMessage:
          'An authenticated session is required.',
        ),
      );

      return false;
    }

    return true;
  }

  // ==========================================================
  // Identify authentication failures.
  // ==========================================================

  bool _handleSessionFailure(
      Object error,
      ) {
    if (error is AuthSessionChangedException) {
      _invalidateSession();

      return true;
    }

    if (error is AuthSessionRequiredException) {
      final session = _authSession;

      if (authSessionService != null &&
          session != null &&
          session.isAuthenticated) {
        _invalidateSession();

        return true;
      }

      if (_canInteract) {
        emit(
          state.copyWith(
            errorMessage:
            'An authenticated session is required.',
          ),
        );
      }

      return true;
    }

    return false;
  }

  // ==========================================================
  // Subscription and timer management.
  // ==========================================================

  Future<void> _cancelSubscription(
      StreamSubscription<dynamic>? subscription,
      ) async {
    try {
      await subscription?.cancel();
    } catch (_) {
      // Cancellation failures must never reactivate
      // an invalidated request or subscription.
    }
  }

  void _cancelFavoriteTimer() {
    _favoriteCheckTimer?.cancel();

    _favoriteCheckTimer = null;
  }

  // ==========================================================
  // Permanently invalidate the current session.
  //
  // Replace the entire state to clear loaded food,
  // serving information and account-owned status.
  // ==========================================================

  void _invalidateSession() {
    if (!_isAvailable ||
        _sessionInvalidated) {
      return;
    }

    _sessionInvalidated = true;

    _requestId++;

    _favoritesRevision++;

    _favoriteWatchId++;

    _authSession = null;

    _requestedFoodId = null;

    _mealSession = null;

    _hasCapturedMealSession = false;

    _isTogglingFavorite = false;

    _hasConfirmedFavoriteStatus = false;

    _isCheckingFavoriteStatus = false;

    _cancelFavoriteTimer();

    final favoritesSubscription =
        _favoritesSub;

    final authSubscription =
        _authSessionSubscription;

    _favoritesSub = null;

    _authSessionSubscription = null;

    emit(
      const FoodDetailsState().copyWith(
        isLoading: false,

        isAddingToMeal: false,

        isFavorite: false,

        errorMessage:
        'Authentication session changed.',
      ),
    );

    unawaited(
      _cancelSubscription(
        favoritesSubscription,
      ),
    );

    unawaited(
      _cancelSubscription(
        authSubscription,
      ),
    );
  }

  // ==========================================================
  // Legacy meal session guard.
  // ==========================================================

  MealSessionGuard? get _mealSessionGuard {
    final repository =
        updateMealUseCase.repository;

    return repository is MealSessionGuard
        ? repository as MealSessionGuard
        : null;
  }

  bool _captureMealSession() {
    if (!_canInteract) {
      return false;
    }

    if (_hasCapturedMealSession) {
      return _verifyMealSession();
    }

    try {
      final guard = _mealSessionGuard;

      final session =
      guard?.captureSession();

      guard?.ensureSession(session);

      _mealSession = session;

      _hasCapturedMealSession = true;

      return true;
    } catch (error) {
      if (_handleSessionFailure(error)) {
        return false;
      }

      _invalidateSession();

      return false;
    }
  }

  bool _verifyMealSession() {
    if (!_canInteract) {
      return false;
    }

    if (!_hasCapturedMealSession) {
      _invalidateSession();

      return false;
    }

    try {
      _mealSessionGuard?.ensureSession(
        _mealSession,
      );

      return true;
    } catch (error) {
      if (_handleSessionFailure(error)) {
        return false;
      }

      _invalidateSession();

      return false;
    }
  }

  // ==========================================================
  // Request ownership protection.
  // ==========================================================

  bool _isCurrentRequest(
      int requestId,
      ) {
    return _canInteract &&
        requestId == _requestId;
  }

  bool _isCurrentFood(
      int requestId,
      FoodItemEntity food,
      ) {
    return _isCurrentRequest(requestId) &&
        _requestedFoodId == food.id &&
        identical(state.food, food);
  }

  // ==========================================================
  // Validate food identities.
  // ==========================================================

  static bool _isValidFoodId(
      String foodId,
      ) {
    return foodId.trim().isNotEmpty &&
        foodId == foodId.trim();
  }

  static bool _isValidFood(
      FoodItemEntity food,
      String expectedId,
      ) {
    return _isValidFoodId(expectedId) &&
        food.id == expectedId &&
        food.name.trim().isNotEmpty &&
        food.detailServingGrams.isFinite &&
        food.detailServingGrams > 0 &&
        food.defaultCalories.isFinite &&
        food.defaultCalories >= 0 &&
        food.defaultProtein.isFinite &&
        food.defaultProtein >= 0;
  }

  // ==========================================================
  // Load food details.
  //
  // Preserve the current public-food loading behavior,
  // while rejecting mismatched initial food identities.
  // ==========================================================

  Future<void> loadFood({
    required String foodId,
    FoodItemEntity? initialFood,
  }) async {
    if (!_canInteract ||
        state.isAddingToMeal ||
        _isTogglingFavorite) {
      return;
    }

    final requestId = ++_requestId;

    _favoritesRevision++;

    _favoriteWatchId++;

    _requestedFoodId = foodId;

    _hasConfirmedFavoriteStatus = false;

    _isCheckingFavoriteStatus = false;

    _cancelFavoriteTimer();

    final previousSubscription =
        _favoritesSub;

    _favoritesSub = null;

    emit(
      const FoodDetailsState().copyWith(
        isLoading: true,

        clearError: true,
      ),
    );

    try {
      await _cancelSubscription(
        previousSubscription,
      );

      if (!_isCurrentRequest(requestId)) {
        return;
      }

      // Reject invalid explicit food IDs.

      if (!_isValidFoodId(foodId)) {
        emit(
          state.copyWith(
            isLoading: false,

            errorMessage:
            'Food item could not be found.',
          ),
        );

        return;
      }

      // ======================================================
      // A supplied initialFood must match the exact request.
      //
      // Never display a different food as a fallback.
      // ======================================================

      final validInitialFood =
      initialFood != null &&
          _isValidFood(
            initialFood,
            foodId,
          )
          ? initialFood
          : null;

      final food =
          validInitialFood ??
              await getFoodDetailsUseCase(foodId);

      if (!_isCurrentRequest(requestId)) {
        return;
      }

      if (food == null) {
        emit(
          state.copyWith(
            isLoading: false,

            errorMessage:
            'Food item could not be found.',
          ),
        );

        return;
      }

      if (!_isValidFood(food, foodId)) {
        throw const FormatException(
          'Invalid food details.',
        );
      }

      // ======================================================
      // Preserve the serving-size policy.
      // ======================================================

      final servingGrams =
      ServingSizePolicy.clamp(
        food.detailServingGrams,
      );

      // ======================================================
      // Public food information may remain available
      // independently of favorite synchronization.
      // ======================================================

      emit(
        state.copyWith(
          isLoading: false,

          food: food,

          servingGrams: servingGrams,

          isFavorite: false,

          clearError: true,
        ),
      );

      // Guest users may presentation food information, but
      // must not receive authenticated favorite status.

      final session = _authSession;

      if (authSessionService != null &&
          session != null &&
          !session.isAuthenticated) {
        return;
      }

      await _loadFavoriteStatus(
        food: food,

        requestId: requestId,
      );
    } catch (error) {
      if (!_isCurrentRequest(requestId)) {
        return;
      }

      if (_handleSessionFailure(error)) {
        return;
      }

      emit(
        state.copyWith(
          isLoading: false,

          errorMessage:
          'Failed to load food details.',
        ),
      );
    }
  }

  // ==========================================================
  // Public favorite status refresh.
  //
  // Refreshing status is a read operation.
  // It must never repeat an uncertain toggle.
  // ==========================================================

  Future<void> refreshFavoriteStatus() async {
    if (!_canInteract ||
        !canRefreshFavoriteStatus) {
      return;
    }

    if (!_ensureAuthenticatedMutation()) {
      return;
    }

    final food = state.food;

    if (food == null) {
      return;
    }

    await _loadFavoriteStatus(
      food: food,

      requestId: _requestId,
    );
  }

  // ==========================================================
  // Synchronize the loaded food's favorite status.
  // ==========================================================

  Future<void> _loadFavoriteStatus({
    required FoodItemEntity food,
    required int requestId,
  }) async {
    if (!_isCurrentFood(
      requestId,
      food,
    )) {
      return;
    }

    final watchId =
    ++_favoriteWatchId;

    final revision =
    ++_favoritesRevision;

    bool isCurrentWatch() {
      return _isCurrentFood(
        requestId,
        food,
      ) &&
          watchId == _favoriteWatchId;
    }

    void acceptStatus(bool isFavorite) {
      if (!isCurrentWatch()) {
        return;
      }

      _cancelFavoriteTimer();

      _isCheckingFavoriteStatus = false;

      _hasConfirmedFavoriteStatus = true;

      emit(
        state.copyWith(
          isFavorite: isFavorite,

          clearError: true,
        ),
      );
    }

    void markUnknown() {
      if (!isCurrentWatch()) {
        return;
      }

      _favoritesRevision++;

      _cancelFavoriteTimer();

      _isCheckingFavoriteStatus = false;

      _hasConfirmedFavoriteStatus = false;

      emit(
        state.copyWith(
          isFavorite: false,

          errorMessage:
          'Failed to load favorite status.',
        ),
      );
    }

    void handleError(Object error) {
      if (!isCurrentWatch()) {
        return;
      }

      if (_handleSessionFailure(error)) {
        _cancelFavoriteTimer();

        _isCheckingFavoriteStatus = false;

        _hasConfirmedFavoriteStatus = false;

        return;
      }

      markUnknown();
    }

    _cancelFavoriteTimer();

    _isCheckingFavoriteStatus = true;

    _hasConfirmedFavoriteStatus = false;

    emit(
      state.copyWith(
        isFavorite: false,

        clearError: true,
      ),
    );

    try {
      final previousSubscription =
          _favoritesSub;

      _favoritesSub = null;

      await _cancelSubscription(
        previousSubscription,
      );

      if (!isCurrentWatch()) {
        return;
      }

      // Prevent indefinite synchronization.

      _favoriteCheckTimer = Timer(
        const Duration(seconds: 10),

        markUnknown,
      );

      // ======================================================
      // Observe current-session favorite status.
      // ======================================================

      _favoritesSub =
          favoritesRepository
              .watchFavorites()
              .listen(
                (items) {
              if (!isCurrentWatch()) {
                return;
              }

              _favoritesRevision++;

              final isFavorite = items.any(
                    (item) =>
                item.id == food.id &&
                    item.type == FavoriteType.food,
              );

              acceptStatus(isFavorite);
            },

            onError: (
                Object error,
                StackTrace stackTrace,
                ) {
              handleError(error);
            },

            onDone: () {
              markUnknown();
            },
          );

      // ======================================================
      // Initial read fallback.
      //
      // Required for local streams that do not replay
      // their initial collection.
      // ======================================================

      final isFavorite =
      await favoritesRepository.isFavorite(
        id: food.id,

        type: FavoriteType.food,
      );

      if (!isCurrentWatch()) {
        return;
      }

      // A newer reactive event takes precedence.

      if (revision != _favoritesRevision) {
        return;
      }

      acceptStatus(isFavorite);
    } catch (error) {
      if (!isCurrentWatch()) {
        return;
      }

      // Authentication failures take precedence
      // even when a newer favorite event exists.

      if (error is AuthSessionChangedException ||
          error is AuthSessionRequiredException) {
        handleError(error);

        return;
      }

      if (revision != _favoritesRevision) {
        return;
      }

      handleError(error);
    }
  }

  // ==========================================================
  // Update food serving size.
  // ==========================================================

  void updateServingGrams(
      double grams,
      ) {
    if (!_canInteract ||
        state.food == null ||
        state.isLoading ||
        state.isAddingToMeal ||
        !grams.isFinite) {
      return;
    }

    final clamped =
    ServingSizePolicy.clamp(
      grams,
    );

    if (clamped == state.servingGrams) {
      return;
    }

    emit(
      state.copyWith(
        servingGrams: clamped,
      ),
    );
  }

  // ==========================================================
  // Toggle the exact loaded food's favorite status.
  //
  // Do not execute a toggle while the current
  // favorite status remains uncertain.
  // ==========================================================

  Future<bool> toggleFavorite() async {
    if (!_canInteract ||
        !_ensureAuthenticatedMutation() ||
        !canToggleFavorite) {
      return state.isFavorite;
    }

    final food = state.food;

    if (food == null ||
        food.id != _requestedFoodId) {
      return false;
    }

    final requestId = _requestId;

    final revision = _favoritesRevision;

    bool persistenceAttempted = false;

    _isTogglingFavorite = true;

    emit(
      state.copyWith(
        clearError: true,
      ),
    );

    try {
      // Preserve the complete food snapshot.

      final favoriteItem =
      FavoriteItemEntity(
        id: food.id,

        type: FavoriteType.food,

        title: food.name,

        subtitle:
        '${food.defaultCalories} kcal · '
            '${food.defaultProtein}g protein',

        emoji: food.emoji,

        calories: food.defaultCalories,

        proteinGrams: food.defaultProtein,

        imageUrl: food.imageUrl,

        foodSnapshot: food,
      );

      if (!_isCurrentFood(
        requestId,
        food,
      )) {
        return false;
      }

      // Mark persistence before calling the use case.

      persistenceAttempted = true;

      final isNowFavorite =
      await toggleFavoriteUseCase(
        favoriteItem,
      );

      if (!_isCurrentFood(
        requestId,
        food,
      )) {
        return false;
      }

      // ======================================================
      // Preserve newer confirmed reactive status.
      // ======================================================

      if (revision == _favoritesRevision) {
        _cancelFavoriteTimer();

        _hasConfirmedFavoriteStatus = true;

        _isCheckingFavoriteStatus = false;

        emit(
          state.copyWith(
            isFavorite: isNowFavorite,

            clearError: true,
          ),
        );
      } else if (
      !_hasConfirmedFavoriteStatus) {
        // A newer event indicated uncertainty.
        //
        // Reconcile instead of overwriting it with
        // a potentially outdated operation result.

        await _loadFavoriteStatus(
          food: food,

          requestId: requestId,
        );
      }

      if (!_isCurrentFood(
        requestId,
        food,
      )) {
        return false;
      }

      return _hasConfirmedFavoriteStatus &&
          state.isFavorite;
    } catch (error) {
      if (!_isCurrentFood(
        requestId,
        food,
      )) {
        return false;
      }

      if (_handleSessionFailure(error)) {
        return false;
      }

      if (persistenceAttempted) {
        // ====================================================
        // The previous toggle may already have committed.
        //
        // Never repeat it automatically.
        // ====================================================

        _hasConfirmedFavoriteStatus = false;

        _isCheckingFavoriteStatus = false;

        emit(
          state.copyWith(
            isFavorite: false,

            errorMessage:
            'Failed to update favorite.',
          ),
        );

        // Re-read favorite status before enabling
        // another toggle operation.

        await _loadFavoriteStatus(
          food: food,

          requestId: requestId,
        );

        if (!_isCurrentFood(
          requestId,
          food,
        )) {
          return false;
        }
      }

      // Preserve the original operation failure
      // for existing UI feedback compatibility.

      emit(
        state.copyWith(
          errorMessage:
          'Failed to update favorite.',
        ),
      );

      return _hasConfirmedFavoriteStatus &&
          state.isFavorite;
    } finally {
      if (_isCurrentFood(
        requestId,
        food,
      )) {
        _isTogglingFavorite = false;

        emit(
          state.copyWith(),
        );
      }
    }
  }

  // ==========================================================
  // Add the exact loaded food to a meal.
  //
  // Preserve the selected serving size and meal identity.
  // ==========================================================

  Future<MealEntity?> addToMeal({
    String? mealId,
  }) async {
    if (!_canInteract ||
        !_ensureAuthenticatedMutation() ||
        state.isLoading ||
        state.isAddingToMeal ||
        _isTogglingFavorite) {
      return null;
    }

    final food = state.food;

    if (food == null ||
        food.id != _requestedFoodId ||
        !_isValidFood(
          food,
          food.id,
        )) {
      return null;
    }

    final targetMealId =
        mealId ??
            MealMockDataSource.defaultMealId;

    if (targetMealId.trim().isEmpty ||
        targetMealId != targetMealId.trim()) {
      emit(
        state.copyWith(
          errorMessage:
          'Failed to add food to meal.',
        ),
      );

      return null;
    }

    final requestId = _requestId;

    final servingGrams = state.servingGrams;

    if (!servingGrams.isFinite ||
        servingGrams <= 0 ||
        ServingSizePolicy.clamp(
          servingGrams,
        ) !=
            servingGrams) {
      emit(
        state.copyWith(
          errorMessage:
          'Failed to add food to meal.',
        ),
      );

      return null;
    }

    // Capture the original meal session only
    // before the first authenticated meal operation.

    if (!_captureMealSession()) {
      return null;
    }

    emit(
      state.copyWith(
        isAddingToMeal: true,

        clearError: true,
      ),
    );

    try {
      if (!_isCurrentFood(
        requestId,
        food,
      ) ||
          !_verifyMealSession()) {
        return null;
      }

      final updatedMeal =
      await updateMealUseCase.addFood(
        mealId: targetMealId,

        food: food,

        servingGrams: servingGrams,
      );

      if (!_isCurrentFood(
        requestId,
        food,
      )) {
        return null;
      }

      if (!_verifyMealSession()) {
        return null;
      }

      // Automatic meal selection may resolve the placeholder ID to an
      // existing daily meal or to a newly generated Firestore document ID.
      // An explicitly selected meal must still match its requested ID.
      final updatedMealId = updatedMeal.id;
      if (updatedMealId.trim().isEmpty ||
          updatedMealId != updatedMealId.trim() ||
          (mealId != null && updatedMealId != targetMealId)) {
        throw const FormatException(
          'Unexpected updated meal identity.',
        );
      }

      return updatedMeal;
    } catch (error) {
      if (!_isCurrentFood(
        requestId,
        food,
      )) {
        return null;
      }

      if (_handleSessionFailure(error)) {
        return null;
      }

      if (!_verifyMealSession()) {
        return null;
      }

      emit(
        state.copyWith(
          errorMessage:
          'Failed to add food to meal.',
        ),
      );

      return null;
    } finally {
      if (_isCurrentFood(
        requestId,
        food,
      )) {
        emit(
          state.copyWith(
            isAddingToMeal: false,
          ),
        );
      }
    }
  }

  // ==========================================================
  // Dispose.
  //
  // Reject all pending callbacks before cancelling
  // subscriptions and timers.
  // ==========================================================

  @override
  Future<void> close() async {
    _isClosing = true;

    _sessionInvalidated = true;

    _requestId++;

    _favoritesRevision++;

    _favoriteWatchId++;

    _authSession = null;

    _requestedFoodId = null;

    _mealSession = null;

    _hasCapturedMealSession = false;

    _isTogglingFavorite = false;

    _hasConfirmedFavoriteStatus = false;

    _isCheckingFavoriteStatus = false;

    _cancelFavoriteTimer();

    final favoritesSubscription =
        _favoritesSub;

    final authSubscription =
        _authSessionSubscription;

    _favoritesSub = null;

    _authSessionSubscription = null;

    try {
      await Future.wait<void>([
        _cancelSubscription(
          favoritesSubscription,
        ),

        _cancelSubscription(
          authSubscription,
        ),
      ]);
    } finally {
      await super.close();
    }
  }
}
