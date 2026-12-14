
import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';

import 'package:nutrivision/core/services/auth_session_service.dart';

import 'package:nutrivision/features/favorites/domain/entities/favorite_item_entity.dart';
import 'package:nutrivision/features/favorites/domain/repositories/favorites_repository.dart';
import 'package:nutrivision/features/favorites/domain/usecases/toggle_favorite_usecase.dart';

import 'package:nutrivision/features/meal_tracking/domain/entities/meal_entity.dart';
import 'package:nutrivision/features/meal_tracking/domain/mappers/meal_favorite_mapper.dart';
import 'package:nutrivision/features/meal_tracking/domain/repositories/meal_repository.dart';
import 'package:nutrivision/features/meal_tracking/domain/usecases/get_meal_details_usecase.dart';
import 'package:nutrivision/features/meal_tracking/domain/usecases/update_meal_usecase.dart';
import 'package:nutrivision/features/meal_tracking/presentation/cubit/meal_details_state.dart';

class MealDetailsCubit extends Cubit<MealDetailsState> {
  final GetMealDetailsUseCase getMealDetailsUseCase;

  final UpdateMealUseCase updateMealUseCase;

  final FavoritesRepository? favoritesRepository;

  final ToggleFavoriteUseCase? toggleFavoriteUseCase;

  final AuthSessionService? authSessionService;

  // ==========================================================
  // Central authentication session.
  // ==========================================================

  AuthSessionSnapshot? _authSession;

  StreamSubscription<AuthSessionSnapshot>?
  _authSessionSubscription;

  bool _sessionInvalidated = false;

  bool _isClosing = false;

  // ==========================================================
  // Legacy meal session protection.
  // ==========================================================

  String? _loadedMealSession;

  bool _hasCapturedMealSession = false;

  // ==========================================================
  // Meal synchronization.
  // ==========================================================

  StreamSubscription<MealEntity>? _mealSub;

  int _mealRevision = 0;

  bool _isUpdating = false;

  String? _requestedMealId;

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

  // ==========================================================
  // Request ownership.
  // ==========================================================

  int _requestId = 0;

  MealDetailsCubit({
    required this.getMealDetailsUseCase,
    required this.updateMealUseCase,
    this.favoritesRepository,
    this.toggleFavoriteUseCase,
    this.authSessionService,
  }) : super(const MealDetailsState()) {
    _initializeAuthSession();
  }

  // ==========================================================
  // Public operation status.
  // ==========================================================

  bool get isUpdating => _isUpdating;

  bool get isSessionInvalidated =>
      _sessionInvalidated;

  bool get hasConfirmedFavoriteStatus =>
      !_sessionInvalidated &&
          _hasConfirmedFavoriteStatus;

  bool get isFavoriteStatusUnknown =>
      !_sessionInvalidated &&
          favoritesRepository != null &&
          state.meal != null &&
          !state.isFavoriteLoading &&
          !_hasConfirmedFavoriteStatus;

  bool get canToggleFavorite =>
      _isAvailable &&
          !_sessionInvalidated &&
          !_isUpdating &&
          !_isTogglingFavorite &&
          !state.isLoading &&
          !state.isFavoriteLoading &&
          !state.isDeleting &&
          !state.isDeleted &&
          _hasConfirmedFavoriteStatus &&
          toggleFavoriteUseCase != null &&
          state.meal != null;

  bool get canRefreshFavoriteStatus =>
      _isAvailable &&
          !_sessionInvalidated &&
          !_isUpdating &&
          !_isTogglingFavorite &&
          !state.isLoading &&
          !state.isDeleting &&
          !state.isDeleted &&
          isFavoriteStatusUnknown;

  bool get _isAvailable =>
      !isClosed && !_isClosing;

  bool get _canInteract =>
      _isAvailable &&
          !_sessionInvalidated &&
          _checkAuthSession();

  // ==========================================================
  // Initialize central authentication tracking.
  //
  // Every MealDetailsCubit belongs to its original session.
  // Never allow an existing Cubit to adopt another account.
  // ==========================================================

