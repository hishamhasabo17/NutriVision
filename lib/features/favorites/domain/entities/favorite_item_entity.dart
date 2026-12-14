
import 'package:nutrivision/features/food_analysis/domain/entities/food_item_entity.dart';
import 'package:nutrivision/features/recommendations/domain/entities/recipe_entity.dart';

enum FavoriteType {
  food,
  recipe,
  meal,
}

class FavoriteItemEntity {
  final String id;

  final FavoriteType type;

  final String title;

  final String subtitle;

  final String emoji;

  final int calories;

  final int proteinGrams;

  final String? imageUrl;

  /// Complete food identity for food favorites.
  final FoodItemEntity? foodSnapshot;

  /// Complete recipe identity for recipe favorites.
  final RecipeEntity? recipeSnapshot;

  const FavoriteItemEntity({
    required this.id,
    required this.type,
    required this.title,
    required this.subtitle,
    required this.emoji,
    required this.calories,
    required this.proteinGrams,
    this.imageUrl,
    this.foodSnapshot,
    this.recipeSnapshot,
  });

  // ==========================================================
  // Food identity.
  // ==========================================================

  bool get hasFoodSnapshot =>
      type == FavoriteType.food &&
          foodSnapshot != null &&
          foodSnapshot!.id == id;

  // ==========================================================
  // Recipe identity.
  // ==========================================================

  bool get hasRecipeSnapshot {
    final recipe = recipeSnapshot;

    return type == FavoriteType.recipe &&
        recipe != null &&
        id.trim().isNotEmpty &&
        recipe.id == id &&
        recipe.title.trim().isNotEmpty &&
        recipe.rating.isFinite &&
        recipe.rating >= 0 &&
        recipe.rating <= 5 &&
        recipe.calories >= 0 &&
        recipe.proteinGrams >= 0 &&
        recipe.carbsGrams >= 0 &&
        recipe.fatGrams >= 0;
  }

  // ==========================================================
  // Identity equality.
  //
  // Preserve the original identity contract:
  // favorites are identified by type and ID.
  // ==========================================================

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        other is FavoriteItemEntity &&
            other.id == id &&
            other.type == type;
  }

  @override
  int get hashCode =>
      Object.hash(id, type);
}
