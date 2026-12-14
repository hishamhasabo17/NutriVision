
import 'package:flutter/material.dart';

import 'package:nutrivision/core/widgets/dev_navigation_hub.dart';
import 'package:nutrivision/core/widgets/nutri_offline_screen.dart';

import 'package:nutrivision/features/favorites/domain/entities/favorite_item_entity.dart';
import 'package:nutrivision/features/favorites/presentation/screens/favorites_screen.dart';

import 'package:nutrivision/features/food_analysis/domain/entities/food_item_entity.dart';
import 'package:nutrivision/features/food_analysis/presentation/screens/food_details_screen.dart';
import 'package:nutrivision/features/food_analysis/presentation/screens/search_food_screen.dart';
import 'package:nutrivision/features/food_analysis/presentation/screens/barcode_lookup_screen.dart';
import 'package:nutrivision/features/food_analysis/presentation/screens/manual_food_entry_screen.dart';

import 'package:nutrivision/features/meal_tracking/data/datasources/meal_mock_datasource.dart';
import 'package:nutrivision/features/meal_tracking/presentation/screens/meal_details_screen.dart';

import 'package:nutrivision/features/recommendations/domain/entities/recipe_entity.dart';
import 'package:nutrivision/features/recommendations/presentation/screens/recipe_details_screen.dart';

// ============================================================
// Search Food Arguments.
// ============================================================

class SearchFoodArgs {
  final String? targetMealId;

  const SearchFoodArgs({
    this.targetMealId,
  });
}

// ============================================================
// Barcode Lookup Arguments.
// ============================================================

class BarcodeLookupArgs {
  final String? targetMealId;

  const BarcodeLookupArgs({
    this.targetMealId,
  });
}

// ============================================================
// Manual Food Entry Arguments.
// ============================================================

class ManualFoodEntryArgs {
  final String? targetMealId;

  const ManualFoodEntryArgs({
    this.targetMealId,
  });
}

// ============================================================
// Food Details Arguments.
// ============================================================

class FoodDetailsArgs {
  final String foodId;

  final FoodItemEntity? initialFood;

  final String? targetMealId;

  const FoodDetailsArgs({
    required this.foodId,
    this.initialFood,
    this.targetMealId,
  });
}

// ============================================================
// Meal Details Arguments.
// ============================================================

class MealDetailsArgs {
  final String mealId;

  const MealDetailsArgs({
    this.mealId = MealMockDataSource.defaultMealId,
  });
}

// ============================================================
// Recipe Details Arguments.
//
// initialRecipe remains available for source compatibility,
// but is not treated as proof of account ownership.
// ============================================================

class RecipeDetailsArgs {
  final String recipeId;

  final RecipeEntity? initialRecipe;

  const RecipeDetailsArgs({
    this.recipeId = 'recipe_lemon_herb_chicken_bowl',
    this.initialRecipe,
  });

  bool get hasValidRecipeId =>
      recipeId.trim().isNotEmpty &&
          recipeId == recipeId.trim();

  // Structural validation only.
  //
  // A valid snapshot is not necessarily owned by
  // the currently authenticated account.

  bool get hasValidSnapshot {
    final recipe = initialRecipe;

    return recipe != null &&
        hasValidRecipeId &&
        recipe.id == recipeId &&
        recipe.title.trim().isNotEmpty &&
        recipe.rating.isFinite &&
        recipe.rating >= 0 &&
        recipe.rating <= 5 &&
        recipe.calories >= 0 &&
        recipe.proteinGrams >= 0 &&
        recipe.carbsGrams >= 0 &&
        recipe.fatGrams >= 0 &&
        recipe.ingredients.isNotEmpty &&
        recipe.steps.isNotEmpty &&
        recipe.ingredients.every(
              (ingredient) =>
          ingredient.trim().isNotEmpty,
        ) &&
        recipe.steps.every(
              (step) =>
          step.trim().isNotEmpty,
        );
  }
}

// ============================================================
// Favorites Arguments.
// ============================================================

class FavoritesArgs {
  final FavoriteType initialTab;

  const FavoritesArgs({
    this.initialTab = FavoriteType.food,
  });
}

// ============================================================
// Application Routes.
// ============================================================

class AppRoutes {
  AppRoutes._();

  static const String homeHub = '/';

