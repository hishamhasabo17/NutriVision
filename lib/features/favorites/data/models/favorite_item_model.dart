
import 'package:nutrivision/features/favorites/domain/entities/favorite_item_entity.dart';

import 'package:nutrivision/features/food_analysis/data/models/food_item_model.dart';
import 'package:nutrivision/features/food_analysis/domain/entities/food_item_entity.dart';

import 'package:nutrivision/features/recommendations/data/models/recipe_snapshot_model.dart';

class FavoriteItemModel extends FavoriteItemEntity {
  const FavoriteItemModel({
    required super.id,
    required super.type,
    required super.title,
    required super.subtitle,
    required super.emoji,
    required super.calories,
    required super.proteinGrams,
    super.imageUrl,
    super.foodSnapshot,
    super.recipeSnapshot,
  });

  // ==========================================================
  // Entity to model.
  // ==========================================================

  factory FavoriteItemModel.fromEntity(
      FavoriteItemEntity entity,
      ) {
    return FavoriteItemModel(
      id: entity.id,

      type: entity.type,

      title: entity.title,

      subtitle: entity.subtitle,

      emoji: entity.emoji,

      calories: entity.calories,

      proteinGrams: entity.proteinGrams,

      imageUrl: entity.imageUrl,

      foodSnapshot: entity.hasFoodSnapshot
          ? entity.foodSnapshot
          : null,

      recipeSnapshot: entity.hasRecipeSnapshot
          ? RecipeSnapshotModel.fromJson(
        RecipeSnapshotModel.toJson(
          entity.recipeSnapshot!,
        ),
        expectedId: entity.id,
      )
          : null,
    );
  }

  // ==========================================================
  // JSON to model.
  // ==========================================================

  factory FavoriteItemModel.fromJson(
      Map<String, dynamic> json,
      ) {
    final id = json['id'] as String;

    final type = FavoriteType.values.byName(
      json['type'] as String,
    );

    return FavoriteItemModel(
      id: id,

      type: type,

      title: json['title'] as String,

      subtitle: json['subtitle'] as String,

      emoji: json['emoji'] as String,

      calories:
      (json['calories'] as num).toInt(),

      proteinGrams:
      (json['proteinGrams'] as num).toInt(),

      imageUrl: json['imageUrl'] is String
          ? json['imageUrl'] as String
          : null,

      // ======================================================
      // Restore food snapshots.
      // ======================================================

      foodSnapshot: type == FavoriteType.food
          ? _readFoodSnapshot(
        json['foodSnapshot'],
        expectedId: id,
      )
          : null,

      // ======================================================
      // Restore recipe snapshots.
      // ======================================================

      recipeSnapshot: type == FavoriteType.recipe
          ? RecipeSnapshotModel.tryFromJson(
        json['recipeSnapshot'],
        expectedId: id,
      )
          : null,
    );
  }

  // ==========================================================
  // Read and validate food snapshot.
  // ==========================================================

  static FoodItemEntity? _readFoodSnapshot(
      dynamic value, {
        required String expectedId,
      }) {
    if (value is! Map) {
      return null;
    }

    try {
      final food = FoodItemModel.fromJson(
        Map<String, dynamic>.from(value),
      );

      if (food.id != expectedId) {
        return null;
      }

      if (!food.defaultServingAmount.isFinite ||
          food.defaultServingAmount <= 0 ||
          !food.detailServingAmount.isFinite ||
          food.detailServingAmount <= 0) {
        return null;
      }

      final nutrients = [
        food.caloriesPer100g,
        food.proteinPer100g,
        food.carbsPer100g,
        food.fatPer100g,
      ];

      if (nutrients.any(
            (value) =>
        !value.isFinite || value < 0,
      )) {
        return null;
      }

      return food;
    } on FormatException {
      return null;
    } on TypeError {
      return null;
    } on ArgumentError {
      return null;
    }
  }

  // ==========================================================
  // Model to JSON.
  // ==========================================================

  Map<String, dynamic> toJson() {
    return {
      'id': id,

      'type': type.name,

      'title': title,

      'subtitle': subtitle,

      'emoji': emoji,

      'calories': calories,

      'proteinGrams': proteinGrams,

      'imageUrl': imageUrl,

      // ======================================================
      // Store food snapshot only for valid food favorites.
      // ======================================================

      if (hasFoodSnapshot)
        'foodSnapshot': FoodItemModel.fromEntity(
          foodSnapshot!,
        ).toJson(),

      // ======================================================
      // Store recipe snapshot only for valid recipe favorites.
      // ======================================================

      if (hasRecipeSnapshot)
        'recipeSnapshot': RecipeSnapshotModel.toJson(
          recipeSnapshot!,
        ),
    };
  }
}
