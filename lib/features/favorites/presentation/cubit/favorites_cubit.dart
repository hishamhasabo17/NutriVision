
import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';

import 'package:nutrivision/core/services/auth_session_service.dart';

import 'package:nutrivision/features/favorites/domain/entities/favorite_item_entity.dart';
import 'package:nutrivision/features/favorites/domain/repositories/favorites_repository.dart';
import 'package:nutrivision/features/favorites/domain/usecases/get_favorites_usecase.dart';
import 'package:nutrivision/features/favorites/presentation/cubit/favorites_state.dart';

class FavoritesCubit extends Cubit<FavoritesState> {
  final GetFavoritesUseCase getFavoritesUseCase;

  final FavoritesRepository favoritesRepository;

  final AuthSessionService? authSessionService;

  // ==========================================================
  // Authentication session protection.
  // ==========================================================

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

  Timer? _initialLoadTimer;

  int _requestId = 0;

  int _favoritesRevision = 0;

  bool _hasConfirmedFavorites = false;

  // ==========================================================
  // Pending removal operations.
  //
  // Track logical identities instead of entity instances.
  // ==========================================================

  final Set<(FavoriteType, String)> _pendingRemovals = {};

  FavoritesCubit({
    required this.getFavoritesUseCase,
    required this.favoritesRepository,
    this.authSessionService,
    FavoriteType initialTab = FavoriteType.food,
  }) : super(
    FavoritesState(
      selectedTab: initialTab,
    ),
  ) {
    _initializeAuthSession();
  }

  // ==========================================================
  // Public lifecycle and synchronization status.
  // ==========================================================

  bool get isSessionInvalidated =>
      _sessionInvalidated;

  bool get hasConfirmedFavorites =>
      !_sessionInvalidated &&
          _hasConfirmedFavorites;

  bool get _isAvailable =>
      !isClosed && !_isClosing;

  bool get _canInteract =>
      _isAvailable &&
          !_sessionInvalidated &&
          _checkAuthSession();

  // ==========================================================
  // Initialize the original authentication session.
  //
  // A Cubit must never adopt a different account.
  // ==========================================================

  void _initializeAuthSession() {
    final service = authSessionService;

    // Preserve compatibility with legacy constructors
    // and independently constructed unit tests.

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
  // Verify the originally captured session.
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
      // Authentication tracking failures must not
      // leave account-owned data visible.
    }

    _invalidateSession();