  static const String searchFood = '/search-food';

  static const String barcodeLookup = '/barcode-lookup';

  static const String manualFoodEntry = '/manual-food-entry';

  static const String foodDetails = '/food-details';

  static const String mealDetails = '/meal-details';

  static const String recipeDetails = '/recipe-details';

  static const String favorites = '/favorites';

  static const String offline = '/offline';

  static Route<dynamic> onGenerateRoute(
      RouteSettings settings,
      ) {
    switch (settings.name) {
    // ======================================================
    // Development Navigation Hub.
    // ======================================================

      case homeHub:
        return MaterialPageRoute<void>(
          settings: settings,
          builder: (_) => const DevNavigationHub(),
        );

    // ======================================================
    // Search Food.
    // ======================================================

      case searchFood:
        final args =
        settings.arguments as SearchFoodArgs?;

        return MaterialPageRoute<void>(
          settings: settings,
          builder: (_) => SearchFoodScreen(
            targetMealId: args?.targetMealId,
          ),
        );

    // ======================================================
    // Barcode Lookup.
    // ======================================================

      case barcodeLookup:
        final args =
        settings.arguments as BarcodeLookupArgs?;

        return MaterialPageRoute<void>(
          settings: settings,
          builder: (_) => BarcodeLookupScreen(
            targetMealId: args?.targetMealId,
          ),
        );

    // ======================================================
    // Manual Food Entry.
    // ======================================================

      case manualFoodEntry:
        final args =
        settings.arguments as ManualFoodEntryArgs?;

        return MaterialPageRoute<bool>(
          settings: settings,
          builder: (_) => ManualFoodEntryScreen(
            targetMealId: args?.targetMealId,
          ),
        );

    // ======================================================
    // Food Details.
    // ======================================================

      case foodDetails:
        final args =
        settings.arguments as FoodDetailsArgs?;

        return MaterialPageRoute<void>(
          settings: settings,
          builder: (_) => FoodDetailsScreen(
            foodId:
            args?.foodId ??
                'food_chicken_breast',

            initialFood: args?.initialFood,

            targetMealId: args?.targetMealId,
          ),
        );

    // ======================================================
    // Meal Details.
    // ======================================================

      case mealDetails:
        final args =
        settings.arguments as MealDetailsArgs?;

        return MaterialPageRoute<void>(
          settings: settings,
          builder: (_) => MealDetailsScreen(
            mealId:
            args?.mealId ??
                MealMockDataSource.defaultMealId,
          ),
        );

    // ======================================================
    // Recipe Details.
    //
    // Forward only the requested recipe identity.
    // Account-owned content must be resolved by
    // the session-aware use case.
    // ======================================================

      case recipeDetails:
        final arguments = settings.arguments;

        final String requestedRecipeId;

        if (arguments == null) {
          // Preserve the legacy development entry point.

          requestedRecipeId =
          'recipe_lemon_herb_chicken_bowl';
        } else if (
        arguments is RecipeDetailsArgs &&
            arguments.hasValidRecipeId) {
          requestedRecipeId = arguments.recipeId;
        } else {
          // Invalid explicit arguments must never
          // silently open a different recipe.

          requestedRecipeId = '';
        }

        return MaterialPageRoute<void>(
          // Do not retain recipe snapshots inside
          // the resulting route settings.

          settings: RouteSettings(
            name: settings.name,
            arguments: RecipeDetailsArgs(
              recipeId: requestedRecipeId,
            ),
          ),

          builder: (_) => RecipeDetailsScreen(
            recipeId: requestedRecipeId,
          ),
        );

    // ======================================================
    // Favorites.
    // ======================================================

      case favorites:
        final args =
        settings.arguments as FavoritesArgs?;

        return MaterialPageRoute<void>(
          settings: settings,
          builder: (_) => FavoritesScreen(
            initialTab:
            args?.initialTab ??
                FavoriteType.food,
          ),
        );

    // ======================================================
    // Offline.
    // ======================================================

      case offline:
        return MaterialPageRoute<void>(
          settings: settings,
          builder: (_) => const NutriOfflineScreen(),
        );

    // ======================================================
    // Default Route.
    // ======================================================

      default:
        return MaterialPageRoute<void>(
          settings: settings,
          builder: (_) => const DevNavigationHub(),
        );
    }
  }
}
