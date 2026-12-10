
import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';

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

  StreamSubscription<MealEntity>? _mealSub;

  StreamSubscription<List<FavoriteItemEntity>>?
  _favoritesSub;

  int _requestId = 0;
  int _mealRevision = 0;
  int _favoritesRevision = 0;

  bool _isClosing = false;
  bool _isUpdating = false;
  bool _isTogglingFavorite = false;

  bool get isUpdating => _isUpdating;

  String? _loadedMealSession;

  MealDetailsCubit({
    required this.getMealDetailsUseCase,
    required this.updateMealUseCase,
    this.favoritesRepository,
    this.toggleFavoriteUseCase,
  }) : super(const MealDetailsState());

  // ==========================================================
  // Session and request protection.
  // ==========================================================

  MealSessionGuard? get _sessionGuard {
    final repository = updateMealUseCase.repository;

    return repository is MealSessionGuard
        ? repository as MealSessionGuard
        : null;
  }

  bool _isCurrentRequest(int requestId) {
    return !isClosed &&
        !_isClosing &&
        requestId == _requestId;
  }

  void _ensureLoadedSession() {
    _sessionGuard?.ensureSession(
      _loadedMealSession,
    );
  }

  bool _hasValidSession() {
    try {
      _ensureLoadedSession();
      return true;
    } catch (_) {
      return false;
    }
  }

  Future<void> _cancelSubscriptions() async {
    final mealSubscription = _mealSub;
    final favoritesSubscription = _favoritesSub;

    _mealSub = null;
    _favoritesSub = null;

    await Future.wait<void>([
      if (mealSubscription != null)
        mealSubscription.cancel(),

      if (favoritesSubscription != null)
        favoritesSubscription.cancel(),
    ]);
  }

  // ==========================================================
  // Load meal.
  // ==========================================================

  Future<void> loadMeal(String mealId) async {
    if (isClosed ||
        _isClosing ||
        state.isDeleting) {
      return;
    }

    final requestId = ++_requestId;

    _mealRevision = 0;
    _favoritesRevision = 0;

    emit(
      const MealDetailsState().copyWith(
        isLoading: true,
        clearError: true,
      ),
    );

    try {
      final guard = _sessionGuard;
      final session = guard?.captureSession();

      _loadedMealSession = session;

      await _cancelSubscriptions();

      if (!_isCurrentRequest(requestId)) return;

      guard?.ensureSession(session);

      final meal =
      await getMealDetailsUseCase(mealId);

      if (!_isCurrentRequest(requestId)) return;

      guard?.ensureSession(session);

      if (meal == null) {
        emit(
          state.copyWith(
            isLoading: false,
            errorMessage: 'Meal could not be found.',
          ),
        );

        return;
      }

      // Show the meal independently of favorites.

      emit(
        state.copyWith(
          isLoading: false,
          meal: meal,
          clearError: true,
        ),
      );

      // Watch live meal changes.

      _mealSub = getMealDetailsUseCase
          .watch(mealId)
          .listen(
            (updatedMeal) {
          if (!_isCurrentRequest(requestId) ||
              state.isDeleted) {
            return;
          }

          if (!_hasValidSession()) {
            _invalidateLoadedMeal();
            return;
          }

          _mealRevision++;

          emit(
            state.copyWith(
              meal: updatedMeal,
              clearError: true,
            ),
          );
        },
        onError: (Object error, StackTrace stackTrace) {
          if (!_isCurrentRequest(requestId) ||
              state.isDeleted ||
              state.isDeleting) {
            return;
          }

          if (!_hasValidSession()) {
            _invalidateLoadedMeal();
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

      await _loadFavoriteStatus(
        mealId: meal.id,
        requestId: requestId,
      );
    } catch (_) {
      if (!_isCurrentRequest(requestId)) return;

      emit(
        state.copyWith(
          isLoading: false,
          clearMeal: true,
          isFavorite: false,
          errorMessage:
          'Failed to load meal details.',
        ),
      );
    }
  }

  void _invalidateLoadedMeal() {
    if (isClosed || _isClosing) return;

    _requestId++;

    emit(
      const MealDetailsState(
        errorMessage: 'Failed to load meal details.',
      ),
    );
  }

  // ==========================================================
  // Live favorite status.
  // ==========================================================

  Future<void> _loadFavoriteStatus({
    required String mealId,
    required int requestId,
  }) async {
    final repository = favoritesRepository;

    if (repository == null ||
        !_isCurrentRequest(requestId)) {
      return;
    }

    emit(
      state.copyWith(
        isFavoriteLoading: true,
        clearFavoriteError: true,
      ),
    );

    final revision = _favoritesRevision;

    try {
      _ensureLoadedSession();

      _favoritesSub =
          repository.watchFavorites().listen(
                (items) {
              if (!_isCurrentRequest(requestId) ||
                  state.isDeleted ||
                  state.meal?.id != mealId) {
                return;
              }

              if (!_hasValidSession()) {
                _invalidateLoadedMeal();
                return;
              }

              _favoritesRevision++;

              final isFavorite = items.any(
                    (item) =>
                item.id == mealId &&
                    item.type == FavoriteType.meal,
              );

              emit(
                state.copyWith(
                  isFavorite: isFavorite,
                  isFavoriteLoading: false,
                  clearFavoriteError: true,
                ),
              );
            },

            onError: (Object error, StackTrace stackTrace) {
              if (!_isCurrentRequest(requestId) ||
                  state.isDeleted) {
                return;
              }

              if (!_hasValidSession()) {
                _invalidateLoadedMeal();
                return;
              }

              _favoritesRevision++;

              emit(
                state.copyWith(
                  isFavoriteLoading: false,
                  favoriteError:
                  'Failed to load favorite status.',
                ),
              );
            },
          );

      final isFavorite =
      await repository.isFavorite(
        id: mealId,
        type: FavoriteType.meal,
      );

      if (!_isCurrentRequest(requestId)) return;

      _ensureLoadedSession();

      if (revision != _favoritesRevision ||
          state.meal?.id != mealId) {
        return;
      }

      emit(
        state.copyWith(
          isFavorite: isFavorite,
          isFavoriteLoading: false,
          clearFavoriteError: true,
        ),
      );
    } catch (_) {
      if (!_isCurrentRequest(requestId)) return;

      if (!_hasValidSession()) {
        _invalidateLoadedMeal();
        return;
      }

      if (revision != _favoritesRevision) {
        return;
      }

      emit(
        state.copyWith(
          isFavoriteLoading: false,
          favoriteError:
          'Failed to load favorite status.',
        ),
      );
    }
  }

  // ==========================================================
  // Toggle meal favorite.
  // ==========================================================

  Future<bool> toggleFavorite() async {
    if (isClosed ||
        _isClosing ||
        _isTogglingFavorite ||
        _isUpdating ||
        state.isLoading ||
        state.isFavoriteLoading ||
        state.isDeleting ||
        state.isDeleted) {
      return state.isFavorite;
    }

    final useCase = toggleFavoriteUseCase;
    final meal = state.meal;

    if (useCase == null || meal == null) {
      return state.isFavorite;
    }

    final requestId = _requestId;
    final revision = _favoritesRevision;

    _isTogglingFavorite = true;

    emit(
      state.copyWith(
        isTogglingFavorite: true,
        clearFavoriteError: true,
      ),
    );

    try {
      _ensureLoadedSession();

      final favoriteItem =
      MealFavoriteMapper.fromMeal(meal);

      final isNowFavorite =
      await useCase(favoriteItem);

      if (!_isCurrentRequest(requestId)) {
        return state.isFavorite;
      }

      _ensureLoadedSession();

      if (revision == _favoritesRevision &&
          state.meal?.id == meal.id) {
        emit(
          state.copyWith(
            isFavorite: isNowFavorite,
            clearFavoriteError: true,
          ),
        );
      }

      return state.isFavorite;
    } catch (_) {
      if (_isCurrentRequest(requestId)) {
        if (!_hasValidSession()) {
          _invalidateLoadedMeal();
        } else {
          emit(
            state.copyWith(
              favoriteError:
              'Failed to update favorite.',
            ),
          );
        }
      }

      return state.isFavorite;
    } finally {
      _isTogglingFavorite = false;

      if (_isCurrentRequest(requestId)) {
        emit(
          state.copyWith(
            isTogglingFavorite: false,
          ),
        );
      }
    }
  }

  // ==========================================================
  // Shared meal update handling.
  // ==========================================================

  Future<void> _updateMeal({
    required Future<MealEntity> Function(
        MealEntity meal,
        ) operation,

    required String errorMessage,
  }) async {
    if (isClosed ||
        _isClosing ||
        _isUpdating ||
        _isTogglingFavorite ||
        state.isLoading ||
        state.isDeleted) {
      return;
    }

    final meal = state.meal;

    if (meal == null) return;

    final requestId = _requestId;
    final revision = _mealRevision;

    _isUpdating = true;

    emit(
      state.copyWith(clearError: true),
    );

    try {
      _ensureLoadedSession();

      final updatedMeal =
      await operation(meal);

      if (!_isCurrentRequest(requestId)) return;

      _ensureLoadedSession();

      if (state.meal?.id != meal.id) return;

      // Preserve newer updates from the meal stream.

      if (revision == _mealRevision) {
        emit(
          state.copyWith(
            meal: updatedMeal,
            clearError: true,
          ),
        );
      }
    } catch (_) {
      if (!_isCurrentRequest(requestId)) return;

      if (!_hasValidSession()) {
        _invalidateLoadedMeal();
        return;
      }

      emit(
        state.copyWith(
          errorMessage: errorMessage,
        ),
      );
    } finally {
      _isUpdating = false;
    }
  }

  // ==========================================================
  // Remove food.
  // ==========================================================

  Future<void> removeFood(String foodId) {
    return _updateMeal(
      operation: (meal) =>
          updateMealUseCase.removeFood(
            mealId: meal.id,
            foodId: foodId,
          ),

      errorMessage: 'Failed to remove food.',
    );
  }

  // ==========================================================
  // Update meal information.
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

      errorMessage: 'Failed to update meal.',
    );
  }

  // ==========================================================
  // Scale servings.
  // ==========================================================

  Future<void> scaleServings(double multiplier) {
    return _updateMeal(
      operation: (meal) =>
          updateMealUseCase.scaleServings(
            mealId: meal.id,
            multiplier: multiplier,
          ),

      errorMessage: 'Failed to scale servings.',
    );
  }

  // ==========================================================
  // Delete meal.
  // ==========================================================

  Future<bool> deleteMeal() async {
    if (isClosed ||
        _isClosing ||
        _isUpdating ||
        _isTogglingFavorite ||
        state.isLoading ||
        state.isDeleting ||
        state.isDeleted) {
      return false;
    }

    final meal = state.meal;

    if (meal == null ||
        meal.id.trim().isEmpty) {
      return false;
    }

    final requestId = _requestId;

    final guard = _sessionGuard;
    final session = _loadedMealSession;

    _isUpdating = true;

    emit(
      state.copyWith(
        isDeleting: true,
        favoriteCleanupFailed: false,
        clearError: true,
      ),
    );

    try {
      guard?.ensureSession(session);

      await updateMealUseCase.deleteMeal(
        meal.id,
      );

      if (!_isCurrentRequest(requestId)) {
        return false;
      }

      guard?.ensureSession(session);

      // Delete the favorite reference, if present.
      // Failure here must not undo a successful meal deletion.

      bool cleanupFailed = false;

      final repository = favoritesRepository;

      if (repository != null) {
        try {
          guard?.ensureSession(session);

          await repository.removeFavorite(
            id: meal.id,
            type: FavoriteType.meal,
          );

          guard?.ensureSession(session);
        } catch (_) {
          cleanupFailed = true;
        }
      }

      if (!_isCurrentRequest(requestId)) {
        return false;
      }

      guard?.ensureSession(session);

      // Invalidate old stream callbacks.

      _requestId++;

      emit(
        const MealDetailsState().copyWith(
          isDeleted: true,
          favoriteCleanupFailed: cleanupFailed,
        ),
      );

      return true;
    } catch (_) {
      if (_isCurrentRequest(requestId)) {
        if (!_hasValidSession()) {
          _invalidateLoadedMeal();
        } else {
          emit(
            state.copyWith(
              isDeleting: false,
            ),
          );
        }
      }

      return false;
    } finally {
      _isUpdating = false;
    }
  }

  // ==========================================================
  // Dispose.
  // ==========================================================

  @override
  Future<void> close() async {
    _isClosing = true;
    _requestId++;

    try {
      await _cancelSubscriptions();
    } finally {
      await super.close();
    }
  }
}
