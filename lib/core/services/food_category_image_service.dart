

import 'package:flutter/material.dart';

import 'package:nutrivision/core/services/food_image_service.dart';
import 'package:nutrivision/features/food_analysis/domain/entities/food_item_entity.dart';

/// Provides illustrative category icons when an exact
/// food photograph is unavailable.
///
/// Category icons never represent verified product images
/// and must not modify the food's nutritional identity.
class FoodCategoryImageService {
  const FoodCategoryImageService._();

  static IconData iconForFood(FoodItemEntity food) {
    // Preserve neutral representations for manual foods.
    if (food.source == FoodSource.manual) {
      return food.isLiquid
          ? Icons.local_drink_outlined
          : Icons.restaurant_outlined;
    }

    // Never represent commercial products using
    // speculative ingredient photographs.
    if (FoodImageService.isCommercialFood(food)) {
      return Icons.inventory_2_outlined;
    }

    if (food.isLiquid) {
      return Icons.local_drink_outlined;
    }

    final category =
    food.category.trim().toLowerCase();

    return switch (category) {
      'chicken' => Icons.dinner_dining_outlined,
      'rice' => Icons.rice_bowl_outlined,
      'eggs' => Icons.egg_outlined,
      'tuna' || 'fish' => Icons.set_meal_outlined,
      'potatoes' => Icons.lunch_dining_outlined,
      'oats' => Icons.breakfast_dining_outlined,
      'fruits' => Icons.apple_outlined,
      'vegetables' => Icons.eco_outlined,
      'meat' => Icons.restaurant_outlined,
      'dairy' => Icons.local_cafe_outlined,
      'bread' => Icons.bakery_dining_outlined,
      'pasta' => Icons.ramen_dining_outlined,
      'beverages' || 'drinks' =>
      Icons.local_drink_outlined,
      _ => Icons.restaurant_menu_rounded,
    };
  }
}
