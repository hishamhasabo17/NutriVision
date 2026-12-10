import 'package:nutrivision/features/food_analysis/domain/entities/food_item_entity.dart';
import 'package:nutrivision/features/food_analysis/domain/entities/manual_food_input.dart';
import 'package:nutrivision/features/food_analysis/domain/repositories/manual_food_repository.dart';

class SaveManualFoodUseCase {
  final ManualFoodRepository repository;

  const SaveManualFoodUseCase(
      this.repository,
      );

  Future<FoodItemEntity> call(
      ManualFoodInput input,
      ) async {
    final errors = input.validate();

    if (errors.isNotEmpty) {
      throw ArgumentError(
        'Invalid manual food input: '
            '${errors.map((error) => error.name).join(', ')}',
      );
    }

    return repository.createFood(input);
  }
}

