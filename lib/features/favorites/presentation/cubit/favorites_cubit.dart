
import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';

import 'package:nutrivision/features/favorites/domain/entities/favorite_item_entity.dart';
import 'package:nutrivision/features/favorites/domain/repositories/favorites_repository.dart';
import 'package:nutrivision/features/favorites/domain/usecases/get_favorites_usecase.dart';
import 'package:nutrivision/features/favorites/presentation/cubit/favorites_state.dart';

class FavoritesCubit extends Cubit<FavoritesState> {
  final GetFavoritesUseCase getFavoritesUseCase;
  final FavoritesRepository favoritesRepository;

  StreamSubscription<List<FavoriteItemEntity>>?
  _favoritesSub;

  final Set<FavoriteItemEntity> _pendingRemovals = {};

  int _requestId = 0;

  bool _isClosing = false;

  FavoritesCubit({
    required this.getFavoritesUseCase,
    required this.favoritesRepository,
    FavoriteType initialTab = FavoriteType.food,
  }) : super(
    FavoritesState(
      selectedTab: initialTab,
    ),
  );

  // ==========================================================
  // Request and lifecycle protection.
  // ==========================================================

  bool _isCurrentRequest(int requestId) {
    return !isClosed &&
        !_isClosing &&
        requestId == _requestId;
  }

  bool isRemoving(FavoriteItemEntity item) {
    return _pendingRemovals.contains(item);
  }

  // ==========================================================
  // Load favorites.
  // ==========================================================

  Future<void> loadFavorites() async {
    if (isClosed || _isClosing) return;

    final requestId = ++_requestId;

    bool receivedStreamUpdate = false;

    emit(
      state.copyWith(
        isLoading: true,
        allFavorites: const <FavoriteItemEntity>[],
        clearError: true,
      ),
    );

    try {
      final previousSubscription = _favoritesSub;

      _favoritesSub = null;

      await previousSubscription?.cancel();

      if (!_isCurrentRequest(requestId)) return;

      // Watch live favorites updates.

      _favoritesSub =
          getFavoritesUseCase.watch().listen(
                (updatedItems) {
              if (!_isCurrentRequest(requestId)) {
                return;
              }

              receivedStreamUpdate = true;

              emit(
                state.copyWith(
                  isLoading: false,

                  allFavorites: List.unmodifiable(
                    updatedItems,
                  ),

                  clearError: true,
                ),
              );
            },

            onError: (
                Object error,
                StackTrace stackTrace,
                ) {
              if (!_isCurrentRequest(requestId)) {
                return;
              }

              receivedStreamUpdate = true;

              emit(
                state.copyWith(
                  isLoading: false,

                  allFavorites:
                  const <FavoriteItemEntity>[],

                  errorMessage:
                  'Failed to load favorites.',
                ),
              );
            },
          );

      // Load initial data.

      final items = await getFavoritesUseCase();

      if (!_isCurrentRequest(requestId) ||
          receivedStreamUpdate) {
        return;
      }

      emit(
        state.copyWith(
          isLoading: false,

          allFavorites: List.unmodifiable(
            items,
          ),

          clearError: true,
        ),
      );
    } catch (_) {
      if (!_isCurrentRequest(requestId) ||
          receivedStreamUpdate) {
        return;
      }

      emit(
        state.copyWith(
          isLoading: false,

          allFavorites:
          const <FavoriteItemEntity>[],

          errorMessage:
          'Failed to load favorites.',
        ),
      );
    }
  }

  // ==========================================================
  // Select favorite tab.
  // ==========================================================

  void selectTab(FavoriteType tab) {
    if (isClosed ||
        _isClosing ||
        state.selectedTab == tab) {
      return;
    }

    emit(
      state.copyWith(
        selectedTab: tab,
      ),
    );
  }

  // ==========================================================
  // Remove favorite.
  // ==========================================================

  Future<void> removeFavorite(
      FavoriteItemEntity item,
      ) async {
    if (isClosed ||
        _isClosing ||
        state.isLoading ||
        item.id.trim().isEmpty ||
        isRemoving(item)) {
      return;
    }

    final requestId = _requestId;

    _pendingRemovals.add(item);

    emit(
      state.copyWith(
        clearError: true,
      ),
    );

    try {
      await favoritesRepository.removeFavorite(
        id: item.id,
        type: item.type,
      );

      // The favorites stream remains the source of truth.
      // Do not overwrite newer stream updates.
    } catch (_) {
      if (!_isCurrentRequest(requestId)) {
        return;
      }

      emit(
        state.copyWith(
          errorMessage:
          'Failed to remove favorite.',
        ),
      );
    } finally {
      _pendingRemovals.remove(item);
    }
  }

  // ==========================================================
  // Dispose.
  // ==========================================================

  @override
  Future<void> close() async {
    _isClosing = true;

    _requestId++;

    final subscription = _favoritesSub;

    _favoritesSub = null;

    try {
      await subscription?.cancel();
    } finally {
      _pendingRemovals.clear();

      await super.close();
    }
  }
}