    return false;
  }

  // ==========================================================
  // Identify typed authentication failures.
  // ==========================================================

  bool _handleSessionFailure(
      Object error,
      ) {
    if (error is AuthSessionChangedException ||
        error is AuthSessionRequiredException) {
      _invalidateSession();

      return true;
    }

    return false;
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
      // Cancellation failures must not restore
      // an invalidated subscription.
    }
  }

  void _cancelInitialLoadTimer() {
    _initialLoadTimer?.cancel();

    _initialLoadTimer = null;
  }

  // ==========================================================
  // Permanently invalidate the current Cubit session.
  //
  // Clear account-owned information and reject all
  // outstanding asynchronous responses.
  // ==========================================================

  void _invalidateSession() {
    if (!_isAvailable ||
        _sessionInvalidated) {
      return;
    }

    _sessionInvalidated = true;

    _requestId++;

    _favoritesRevision++;

    _authSession = null;

    _hasConfirmedFavorites = false;

    _pendingRemovals.clear();

    _cancelInitialLoadTimer();

    final favoritesSubscription =
        _favoritesSub;

    final authSubscription =
        _authSessionSubscription;

    _favoritesSub = null;

    _authSessionSubscription = null;

    // Replace the entire state instead of retaining
    // any information owned by the previous session.

    emit(
      FavoritesState(
        selectedTab: state.selectedTab,
      ).copyWith(
        isLoading: false,
        allFavorites:
        const <FavoriteItemEntity>[],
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
  // Request and lifecycle protection.
  // ==========================================================

  bool _isCurrentRequest(
      int requestId,
      ) {
    return _canInteract &&
        requestId == _requestId;
  }

  // ==========================================================
  // Favorite identity helpers.
  // ==========================================================

  static (FavoriteType, String) _identity(
      FavoriteItemEntity item,
      ) {
    return (
    item.type,
    item.id,
    );
  }

  bool isRemoving(
      FavoriteItemEntity item,
      ) {
    return !_sessionInvalidated &&
        _pendingRemovals.contains(
          _identity(item),
        );
  }

  bool _containsFavorite(
      FavoriteItemEntity expectedItem,
      ) {
    return state.allFavorites.any(
          (item) =>
          identical(item, expectedItem),
    );
  }

  // ==========================================================
  // Confirm a successfully loaded favorite collection.
  //
  // An empty list is valid only when returned by the
  // selected repository's confirmed read or stream.
  // ==========================================================

  void _acceptFavorites(
      List<FavoriteItemEntity> items, {
        required int requestId,
      }) {
    if (!_isCurrentRequest(requestId)) {
      return;
    }

    _cancelInitialLoadTimer();

    _hasConfirmedFavorites = true;

    emit(
      state.copyWith(
        isLoading: false,

        allFavorites:
        List<FavoriteItemEntity>.unmodifiable(
          items,
        ),

        clearError: true,
      ),
    );
  }

  // ==========================================================
  // Mark favorite synchronization as unavailable.
  //
  // Never represent a failed storage read as a
  // successfully loaded empty favorites collection.
  // ==========================================================

  void _markFavoritesUnavailable({
    required int requestId,
    required String errorMessage,
  }) {
    if (!_isCurrentRequest(requestId)) {
      return;
    }

    _cancelInitialLoadTimer();

    _hasConfirmedFavorites = false;

    emit(
      state.copyWith(
        isLoading: false,

        allFavorites:
        const <FavoriteItemEntity>[],

        errorMessage: errorMessage,
      ),
    );
  }

  // ==========================================================
  // Load favorites.
  //
  // Subscribe to reactive updates and perform an
  // initial read without allowing an older result
  // to overwrite a newer stream event.
  // ==========================================================

  Future<void> loadFavorites() async {
    if (!_canInteract ||
        _pendingRemovals.isNotEmpty) {
      return;
    }

    final requestId = ++_requestId;

    _favoritesRevision++;

    _hasConfirmedFavorites = false;

    _cancelInitialLoadTimer();

    emit(
      state.copyWith(
        isLoading: true,

        allFavorites:
        const <FavoriteItemEntity>[],

        clearError: true,
      ),
    );

    final previousSubscription =
        _favoritesSub;

    _favoritesSub = null;

    try {
      await _cancelSubscription(
        previousSubscription,
      );

      if (!_isCurrentRequest(requestId)) {
        return;
      }

      final initialRevision =
          _favoritesRevision;

      // Prevent an indefinite initial loading state
      // when storage does not return a usable result.

      _initialLoadTimer = Timer(
        const Duration(seconds: 10),
            () {
          if (!_isCurrentRequest(requestId) ||
              _hasConfirmedFavorites) {
            return;
          }

          _markFavoritesUnavailable(
            requestId: requestId,

            errorMessage:
            'Failed to load favorites.',
          );
        },
      );

      // ======================================================
      // Observe confirmed reactive updates.
      // ======================================================

      _favoritesSub =
          getFavoritesUseCase.watch().listen(
                (updatedItems) {
              if (!_isCurrentRequest(requestId)) {
                return;
              }

              _favoritesRevision++;

              _acceptFavorites(
                updatedItems,

                requestId: requestId,
              );
            },

            onError: (
                Object error,
                StackTrace stackTrace,
                ) {
              if (!_isCurrentRequest(requestId)) {
                return;
              }

              if (_handleSessionFailure(error)) {
                return;
              }

              _favoritesRevision++;

              // The stream may recover when a later
              // server-confirmed snapshot becomes available.

              _markFavoritesUnavailable(
                requestId: requestId,

                errorMessage:
                'Failed to load favorites.',
              );
            },

            onDone: () {
              if (!_isCurrentRequest(requestId)) {
                return;
              }

              _favoritesRevision++;

              _markFavoritesUnavailable(
                requestId: requestId,

                errorMessage:
                'Failed to load favorites.',
              );
            },
          );

      // ======================================================
      // Perform an initial storage read.
      //
      // Required for local broadcast streams that
      // do not replay their current collection.
      // ======================================================

      final items =
      await getFavoritesUseCase();

      if (!_isCurrentRequest(requestId)) {
        return;
      }

      if (initialRevision !=
          _favoritesRevision) {
        // A newer reactive event already determined
        // the current synchronization state.

        return;
      }

      _acceptFavorites(
        items,

        requestId: requestId,
      );
    } catch (error) {
      if (!_isCurrentRequest(requestId)) {
        return;
      }

      if (_handleSessionFailure(error)) {
        return;
      }

      // Preserve a confirmed result received through
      // the active stream.

      if (_hasConfirmedFavorites) {
        return;
      }

      _markFavoritesUnavailable(
        requestId: requestId,

        errorMessage:
        'Failed to load favorites.',
      );
    }
  }

  // ==========================================================
  // Select a favorite tab.
  // ==========================================================

  void selectTab(
      FavoriteType tab,
      ) {
    if (!_canInteract ||
        state.selectedTab == tab) {
      return;
    }

    emit(
      state.copyWith(
        selectedTab: tab,
      ),
    );
  }



  Future<void> _reconcileAfterRemoval({
    required int requestId,
    required bool removalFailed,
  }) async {
    if (!_isCurrentRequest(requestId)) {
      return;
    }

    final revision = _favoritesRevision;

    try {
      final items = await getFavoritesUseCase();

      if (!_isCurrentRequest(requestId)) {
        return;
      }

      if (revision != _favoritesRevision) {
        // A newer stream event has already updated
        // the synchronization state.

        if (_hasConfirmedFavorites && removalFailed) {
          emit(
            state.copyWith(
              isLoading: false,
              errorMessage: 'Failed to remove favorite.',
            ),
          );
        }

        return;
      }

      _cancelInitialLoadTimer();

      _hasConfirmedFavorites = true;

      emit(
        state.copyWith(
          isLoading: false,
          allFavorites:
          List<FavoriteItemEntity>.unmodifiable(
            items,
          ),
          errorMessage: removalFailed
              ? 'Failed to remove favorite.'
              : null,
          clearError: !removalFailed,
        ),
      );
    } catch (error) {
      if (!_isCurrentRequest(requestId)) {
        return;
      }

      if (_handleSessionFailure(error)) {
        return;
      }

      if (revision != _favoritesRevision &&
          _hasConfirmedFavorites) {
        return;
      }

      _markFavoritesUnavailable(
        requestId: requestId,
        errorMessage: 'Failed to load favorites.',
      );
    }
  }


  // ==========================================================
  // Remove an exact favorite from the confirmed
  // current-session collection.
  //
  // Reject stale item references and duplicate removal
  // requests for the same logical identity.
  // ==========================================================



  Future<void> removeFavorite(
      FavoriteItemEntity item,
      ) async {
    if (!_canInteract ||
        state.isLoading ||
        !_hasConfirmedFavorites ||
        item.id.trim().isEmpty ||
        item.id != item.id.trim() ||
        !_containsFavorite(item) ||
        isRemoving(item)) {
      return;
    }

    final requestId = _requestId;

    final identity = _identity(item);

    _pendingRemovals.add(identity);

    bool requiresReconciliation = false;

    bool removalFailed = false;

    emit(
      state.copyWith(
        clearError: true,
      ),
    );

    try {
      if (!_isCurrentRequest(requestId)) {
        return;
      }

      await favoritesRepository.removeFavorite(
        id: item.id,
        type: item.type,
      );

      if (!_isCurrentRequest(requestId)) {
        return;
      }

      final stillPresent = state.allFavorites.any(
            (favorite) =>
        favorite.id == item.id &&
            favorite.type == item.type,
      );

      if (stillPresent || !_hasConfirmedFavorites) {
        requiresReconciliation = true;

        _hasConfirmedFavorites = false;
      }
    } catch (error) {
      if (!_isCurrentRequest(requestId)) {
        return;
      }

      if (_handleSessionFailure(error)) {
        return;
      }

      removalFailed = true;

      requiresReconciliation = true;

      _hasConfirmedFavorites = false;

      _markFavoritesUnavailable(
        requestId: requestId,
        errorMessage: 'Failed to remove favorite.',
      );
    } finally {
      _pendingRemovals.remove(identity);

      if (_isCurrentRequest(requestId) &&
          _pendingRemovals.isEmpty) {
        if (requiresReconciliation ||
            !_hasConfirmedFavorites) {
          await _reconcileAfterRemoval(
            requestId: requestId,
            removalFailed: removalFailed ||
                state.errorMessage ==
                    'Failed to remove favorite.',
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
  // Invalidate all callbacks before cancelling
  // subscriptions and timers.
  // ==========================================================

  @override
  Future<void> close() async {
    _isClosing = true;

    _sessionInvalidated = true;

    _requestId++;

    _favoritesRevision++;

    _hasConfirmedFavorites = false;

    _authSession = null;

    _pendingRemovals.clear();

    _cancelInitialLoadTimer();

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
