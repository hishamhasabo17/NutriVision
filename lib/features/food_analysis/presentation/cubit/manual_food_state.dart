import 'package:nutrivision/features/food_analysis/domain/entities/food_item_entity.dart';
import 'package:nutrivision/features/food_analysis/domain/entities/manual_food_input.dart';

enum ManualFoodStatus {
  initial,
  invalidInput,
  saving,
  success,
  failure,
}

class ManualFoodState {
  final ManualFoodStatus status;

  final FoodItemEntity? food;

  final List<ManualFoodValidationError> validationErrors;

  final String? errorMessage;

  const ManualFoodState({
    this.status = ManualFoodStatus.initial,
    this.food,
    this.validationErrors = const [],
    this.errorMessage,
  });

  bool get isInitial =>
      status == ManualFoodStatus.initial;

  bool get isSaving =>
      status == ManualFoodStatus.saving;

  bool get isSuccess =>
      status == ManualFoodStatus.success;

  bool get isFailure =>
      status == ManualFoodStatus.failure;

  bool get hasValidationErrors =>
      validationErrors.isNotEmpty;

  bool get hasError =>
      isFailure || hasValidationErrors;

  bool get canSubmit =>
      !isSaving && !isSuccess;

  bool hasValidationError(
      ManualFoodValidationError error,
      ) {
    return validationErrors.contains(error);
  }
}

