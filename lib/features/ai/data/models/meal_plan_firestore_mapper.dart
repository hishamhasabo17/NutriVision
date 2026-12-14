import 'package:nutrivision/features/ai/data/models/meal_plan_model.dart';
import 'package:nutrivision/features/ai/domain/entities/meal_plan_entity.dart';

class MealPlanFirestoreMapper {
  MealPlanFirestoreMapper._();

  // ==========================================================
  // Serialize validated planned days for Firestore.
  // ==========================================================

  static List<Map<String, dynamic>> daysToFirestore(
      List<PlannedDay> days,
      ) {
    _validateDays(days);

    return [
      for (final day in days)
        <String, dynamic>{
          'dayNumber': day.dayNumber,

          'meals': [
            for (final meal in day.meals)
              <String, dynamic>{
                'type': meal.normalizedType,

                'foods': [
                  for (final food in meal.foods)
                    <String, dynamic>{
                      'name': food.name,

                      'grams': food.grams,

                      'calories': food.calories,

                      'proteinGrams':
                      food.proteinGrams,

                      'carbsGrams':
                      food.carbsGrams,

                      'fatGrams':
                      food.fatGrams,
                    },
                ],
              },
          ],
        },
    ];
  }

  // ==========================================================
  // Deserialize Firestore planned days.
  //
  // Reuse the strict JSON parser instead of maintaining
  // separate permissive parsing logic.
  // ==========================================================

  static List<PlannedDay> daysFromFirestore(
      Object? value,
      ) {
    if (value is! List || value.isEmpty) {
      throw const FormatException(
        'Missing or invalid Firestore meal plan days.',
      );
    }

    // This temporary plan is used exclusively for
    // parsing and validating the nested day structure.
    //
    // Its identity and date are never persisted.

    final parsed = MealPlanModel.fromJson({
      'id': 'firestore_mapping_validation',

      'title': 'Firestore mapping validation',

      'createdAt':
      '2000-01-01T00:00:00.000Z',

      'days': value,
    });

    _validateDays(parsed.days);

    return List<PlannedDay>.unmodifiable([
      for (final day in parsed.days)
        PlannedDay(
          dayNumber: day.dayNumber,

          meals: List<PlannedMeal>.unmodifiable([
            for (final meal in day.meals)
              PlannedMeal(
                type: meal.normalizedType,

                foods:
                List<PlannedFood>.unmodifiable(
                  meal.foods,
                ),
              ),
          ]),
        ),
    ]);
  }

  // ==========================================================
  // Validate the complete nested day structure.
  // ==========================================================

  static void _validateDays(
      List<PlannedDay> days,
      ) {
    if (days.isEmpty) {
      throw const FormatException(
        'A meal plan must contain at least one day.',
      );
    }

    for (var i = 0; i < days.length; i++) {
      final day = days[i];

      if (day.dayNumber != i + 1) {
        throw const FormatException(
          'Meal plan days must be sequential.',
        );
      }

      if (!day.isValid) {
        throw FormatException(
          'Invalid meal plan day: ${day.dayNumber}.',
        );
      }
    }
  }

  // ==========================================================
  // Compare canonical planned day snapshots.
  //
  // Used by idempotent persistence to determine whether
  // an existing plan contains exactly the same data.
  // ==========================================================

  static bool haveSameDays(
      List<PlannedDay> first,
      List<PlannedDay> second,
      ) {
    _validateDays(first);
    _validateDays(second);

    final firstPayload = daysToFirestore(first);

    final secondPayload = daysToFirestore(second);

    return _deepEquals(
      firstPayload,
      secondPayload,
    );
  }

  // ==========================================================
  // Compare an existing Firestore payload against
  // the expected validated planned days.
  // ==========================================================

  static bool matchesStoredDays(
      Object? storedDays,
      List<PlannedDay> expectedDays,
      ) {
    _validateDays(expectedDays);

    try {
      final existingDays = daysFromFirestore(
        storedDays,
      );

      return haveSameDays(
        existingDays,
        expectedDays,
      );
    } on FormatException {
      return false;
    }
  }

  // ==========================================================
  // Recursive structural comparison.
  //
  // Map key order does not affect equality.
  // List order remains significant.
  // ==========================================================

  static bool _deepEquals(
      Object? first,
      Object? second,
      ) {
    if (identical(first, second)) {
      return true;
    }

    if (first is List && second is List) {
      if (first.length != second.length) {
        return false;
      }

      for (var i = 0; i < first.length; i++) {
        if (!_deepEquals(
          first[i],
          second[i],
        )) {
          return false;
        }
      }

      return true;
    }

    if (first is Map && second is Map) {
      if (first.length != second.length) {
        return false;
      }

      for (final entry in first.entries) {
        if (!second.containsKey(entry.key)) {
          return false;
        }

        if (!_deepEquals(
          entry.value,
          second[entry.key],
        )) {
          return false;
        }
      }

      return true;
    }

    return first == second;
  }
}
