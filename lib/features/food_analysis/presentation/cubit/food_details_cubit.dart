
import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:nutrivision/features/favorites/domain/entities/favorite_item_entity.dart';
import 'package:nutrivision/features/favorites/domain/repositories/favorites_repository.dart';
import 'package:nutrivision/features/favorites/domain/usecases/toggle_favorite_usecase.dart';
import 'package:nutrivision/features/food_analysis/domain/entities/food_item_entity.dart';
import 'package:nutrivision/features/food_analysis/domain/usecases/get_food_details_usecase.dart';
import 'package:nutrivision/features/food_analysis/presentation/cubit/food_details_state.dart';
import 'package:nutrivision/features/meal_tracking/data/datasources/meal_mock_datasource.dart';
import 'package:nutrivision/features/meal_tracking/domain/entities/meal_entity.dart';
import 'package:nutrivision/features/meal_tracking/domain/usecases/update_meal_usecase.dart';
import 'package:nutrivision/features/food_analysis/domain/entities/serving_size_policy.dart';

class FoodDetailsCubit extends Cubit<FoodDetailsState> {
  final GetFoodDetailsUseCase getFoodDetailsUseCase;
  final FavoritesRepository favoritesRepository;
  final ToggleFavoriteUseCase toggleFavoriteUseCase;
  final UpdateMealUseCase updateMealUseCase;

  StreamSubscription<List<FavoriteItemEntity>>?
  _favoritesSub;

  int _requestId = 0;
  int _favoritesRevision = 0;

  bool _isTogglingFavorite = false;
  bool _isClosing = false;

  FoodDetailsCubit({
    required this.getFoodDetailsUseCase,
    required this.favoritesRepository,
    required this.toggleFavoriteUseCase,
    required this.updateMealUseCase,
  }) : super(const FoodDetailsState());

  Future<void> loadFood({
    required String foodId,
    FoodItemEntity? initialFood,
  }) async {
    if (isClosed || _isClosing) return;

    final requestId = ++_requestId;

    emit(
      const FoodDetailsState().copyWith(
        isLoading: true,
        clearError: true,
      ),
    );

    try {
      final previousSubscription = _favoritesSub;
      _favoritesSub = null;

      await previousSubscription?.cancel();

      if (!_isCurrentRequest(requestId)) return;

      final food = initialFood ??
          await getFoodDetailsUseCase(foodId);

      if (!_isCurrentRequest(requestId)) return;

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

      // Display food independently of favorites.

      emit(
        state.copyWith(
          isLoading: false,
          food: food,
          servingGrams: food.detailServingGrams,
          isFavorite: false,
        ),
      );

      await _loadFavoriteStatus(
        food: food,
        requestId: requestId,
      );
    } catch (_) {
      if (!_isCurrentRequest(requestId)) return;

      emit(
        state.copyWith(
          isLoading: false,
          errorMessage:
          'Failed to load food details.',
        ),
      );
    }
  }

  Future<void> _loadFavoriteStatus({
    required FoodItemEntity food,
    required int requestId,
  }) async {
    if (!_isCurrentRequest(requestId)) return;

    final revision = _favoritesRevision;

    try {
      _favoritesSub =
          favoritesRepository.watchFavorites().listen(
                (items) {
              if (!_isCurrentRequest(requestId)) return;

              _favoritesRevision++;

              final isFavorite = items.any(
                    (item) =>
                item.id == food.id &&
                    item.type == FavoriteType.food,
              );

              if (state.isFavorite != isFavorite) {
                emit(
                  state.copyWith(
                    isFavorite: isFavorite,
                  ),
                );
              }
            },
            onError: (Object error, StackTrace stackTrace) {
              if (!_isCurrentRequest(requestId)) return;

              _favoritesRevision++;

              emit(
                state.copyWith(
                  isFavorite: false,
                  errorMessage:
                  'Failed to load favorite status.',
                ),
              );
            },
          );

      final isFavorite =
      await favoritesRepository.isFavorite(
        id: food.id,
        type: FavoriteType.food,
      );

      if (!_isCurrentRequest(requestId) ||
          revision != _favoritesRevision) {
        return;
      }

      emit(
        state.copyWith(
          isFavorite: isFavorite,
        ),
      );
    } catch (_) {
      if (!_isCurrentRequest(requestId) ||
          revision != _favoritesRevision) {
        return;
      }

      emit(
        state.copyWith(
          isFavorite: false,
          errorMessage:
          'Failed to load favorite status.',
        ),
      );
    }
  }


  void updateServingGrams(double grams) {
    if (isClosed ||
        _isClosing ||
        !grams.isFinite) {
      return;
    }

    final clamped = ServingSizePolicy.clamp(
      grams,
    );

    emit(
      state.copyWith(
        servingGrams: clamped,
      ),
    );
  }


  Future<bool> toggleFavorite() async {
    if (isClosed ||
        _isClosing ||
        _isTogglingFavorite) {
      return state.isFavorite;
    }

    final food = state.food;

    if (food == null) return false;

    final requestId = _requestId;
    final revision = _favoritesRevision;

    _isTogglingFavorite = true;
    emit(state.copyWith(clearError: true));


    final favoriteItem = FavoriteItemEntity(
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



    try {
      final isNowFav =
      await toggleFavoriteUseCase(favoriteItem);

      if (!_isCurrentRequest(requestId)) {
        return state.isFavorite;
      }

      // Do not overwrite newer stream updates.

      if (revision == _favoritesRevision &&
          state.food?.id == food.id) {
        emit(
          state.copyWith(
            isFavorite: isNowFav,
            clearError: true,
          ),
        );
      }

      return state.isFavorite;
    } catch (_) {
      if (_isCurrentRequest(requestId) &&
          revision == _favoritesRevision) {
        emit(
          state.copyWith(
            errorMessage:
            'Failed to update favorite.',
          ),
        );
      }

      return state.isFavorite;
    } finally {
      _isTogglingFavorite = false;
    }
  }

  Future<MealEntity?> addToMeal({
    String? mealId,
  }) async {
    if (isClosed ||
        _isClosing ||
        state.isAddingToMeal) {
      return null;
    }

    final food = state.food;

    if (food == null) return null;

    final requestId = _requestId;
    final servingGrams = state.servingGrams;

    emit(
      state.copyWith(
        isAddingToMeal: true,
        clearError: true,
      ),
    );

    try {
      final updatedMeal =
      await updateMealUseCase.addFood(
        mealId:
        mealId ?? MealMockDataSource.defaultMealId,
        food: food,
        servingGrams: servingGrams,
      );

      if (!_isCurrentRequest(requestId)) {
        return null;
      }

      emit(
        state.copyWith(
          isAddingToMeal: false,
        ),
      );

      return updatedMeal;
    } catch (_) {
      if (_isCurrentRequest(requestId)) {
        emit(
          state.copyWith(
            isAddingToMeal: false,
            errorMessage:
            'Failed to add food to meal.',
          ),
        );
      }

      return null;
    }
  }

  bool _isCurrentRequest(int requestId) {
    return !isClosed &&
        !_isClosing &&
        requestId == _requestId;
  }

  @override
  Future<void> close() async {
    _isClosing = true;
    _requestId++;

    final subscription = _favoritesSub;
    _favoritesSub = null;

    await subscription?.cancel();

    return super.close();
  }
}
