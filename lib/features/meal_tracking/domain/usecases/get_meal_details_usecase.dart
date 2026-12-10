
import 'package:nutrivision/features/meal_tracking/domain/entities/meal_entity.dart';
import 'package:nutrivision/features/meal_tracking/domain/repositories/meal_repository.dart';

class GetMealDetailsUseCase {
  final MealRepository repository;

  const GetMealDetailsUseCase(
      this.repository,
      );

  // ==========================================================
  // Load meal details.
  // ==========================================================

  Future<MealEntity?> call(
      String mealId,
      ) async {
    if (mealId.trim().isEmpty) {
      return null;
    }

    final guard = repository is MealSessionGuard
        ? repository as MealSessionGuard
        : null;

    final session = guard?.captureSession();

    guard?.ensureSession(session);

    final meal =
    await repository.getMealById(mealId);

    guard?.ensureSession(session);

    if (meal == null ||
        meal.id != mealId) {
      return null;
    }

    return meal;
  }

  // ==========================================================
  // Watch live meal details.
  //
  // Preserve native stream cancellation and error handling.
  // ==========================================================

  Stream<MealEntity> watch(
      String mealId,
      ) {
    if (mealId.trim().isEmpty) {
      return Stream<MealEntity>.error(
        ArgumentError.value(
          mealId,
          'mealId',
          'Meal ID must not be empty.',
        ),
      );
    }

    try {
      final guard = repository is MealSessionGuard
          ? repository as MealSessionGuard
          : null;

      final session = guard?.captureSession();

      guard?.ensureSession(session);

      return repository.watchMeal(mealId).map(
            (meal) {
          guard?.ensureSession(session);

          if (meal.id != mealId) {
            throw StateError(
              'Unexpected meal identity.',
            );
          }

          return meal;
        },
      );
    } catch (error, stackTrace) {
      return Stream<MealEntity>.error(
        error,
        stackTrace,
      );
    }
  }
}
