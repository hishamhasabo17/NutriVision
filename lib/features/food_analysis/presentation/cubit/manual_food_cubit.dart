import 'package:flutter_bloc/flutter_bloc.dart';

import 'package:nutrivision/features/food_analysis/domain/entities/manual_food_input.dart';
import 'package:nutrivision/features/food_analysis/domain/usecases/save_manual_food_usecase.dart';
import 'package:nutrivision/features/food_analysis/presentation/cubit/manual_food_state.dart';

class ManualFoodCubit extends Cubit<ManualFoodState> {
  final SaveManualFoodUseCase saveManualFoodUseCase;

  ManualFoodInput? _lastInput;

  int _requestId = 0;

  ManualFoodCubit({
    required this.saveManualFoodUseCase,
  }) : super(const ManualFoodState());

  // --------------------------------------------------
  // Validate and save a manual food.
  // --------------------------------------------------

  Future<void> saveFood(
      ManualFoodInput input,
      ) async {
    if (isClosed ||
        state.isSaving ||
        state.isSuccess) {
      return;
    }

    final currentRequestId = ++_requestId;

    _lastInput = input;

    final validationErrors = input.validate();

    if (validationErrors.isNotEmpty) {
      emit(
        ManualFoodState(
          status: ManualFoodStatus.invalidInput,
          validationErrors: validationErrors,
        ),
      );

      return;
    }

    emit(
      const ManualFoodState(
        status: ManualFoodStatus.saving,
      ),
    );

    try {
      final food = await saveManualFoodUseCase(
        input,
      );

      if (!_isCurrentRequest(currentRequestId)) {
        return;
      }

      _lastInput = null;

      emit(
        ManualFoodState(
          status: ManualFoodStatus.success,
          food: food,
        ),
      );
    } catch (_) {
      if (!_isCurrentRequest(currentRequestId)) {
        return;
      }

      emit(
        const ManualFoodState(
          status: ManualFoodStatus.failure,
          errorMessage:
          'Unable to save food. Please try again.',
        ),
      );
    }
  }

  // --------------------------------------------------
  // Retry the previous failed save operation.
  // --------------------------------------------------

  Future<void> retry() async {
    if (isClosed || !state.isFailure) {
      return;
    }

    final input = _lastInput;

    if (input == null) {
      return;
    }

    await saveFood(input);
  }

  // --------------------------------------------------
  // Clear errors when the user edits the form.
  // --------------------------------------------------

  void clearErrors() {
    if (isClosed ||
        state.isSaving ||
        state.isSuccess) {
      return;
    }

    if (!state.hasError) {
      return;
    }

    _requestId++;

    _lastInput = null;

    emit(const ManualFoodState());
  }

  // --------------------------------------------------
  // Reset the manual food form state.
  // --------------------------------------------------

  void reset() {
    if (isClosed || state.isSaving) {
      return;
    }

    _requestId++;

    _lastInput = null;

    emit(const ManualFoodState());
  }

  // --------------------------------------------------
  // Protect against stale asynchronous results.
  // --------------------------------------------------

  bool _isCurrentRequest(int requestId) {
    return !isClosed &&
        requestId == _requestId;
  }

  // --------------------------------------------------
  // Cubit lifecycle.
  // --------------------------------------------------

  @override
  Future<void> close() {
    _requestId++;

    _lastInput = null;

    return super.close();
  }
}
