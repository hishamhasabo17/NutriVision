import 'package:nutrivision/features/food_analysis/domain/entities/food_item_entity.dart';
import 'package:nutrivision/features/food_analysis/domain/entities/manual_food_input.dart';

abstract class ManualFoodRepository {
  Future<FoodItemEntity> createFood(
      ManualFoodInput input,
      );

  Future<List<FoodItemEntity>> getFoods();

  Future<FoodItemEntity?> getFoodById(
      String id,
      );

  Future<bool> deleteFood(
      String id,
      );
}

