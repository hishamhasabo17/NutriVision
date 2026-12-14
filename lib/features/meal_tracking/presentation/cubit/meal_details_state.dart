
import 'package:nutrivision/features/meal_tracking/domain/entities/meal_entity.dart';

class MealDetailsState {
  final bool isLoading;
  final String? errorMessage;
  final MealEntity? meal;

  // Favorites.
  final bool isFavorite;
  final bool isFavoriteLoading;
  final bool isTogglingFavorite;
  final String? favoriteError;

  // Deletion.
  final bool isDeleting;
  final bool isDeleted;
  final bool favoriteCleanupFailed;

  const MealDetailsState({
    this.isLoading = false,
    this.errorMessage,
    this.meal,
    this.isFavorite = false,
    this.isFavoriteLoading = false,
    this.isTogglingFavorite = false,
    this.favoriteError,
    this.isDeleting = false,
    this.isDeleted = false,
    this.favoriteCleanupFailed = false,
  });

  MealDetailsState copyWith({
    bool? isLoading,
    String? errorMessage,
    bool clearError = false,
    MealEntity? meal,
    bool clearMeal = false,
    bool? isFavorite,
    bool? isFavoriteLoading,
    bool? isTogglingFavorite,
    String? favoriteError,
    bool clearFavoriteError = false,
    bool? isDeleting,
    bool? isDeleted,
    bool? favoriteCleanupFailed,
  }) {
    return MealDetailsState(
      isLoading: isLoading ?? this.isLoading,

      errorMessage: clearError
          ? null
          : errorMessage ?? this.errorMessage,

      meal: clearMeal
          ? null
          : meal ?? this.meal,

      isFavorite:
      isFavorite ?? this.isFavorite,

      isFavoriteLoading:
      isFavoriteLoading ?? this.isFavoriteLoading,

      isTogglingFavorite:
      isTogglingFavorite ?? this.isTogglingFavorite,

      favoriteError: clearFavoriteError
          ? null
          : favoriteError ?? this.favoriteError,

      isDeleting:
      isDeleting ?? this.isDeleting,

      isDeleted:
      isDeleted ?? this.isDeleted,

      favoriteCleanupFailed:
      favoriteCleanupFailed ??
          this.favoriteCleanupFailed,
    );
  }
}
