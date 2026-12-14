
import 'package:nutrivision/features/favorites/domain/entities/favorite_item_entity.dart';
import 'package:nutrivision/features/meal_tracking/domain/entities/meal_entity.dart';

class MealFavoriteMapper {
  const MealFavoriteMapper._();

  static FavoriteItemEntity fromMeal(MealEntity meal) {
    if (meal.id.trim().isEmpty) {
      throw ArgumentError.value(
        meal.id,
        'meal.id',
        'Meal ID must not be empty.',
      );
    }

    return FavoriteItemEntity(
      id: meal.id,
      type: FavoriteType.meal,
      title: meal.name,
      subtitle: meal.mealType,
      emoji: meal.emoji,
      calories: meal.totalCalories,
      proteinGrams: meal.exactTotalProtein.round(),
    );
  }
}
