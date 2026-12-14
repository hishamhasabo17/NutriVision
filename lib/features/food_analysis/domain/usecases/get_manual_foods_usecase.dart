import 'package:nutrivision/features/food_analysis/domain/entities/food_item_entity.dart';
import 'package:nutrivision/features/food_analysis/domain/repositories/manual_food_repository.dart';

class GetManualFoodsUseCase {
  final ManualFoodRepository repository;

  const GetManualFoodsUseCase(
      this.repository,
      );

  Future<List<FoodItemEntity>> call() {
    return repository.getFoods();
  }
}