  void _initializeAuthSession() {
    final service = authSessionService;

    // Preserve compatibility with existing tests and
    // independently constructed Cubits.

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
              _invalidateLoadedMeal();
            },
            onDone: () {
              _invalidateLoadedMeal();
            },
          );

      // Revalidate after attaching the listener.

      _checkAuthSession();
    } catch (_) {
      _invalidateLoadedMeal();
    }
  }

  // ==========================================================
  // Verify the originally captured authentication session.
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
      // Authentication tracking failure must not leave
      // previous account information available.
    }

    _invalidateLoadedMeal();

    return false;
  }

  // ==========================================================
  // Require authentication for account-owned meal data.
  // ==========================================================

  bool _ensureAuthenticatedSession() {
    if (!_canInteract) {
      return false;
    }

    if (authSessionService == null) {
      return true;
    }

    final session = _authSession;

    if (session == null ||
        !session.isAuthenticated) {
      _invalidateLoadedMeal(
        errorMessage:
        'An authenticated session is required.',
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
      _invalidateLoadedMeal();

      return true;
    }

    if (error is AuthSessionRequiredException) {
      _invalidateLoadedMeal(
        errorMessage:
        'An authenticated session is required.',
      );

      return true;
    }

    return false;
  }

  // ==========================================================
  // Legacy meal repository session guard.
  // ==========================================================

  MealSessionGuard? get _sessionGuard {
    final repository =
        updateMealUseCase.repository;

    return repository is MealSessionGuard
        ? repository as MealSessionGuard
        : null;
  }

  bool _captureLoadedSession() {
    if (!_ensureAuthenticatedSession()) {
      return false;
    }

    // Capture only once. Reloading the screen must not
    // adopt a different authentication session.

    if (_hasCapturedMealSession) {
      return _hasValidSession();
    }

    try {
      final guard = _sessionGuard;

      final session =
      guard?.captureSession();

      guard?.ensureSession(session);

      _loadedMealSession = session;

      _hasCapturedMealSession = true;

      return true;
    } catch (error) {
      if (!_handleSessionFailure(error)) {
        _invalidateLoadedMeal();
      }

      return false;
    }
  }

  bool _hasValidSession() {
    if (!_ensureAuthenticatedSession()) {
      return false;
    }

    if (!_hasCapturedMealSession) {
      _invalidateLoadedMeal();

      return false;
    }

    try {
      _sessionGuard?.ensureSession(
        _loadedMealSession,
      );

      return true;
    } catch (error) {
      if (!_handleSessionFailure(error)) {
        _invalidateLoadedMeal();
      }

      return false;
    }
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
      // Cancellation failures must never restore
      // invalidated requests or subscriptions.
    }
  }

  Future<void> _cancelDataSubscriptions() async {
    final mealSubscription =
        _mealSub;

    final favoritesSubscription =
        _favoritesSub;

    _mealSub = null;

    _favoritesSub = null;

    await Future.wait<void>([
      _cancelSubscription(
        mealSubscription,
      ),

      _cancelSubscription(
        favoritesSubscription,
      ),
    ]);
  }

  void _cancelFavoriteTimer() {
    _favoriteCheckTimer?.cancel();

    _favoriteCheckTimer = null;
  }

  // ==========================================================
  // Permanently invalidate the loaded meal session.
  //
  // Clear all account-owned data and invalidate every
  // outstanding asynchronous request.
  // ==========================================================

  void _invalidateLoadedMeal({
    String errorMessage =
    'Authentication session changed.',
  }) {
    if (!_isAvailable ||
        _sessionInvalidated) {
      return;
    }

    _sessionInvalidated = true;

    _requestId++;

    _mealRevision++;

    _favoritesRevision++;

    _favoriteWatchId++;

    _authSession = null;

    _loadedMealSession = null;

    _hasCapturedMealSession = false;

    _requestedMealId = null;

    _isUpdating = false;

    _isTogglingFavorite = false;

    _hasConfirmedFavoriteStatus = false;

    _cancelFavoriteTimer();

    final mealSubscription =
        _mealSub;

    final favoritesSubscription =
        _favoritesSub;

    final authSubscription =
        _authSessionSubscription;

    _mealSub = null;

    _favoritesSub = null;

    _authSessionSubscription = null;

    // Replace the entire state instead of retaining
    // information from the previous account.

    emit(
      MealDetailsState(
        errorMessage: errorMessage,
      ),
    );

    unawaited(
      _cancelSubscription(
        mealSubscription,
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
  // Request ownership.
  // ==========================================================

  bool _isCurrentRequest(
      int requestId,
      ) {
    return _canInteract &&
        requestId == _requestId;
  }

  bool _isCurrentMeal(
      int requestId,
      String expectedMealId,
      ) {
    return _isCurrentRequest(requestId) &&
        !state.isDeleted &&
        _requestedMealId == expectedMealId &&
        state.meal?.id == expectedMealId;
  }

  // ==========================================================
  // Meal identity validation.
  // ==========================================================

  static bool _isValidMealId(
      String mealId,
      ) {
    return mealId.trim().isNotEmpty &&
        mealId == mealId.trim();
  }

  static bool _matchesMealIdentity(
      MealEntity meal,
      String expectedMealId,
      ) {
    return _isValidMealId(expectedMealId) &&
        meal.id == expectedMealId;
  }

  // ==========================================================
  // Load meal details.
  // ==========================================================

  Future<void> loadMeal(
      String mealId,
      ) async {
    if (!_canInteract ||
        _isUpdating ||
        _isTogglingFavorite ||
        state.isDeleting ||
        state.isDeleted) {
      return;
    }

    if (!_ensureAuthenticatedSession()) {
      return;
    }

    final requestId = ++_requestId;

    _mealRevision++;

    _favoritesRevision++;

    _favoriteWatchId++;

    _requestedMealId = mealId;

    _hasConfirmedFavoriteStatus = false;

    _cancelFavoriteTimer();

    emit(
      const MealDetailsState().copyWith(
        isLoading: true,

        clearError: true,

        clearFavoriteError: true,
      ),
    );

    try {
      await _cancelDataSubscriptions();

      if (!_isCurrentRequest(requestId)) {
        return;
      }

      if (!_isValidMealId(mealId)) {
        emit(
          state.copyWith(
            isLoading: false,

            clearMeal: true,

            errorMessage:
            'Meal could not be found.',
          ),
        );

        return;
      }

      // Capture the original legacy meal session.

      if (!_captureLoadedSession()) {
        return;
      }

      final meal =
      await getMealDetailsUseCase(
        mealId,
      );

      if (!_isCurrentRequest(requestId)) {
        return;
      }

      if (!_hasValidSession()) {
        return;
      }

      if (meal == null) {
        emit(
          state.copyWith(
            isLoading: false,

            clearMeal: true,

            errorMessage:
            'Meal could not be found.',
          ),
        );

        return;
      }

      // Never display an unexpected meal as a fallback.

      if (!_matchesMealIdentity(
        meal,
        mealId,
      )) {
        throw const FormatException(
          'Unexpected meal identity.',
        );
      }

      // Display meal data independently of favorite status.

      emit(
        state.copyWith(
          isLoading: false,

          meal: meal,

          isFavorite: false,

          isFavoriteLoading:
          favoritesRepository != null,

          clearError: true,

          clearFavoriteError: true,
        ),
      );

      // ======================================================
      // Watch reactive meal updates.
      // ======================================================

      _mealSub =
          getMealDetailsUseCase
              .watch(mealId)
              .listen(
                (updatedMeal) {
              if (!_isCurrentMeal(
                requestId,
                mealId,
              )) {
                return;
              }

              if (!_hasValidSession()) {
                return;
              }

              if (!_matchesMealIdentity(
                updatedMeal,
                mealId,
              )) {
                emit(
                  state.copyWith(
                    errorMessage:
                    'Failed to load meal details.',
                  ),
                );

                return;
              }

              // Reject an older mutation result when
              // a newer stream event has already arrived.

              _mealRevision++;

              emit(
                state.copyWith(
                  meal: updatedMeal,

                  clearError: true,
                ),
              );
            },

            onError: (
                Object error,
                StackTrace stackTrace,
                ) {
              if (!_isCurrentMeal(
                requestId,
                mealId,
              )) {
                return;
              }

              if (_handleSessionFailure(error)) {
                return;
              }

              if (!_hasValidSession()) {
                return;
              }

              if (state.isDeleting) {
                return;
              }

              emit(
                state.copyWith(
                  errorMessage:
                  'Failed to load meal details.',
                ),
              );
            },

            onDone: () {
              if (!_isCurrentMeal(
                requestId,
                mealId,
              )) {
                return;
              }

              if (!_hasValidSession()) {
                return;
              }

              if (state.isDeleting) {
                return;
              }

              emit(
                state.copyWith(
                  errorMessage:
                  'Failed to load meal details.',
                ),
              );
            },
          );

      // ======================================================
      // Synchronize favorite status independently.
      // ======================================================

      await _loadFavoriteStatus(
        mealId: meal.id,

        requestId: requestId,
      );
    } catch (error) {
      if (!_isCurrentRequest(requestId)) {
        return;
      }

      if (_handleSessionFailure(error)) {
        return;
      }

      if (_hasCapturedMealSession &&
          !_hasValidSession()) {
        return;
      }

      _hasConfirmedFavoriteStatus = false;

      emit(
        state.copyWith(
          isLoading: false,

          clearMeal: true,

          isFavorite: false,

          isFavoriteLoading: false,

          errorMessage:
          'Failed to load meal details.',
        ),
      );
    }
  }

  // ==========================================================
  // Refresh favorite status.
  //
  // Refreshing is a read operation. Never repeat an
  // uncertain toggle to discover whether it succeeded.
  // ==========================================================

  Future<void> refreshFavoriteStatus() async {
    if (!_canInteract ||
        !canRefreshFavoriteStatus) {
      return;
    }

    final meal = state.meal;

    if (meal == null ||
        !_hasValidSession()) {
      return;
    }

    await _loadFavoriteStatus(
      mealId: meal.id,

      requestId: _requestId,
    );
  }

  // ==========================================================
  // Reactive favorite synchronization.
  // ==========================================================

  Future<void> _loadFavoriteStatus({
    required String mealId,
    required int requestId,
  }) async {
    final repository =
        favoritesRepository;

    if (repository == null ||
        !_isCurrentMeal(
          requestId,
          mealId,
        )) {
      return;
    }

    if (!_hasValidSession()) {
      return;
    }

    final watchId =
    ++_favoriteWatchId;

    final revision =
    ++_favoritesRevision;

    bool isCurrentWatch() {
      return _isCurrentMeal(
        requestId,
        mealId,
      ) &&
          watchId == _favoriteWatchId &&
          _hasValidSession();
    }

    // ========================================================
    // Accept only a current, confirmed favorite status.
    // ========================================================

    void acceptStatus(
        bool isFavorite,
        ) {
      if (!isCurrentWatch()) {
        return;
      }

      _cancelFavoriteTimer();

      _hasConfirmedFavoriteStatus = true;

      emit(
        state.copyWith(
          isFavorite: isFavorite,

          isFavoriteLoading: false,

          clearFavoriteError: true,
        ),
      );
    }

    // ========================================================
    // Mark synchronization as unavailable.
    // ========================================================

    void markUnknown() {
      if (!isCurrentWatch()) {
        return;
      }

      _favoritesRevision++;

      _cancelFavoriteTimer();

      _hasConfirmedFavoriteStatus = false;

      emit(
        state.copyWith(
          isFavorite: false,

          isFavoriteLoading: false,

          favoriteError:
          'Failed to load favorite status.',
        ),
      );
    }

    void handleError(
        Object error,
        ) {
      if (!isCurrentWatch()) {
        return;
      }

      if (_handleSessionFailure(error)) {
        return;
      }

      markUnknown();
    }

    _cancelFavoriteTimer();

    _hasConfirmedFavoriteStatus = false;

    emit(
      state.copyWith(
        isFavorite: false,

        isFavoriteLoading: true,

        clearFavoriteError: true,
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

      // Prevent indefinite favorite synchronization.

      _favoriteCheckTimer = Timer(
        const Duration(seconds: 10),

        markUnknown,
      );

      // ======================================================
      // Watch confirmed favorite collection updates.
      // ======================================================

      _favoritesSub =
          repository.watchFavorites().listen(
                (items) {
              if (!isCurrentWatch()) {
                return;
              }

              _favoritesRevision++;

              final isFavorite = items.any(
                    (item) =>
                item.id == mealId &&
                    item.type == FavoriteType.meal,
              );

              acceptStatus(
                isFavorite,
              );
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
      // Required for local broadcast streams that
      // do not replay their current collection.
      // ======================================================

      final isFavorite =
      await repository.isFavorite(
        id: mealId,

        type: FavoriteType.meal,
      );

      if (!isCurrentWatch()) {
        return;
      }

      // Preserve a newer reactive status.

      if (revision !=
          _favoritesRevision) {
        return;
      }

      acceptStatus(
        isFavorite,
      );
    } catch (error) {
      if (!isCurrentWatch()) {
        return;
      }

      // Never ignore authentication failures because
      // a newer favorite stream event has arrived.

      if (_handleSessionFailure(error)) {
        return;
      }

      if (revision !=
          _favoritesRevision) {
        return;
      }

      markUnknown();
    }
  }



  Future<void> _reconcileFavoriteAfterToggle({
    required String mealId,
    required int requestId,
    required bool mutationFailed,
  }) async {
    final repository = favoritesRepository;

    bool isCurrent() {
      return _isCurrentMeal(
        requestId,
        mealId,
      ) &&
          _hasValidSession();
    }

    if (repository == null || !isCurrent()) {
      return;
    }

    final revision = ++_favoritesRevision;

    _cancelFavoriteTimer();

    _hasConfirmedFavoriteStatus = false;

    emit(
      state.copyWith(
        isFavorite: false,
        isFavoriteLoading: true,
        favoriteError: mutationFailed
            ? 'Failed to update favorite.'
            : null,
        clearFavoriteError: !mutationFailed,
      ),
    );

    try {
      // Read the authoritative status without canceling
      // the existing favorite subscription.

      final isFavorite = await repository
          .isFavorite(
        id: mealId,
        type: FavoriteType.meal,
      )
          .timeout(
        const Duration(seconds: 10),
      );

      if (!isCurrent()) {
        return;
      }

      // Never overwrite newer stream events.

      if (revision != _favoritesRevision) {
        if (mutationFailed) {
          emit(
            state.copyWith(
              favoriteError:
              'Failed to update favorite.',
            ),
          );
        }

        return;
      }

      _hasConfirmedFavoriteStatus = true;

      emit(
        state.copyWith(
          isFavorite: isFavorite,
          isFavoriteLoading: false,
          favoriteError: mutationFailed
              ? 'Failed to update favorite.'
              : null,
          clearFavoriteError: !mutationFailed,
        ),
      );
    } catch (error) {
      if (!isCurrent()) {
        return;
      }

      if (_handleSessionFailure(error)) {
        return;
      }

      // Preserve a newer authoritative stream event.

      if (revision != _favoritesRevision) {
        if (mutationFailed) {
          emit(
            state.copyWith(
              favoriteError:
              'Failed to update favorite.',
            ),
          );
        }

        return;
      }

      _hasConfirmedFavoriteStatus = false;

      emit(
        state.copyWith(
          isFavorite: false,
          isFavoriteLoading: false,
          favoriteError: mutationFailed
              ? 'Failed to update favorite.'
              : 'Failed to load favorite status.',
        ),
      );
    }
  }


  // ==========================================================
  // Toggle meal favorite.
  //
  // Require a confirmed favorite status and prevent
  // concurrent account mutations.
  // ==========================================================


  Future<bool> toggleFavorite() async {
    if (!_canInteract ||
        !canToggleFavorite ||
        !_hasValidSession()) {
      return hasConfirmedFavoriteStatus &&
          state.isFavorite;
    }

    final useCase = toggleFavoriteUseCase;

    final meal = state.meal;

    if (useCase == null ||
        meal == null ||
        meal.id != _requestedMealId) {
      return false;
    }

    final requestId = _requestId;

    final mealId = meal.id;

    final revision = _favoritesRevision;

    bool persistenceAttempted = false;

    _isTogglingFavorite = true;

    emit(
      state.copyWith(
        isTogglingFavorite: true,
        clearFavoriteError: true,
      ),
    );

    try {
      if (!_isCurrentMeal(
        requestId,
        mealId,
      ) ||
          !_hasValidSession()) {
        return false;
      }

      // Preserve the original meal identity.

      final favoriteItem =
      MealFavoriteMapper.fromMeal(meal);

      if (favoriteItem.id != mealId ||
          favoriteItem.type != FavoriteType.meal) {
        throw const FormatException(
          'Invalid meal favorite identity.',
        );
      }

      // Mark the mutation as attempted before persistence.

      persistenceAttempted = true;

      final isNowFavorite =
      await useCase(favoriteItem);

      if (!_isCurrentMeal(
        requestId,
        mealId,
      ) ||
          !_hasValidSession()) {
        return false;
      }

      // Accept the result only if no newer reactive
      // favorite event has already been received.

      if (revision == _favoritesRevision) {
        _cancelFavoriteTimer();

        _hasConfirmedFavoriteStatus = true;

        emit(
          state.copyWith(
            isFavorite: isNowFavorite,
            isFavoriteLoading: false,
            clearFavoriteError: true,
          ),
        );
      } else if (!_hasConfirmedFavoriteStatus) {
        // Reconcile uncertain storage without restarting
        // the existing stream subscription.

        await _reconcileFavoriteAfterToggle(
          mealId: mealId,
          requestId: requestId,
          mutationFailed: false,
        );
      }

      if (!_isCurrentMeal(
        requestId,
        mealId,
      ) ||
          !_hasValidSession()) {
        return false;
      }

      return _hasConfirmedFavoriteStatus &&
          state.isFavorite;
    } catch (error) {
      if (!_isCurrentMeal(
        requestId,
        mealId,
      )) {
        return false;
      }

      if (_handleSessionFailure(error)) {
        return false;
      }

      if (!_hasValidSession()) {
        return false;
      }

      if (persistenceAttempted) {
        // A failed response does not prove that the
        // underlying mutation was rejected.
        //
        // Never automatically repeat the toggle.

        await _reconcileFavoriteAfterToggle(
          mealId: mealId,
          requestId: requestId,
          mutationFailed: true,
        );

        if (!_isCurrentMeal(
          requestId,
          mealId,
        ) ||
            !_hasValidSession()) {
          return false;
        }
      }

      // Preserve failure feedback after reconciliation.

      emit(
        state.copyWith(
          favoriteError:
          'Failed to update favorite.',
        ),
      );

      return _hasConfirmedFavoriteStatus &&
          state.isFavorite;
    } finally {
      if (_isCurrentMeal(
        requestId,
        mealId,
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
  // Shared meal mutation handling.
  //
  // Used by food removal, meal information updates,
  // and serving-size scaling.
  // ==========================================================

  Future<void> _updateMeal({
    required Future<MealEntity> Function(
        MealEntity meal,
        ) operation,

    required String errorMessage,
  }) async {
    if (!_canInteract ||
        _isUpdating ||
        _isTogglingFavorite ||
        state.isLoading ||
        state.isDeleting ||
        state.isDeleted) {
      return;
    }

    final meal = state.meal;

    if (meal == null ||
        meal.id != _requestedMealId ||
        !_hasValidSession()) {
      return;
    }

    final requestId =
        _requestId;

    final revision =
        _mealRevision;

    final mealId =
        meal.id;

    _isUpdating = true;

    emit(
      state.copyWith(
        clearError: true,
      ),
    );

    try {
      if (!_isCurrentMeal(
        requestId,
        mealId,
      ) ||
          !_hasValidSession()) {
        return;
      }

      final updatedMeal =
      await operation(meal);

      if (!_isCurrentMeal(
        requestId,
        mealId,
      ) ||
          !_hasValidSession()) {
        return;
      }

      if (!_matchesMealIdentity(
        updatedMeal,
        mealId,
      )) {
        throw const FormatException(
          'Unexpected updated meal identity.',
        );
      }

      // Preserve newer updates from the active meal stream.

      if (revision == _mealRevision) {
        emit(
          state.copyWith(
            meal: updatedMeal,

            clearError: true,
          ),
        );
      }
    } catch (error) {
      if (!_isCurrentMeal(
        requestId,
        mealId,
      )) {
        return;
      }

      if (_handleSessionFailure(error)) {
        return;
      }

      if (!_hasValidSession()) {
        return;
      }

      // Do not automatically repeat a meal mutation.
      //
      // Some operations, such as scaling servings,
      // may not be idempotent.

      emit(
        state.copyWith(
          errorMessage: errorMessage,
        ),
      );
    } finally {
      if (_isCurrentMeal(
        requestId,
        mealId,
      )) {
        _isUpdating = false;

        emit(
          state.copyWith(),
        );
      }
    }
  }

  // ==========================================================
  // Remove food from the exact loaded meal.
  // ==========================================================

  Future<void> removeFood(
      String foodId,
      ) {
    if (!_canInteract) {
      return Future<void>.value();
    }

    if (foodId.trim().isEmpty ||
        foodId != foodId.trim()) {
      return Future<void>.value();
    }

    return _updateMeal(
      operation: (meal) =>
          updateMealUseCase.removeFood(
            mealId: meal.id,

            foodId: foodId,
          ),

      errorMessage:
      'Failed to remove food.',
    );
  }

  // ==========================================================
  // Update meal information.
  //
  // Preserve existing domain validation in the use case.
  // ==========================================================

  Future<void> updateMealInfo({
    required String name,
    required String mealType,
    required String timeLabel,
  }) {
    return _updateMeal(
      operation: (meal) =>
          updateMealUseCase.updateInfo(
            mealId: meal.id,

            name: name,

            mealType: mealType,

            timeLabel: timeLabel,
          ),

      errorMessage:
      'Failed to update meal.',
    );
  }

  // ==========================================================
  // Scale servings.
  // ==========================================================

  Future<void> scaleServings(
      double multiplier,
      ) {
    if (!_canInteract) {
      return Future<void>.value();
    }

    if (!multiplier.isFinite ||
        multiplier <= 0) {
      emit(
        state.copyWith(
          errorMessage:
          'Failed to scale servings.',
        ),
      );

      return Future<void>.value();
    }

    return _updateMeal(
      operation: (meal) =>
          updateMealUseCase.scaleServings(
            mealId: meal.id,

            multiplier: multiplier,
          ),

      errorMessage:
      'Failed to scale servings.',
    );
  }

  // ==========================================================
  // Delete the exact loaded meal.
  //
  // Successful meal deletion and favorite cleanup
  // remain separate persistence operations.
  // ==========================================================

  Future<bool> deleteMeal() async {
    if (!_canInteract ||
        _isUpdating ||
        _isTogglingFavorite ||
        state.isLoading ||
        state.isDeleting ||
        state.isDeleted) {
      return false;
    }

    final meal = state.meal;

    if (meal == null ||
        !_isValidMealId(meal.id) ||
        meal.id != _requestedMealId ||
        !_hasValidSession()) {
      return false;
    }

    final requestId =
        _requestId;

    final mealId =
        meal.id;

    _isUpdating = true;

    emit(
      state.copyWith(
        isDeleting: true,

        favoriteCleanupFailed: false,

        clearError: true,
      ),
    );

    try {
      if (!_isCurrentMeal(
        requestId,
        mealId,
      ) ||
          !_hasValidSession()) {
        return false;
      }

      // ======================================================
      // Step 1: Delete the meal.
      // ======================================================

      await updateMealUseCase.deleteMeal(
        mealId,
      );

      if (!_isCurrentMeal(
        requestId,
        mealId,
      ) ||
          !_hasValidSession()) {
        return false;
      }

      // ======================================================
      // Step 2: Remove the corresponding favorite.
      //
      // Cleanup failure must not reverse an already
      // completed meal deletion.
      // ======================================================

      bool cleanupFailed = false;

      final repository =
          favoritesRepository;

      if (repository != null) {
        try {
          if (!_isCurrentMeal(
            requestId,
            mealId,
          ) ||
              !_hasValidSession()) {
            return false;
          }

          await repository.removeFavorite(
            id: mealId,

            type: FavoriteType.meal,
          );

          if (!_isCurrentMeal(
            requestId,
            mealId,
          ) ||
              !_hasValidSession()) {
            return false;
          }
        } catch (error) {
          if (!_isCurrentMeal(
            requestId,
            mealId,
          )) {
            return false;
          }

          if (_handleSessionFailure(error)) {
            return false;
          }

          if (!_hasValidSession()) {
            return false;
          }

          cleanupFailed = true;
        }
      }

      // ======================================================
      // Step 3: Confirm current-session deletion.
      // ======================================================

      if (!_isCurrentMeal(
        requestId,
        mealId,
      ) ||
          !_hasValidSession()) {
        return false;
      }

      // Reject all old data stream callbacks.

      _requestId++;

      _mealRevision++;

      _favoritesRevision++;

      _favoriteWatchId++;

      _requestedMealId = null;

      _hasConfirmedFavoriteStatus = false;

      _isUpdating = false;

      _isTogglingFavorite = false;

      _cancelFavoriteTimer();

      final mealSubscription =
          _mealSub;

      final favoritesSubscription =
          _favoritesSub;

      _mealSub = null;

      _favoritesSub = null;

      emit(
        const MealDetailsState().copyWith(
          isDeleted: true,

          isDeleting: false,

          isFavorite: false,

          isFavoriteLoading: false,

          favoriteCleanupFailed:
          cleanupFailed,
        ),
      );

      unawaited(
        _cancelSubscription(
          mealSubscription,
        ),
      );

      unawaited(
        _cancelSubscription(
          favoritesSubscription,
        ),
      );

      return true;
    } catch (error) {
      if (!_isCurrentMeal(
        requestId,
        mealId,
      )) {
        return false;
      }

      if (_handleSessionFailure(error)) {
        return false;
      }

      if (!_hasValidSession()) {
        return false;
      }

      // Never automatically repeat an uncertain
      // meal deletion.

      emit(
        state.copyWith(
          isDeleting: false,

          errorMessage:
          'Failed to delete meal.',
        ),
      );

      return false;
    } finally {
      if (_isCurrentMeal(
        requestId,
        mealId,
      )) {
        _isUpdating = false;

        if (state.isDeleting) {
          emit(
            state.copyWith(
              isDeleting: false,
            ),
          );
        } else {
          emit(
            state.copyWith(),
          );
        }
      }
    }
  }

  // ==========================================================
  // Dispose.
  //
  // Reject every pending callback before releasing
  // timers and subscription resources.
  // ==========================================================

  @override
  Future<void> close() async {
    _isClosing = true;

    _sessionInvalidated = true;

    _requestId++;

    _mealRevision++;

    _favoritesRevision++;

    _favoriteWatchId++;

    _authSession = null;

    _loadedMealSession = null;

    _hasCapturedMealSession = false;

    _requestedMealId = null;

    _hasConfirmedFavoriteStatus = false;

    _isUpdating = false;

    _isTogglingFavorite = false;

    _cancelFavoriteTimer();

    final authSubscription =
        _authSessionSubscription;

    _authSessionSubscription = null;

    try {
      await Future.wait<void>([
        _cancelDataSubscriptions(),

        _cancelSubscription(
          authSubscription,
        ),
      ]);
    } finally {
      await super.close();
    }
  }
}
