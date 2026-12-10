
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
import 'package:nutrivision/features/recommendations/presentation/screens/recipe_details_screen.dart';

class SearchFoodArgs {
  final String? targetMealId;

  const SearchFoodArgs({
    this.targetMealId,
  });
}

class BarcodeLookupArgs {
  final String? targetMealId;

  const BarcodeLookupArgs({
    this.targetMealId,
  });
}

class ManualFoodEntryArgs {
  final String? targetMealId;

  const ManualFoodEntryArgs({
    this.targetMealId,
  });
}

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

class MealDetailsArgs {
  final String mealId;

  const MealDetailsArgs({
    this.mealId = MealMockDataSource.defaultMealId,
  });
}

class RecipeDetailsArgs {
  final String recipeId;

  const RecipeDetailsArgs({
    this.recipeId = 'recipe_lemon_herb_chicken_bowl',
  });
}

class FavoritesArgs {
  final FavoriteType initialTab;

  const FavoritesArgs({
    this.initialTab = FavoriteType.food,
  });
}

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
      case homeHub:
        return MaterialPageRoute<void>(
          settings: settings,
          builder: (_) => const DevNavigationHub(),
        );

      case searchFood:
        final args =
        settings.arguments as SearchFoodArgs?;

        return MaterialPageRoute<void>(
          settings: settings,
          builder: (_) => SearchFoodScreen(
            targetMealId: args?.targetMealId,
          ),
        );

      case barcodeLookup:
        final args =
        settings.arguments as BarcodeLookupArgs?;

        return MaterialPageRoute<void>(
          settings: settings,
          builder: (_) => BarcodeLookupScreen(
            targetMealId: args?.targetMealId,
          ),
        );

      case manualFoodEntry:
        final args =
        settings.arguments as ManualFoodEntryArgs?;

        return MaterialPageRoute<bool>(
          settings: settings,
          builder: (_) => ManualFoodEntryScreen(
            targetMealId: args?.targetMealId,
          ),
        );

      case foodDetails:
        final args =
        settings.arguments as FoodDetailsArgs?;

        return MaterialPageRoute<void>(
          settings: settings,
          builder: (_) => FoodDetailsScreen(
            foodId:
            args?.foodId ?? 'food_chicken_breast',
            initialFood: args?.initialFood,
            targetMealId: args?.targetMealId,
          ),
        );

      case mealDetails:
        final args =
        settings.arguments as MealDetailsArgs?;

        return MaterialPageRoute<void>(
          settings: settings,
          builder: (_) => MealDetailsScreen(
            mealId: args?.mealId ??
                MealMockDataSource.defaultMealId,
          ),
        );

      case recipeDetails:
        final args =
        settings.arguments as RecipeDetailsArgs?;

        return MaterialPageRoute<void>(
          settings: settings,
          builder: (_) => RecipeDetailsScreen(
            recipeId: args?.recipeId ??
                'recipe_lemon_herb_chicken_bowl',
          ),
        );

      case favorites:
        final args =
        settings.arguments as FavoritesArgs?;

        return MaterialPageRoute<void>(
          settings: settings,
          builder: (_) => FavoritesScreen(
            initialTab:
            args?.initialTab ?? FavoriteType.food,
          ),
        );

      case offline:
        return MaterialPageRoute<void>(
          settings: settings,
          builder: (_) => const NutriOfflineScreen(),
        );

      default:
        return MaterialPageRoute<void>(
          settings: settings,
          builder: (_) => const DevNavigationHub(),
        );
    }
  }
}
