
import 'package:nutrivision/features/food_analysis/domain/entities/food_item_entity.dart';

enum FavoriteType { food, recipe, meal }

class FavoriteItemEntity {
  final String id;
  final FavoriteType type;
  final String title;
  final String subtitle;
  final String emoji;
  final int calories;
  final int proteinGrams;

  final String? imageUrl;

  // Complete food data for food favorites.
  // Legacy favorites and other favorite types
  // may not contain a snapshot.
  final FoodItemEntity? foodSnapshot;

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
  });

  bool get hasFoodSnapshot =>
      type == FavoriteType.food &&
          foodSnapshot != null &&
          foodSnapshot!.id == id;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is FavoriteItemEntity &&
            other.id == id &&
            other.type == type);
  }

  @override
  int get hashCode => Object.hash(id, type);
}
