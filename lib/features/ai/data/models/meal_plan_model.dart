
import 'package:nutrivision/features/ai/domain/entities/meal_plan_entity.dart';

class MealPlanModel {
  // ==========================================================
  // Parse and validate a complete meal plan.
  // ==========================================================

  static MealPlanEntity fromJson(
      Map<String, dynamic> json,
      ) {
    final id = _requiredString(
      json['id'],
      'id',
    );

    final title = _requiredString(
      json['title'],
      'title',
    );

    final createdAt = _requiredDate(
      json['createdAt'],
      'createdAt',
    );

    final rawDays = _requiredList(
      json['days'],
      'days',
    );

    final days = <PlannedDay>[
      for (var i = 0; i < rawDays.length; i++)
        _dayFromJson(
          _requiredMap(
            rawDays[i],
            'days[$i]',
          ),
        ),
    ];

    final plan = MealPlanEntity(
      id: id,
      title: title,

      days: List<PlannedDay>.unmodifiable(
        days,
      ),

      createdAt: createdAt,
    );

    if (!plan.isValid) {
      throw const FormatException(
        'Invalid meal plan structure.',
      );
    }

    return plan;
  }

  // ==========================================================
  // Serialize a validated meal plan.
  // ==========================================================

  static Map<String, dynamic> toJson(
      MealPlanEntity plan,
      ) {
    if (!plan.isValid) {
      throw const FormatException(
        'Cannot serialize an invalid meal plan.',
      );
    }

    return {
      'id': plan.id,

      'title': plan.title,

      'createdAt':
      plan.createdAt.toIso8601String(),

      'days': [
        for (final day in plan.days)
          {
            'dayNumber': day.dayNumber,

            'meals': [
              for (final meal in day.meals)
                {
                  'type': meal.type,

                  'foods': [
                    for (final food in meal.foods)
                      {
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
      ],
    };
  }

  // ==========================================================
  // Create a validated immutable snapshot.
  // ==========================================================

  static MealPlanEntity snapshot(
      MealPlanEntity plan,
      ) {
    if (!plan.isValid) {
      throw const FormatException(
        'Cannot snapshot an invalid meal plan.',
      );
    }

    return MealPlanEntity(
      id: plan.id,

      title: plan.title,

      createdAt: plan.createdAt,

      days: List<PlannedDay>.unmodifiable([
        for (final day in plan.days)
          PlannedDay(
            dayNumber: day.dayNumber,

            meals: List<PlannedMeal>.unmodifiable([
              for (final meal in day.meals)
                PlannedMeal(
                  type: meal.type,

                  foods:
                  List<PlannedFood>.unmodifiable(
                    meal.foods,
                  ),
                ),
            ]),
          ),
      ]),
    );
  }

  // ==========================================================
  // Parse planned day.
  // ==========================================================

  static PlannedDay _dayFromJson(
      Map<String, dynamic> json,
      ) {
    final dayNumber = _requiredInt(
      json['dayNumber'],
      'dayNumber',
      minimum: 1,
    );

    final rawMeals = _requiredList(
      json['meals'],
      'meals',
    );

    final meals = <PlannedMeal>[
      for (var i = 0; i < rawMeals.length; i++)
        _mealFromJson(
          _requiredMap(
            rawMeals[i],
            'meals[$i]',
          ),
        ),
    ];

    final day = PlannedDay(
      dayNumber: dayNumber,

      meals: List<PlannedMeal>.unmodifiable(
        meals,
      ),
    );

    if (!day.isValid) {
      throw const FormatException(
        'Invalid planned day.',
      );
    }

    return day;
  }

  // ==========================================================
  // Parse planned meal.
  // ==========================================================

  static PlannedMeal _mealFromJson(
      Map<String, dynamic> json,
      ) {
    final type = _requiredString(
      json['type'],
      'type',
    );

    final rawFoods = _requiredList(
      json['foods'],
      'foods',
    );

    final foods = <PlannedFood>[
      for (var i = 0; i < rawFoods.length; i++)
        _foodFromJson(
          _requiredMap(
            rawFoods[i],
            'foods[$i]',
          ),
        ),
    ];

    final meal = PlannedMeal(
      type: type,

      foods: List<PlannedFood>.unmodifiable(
        foods,
      ),
    );

    if (!meal.isValid) {
      throw const FormatException(
        'Invalid planned meal.',
      );
    }

    return meal;
  }

  // ==========================================================
  // Parse planned food.
  // ==========================================================

  static PlannedFood _foodFromJson(
      Map<String, dynamic> json,
      ) {
    final food = PlannedFood(
      name: _requiredString(
        json['name'],
        'name',
      ),

      grams: _requiredDouble(
        json['grams'],
        'grams',
        strictlyPositive: true,
      ),

      calories: _requiredInt(
        json['calories'],
        'calories',
      ),

      proteinGrams: _requiredDouble(
        json['proteinGrams'],
        'proteinGrams',
      ),

      carbsGrams: _requiredDouble(
        json['carbsGrams'],
        'carbsGrams',
      ),

      fatGrams: _requiredDouble(
        json['fatGrams'],
        'fatGrams',
      ),
    );

    if (!food.isValid) {
      throw const FormatException(
        'Invalid planned food.',
      );
    }

    return food;
  }

  // ==========================================================
  // Strict string parsing.
  // ==========================================================

  static String _requiredString(
      Object? value,
      String field,
      ) {
    if (value is! String ||
        value.trim().isEmpty) {
      throw FormatException(
        'Missing or invalid field: $field',
      );
    }

    return value;
  }

  // ==========================================================
  // Strict list parsing.
  // ==========================================================

  static List<dynamic> _requiredList(
      Object? value,
      String field,
      ) {
    if (value is! List ||
        value.isEmpty) {
      throw FormatException(
        'Missing or invalid list: $field',
      );
    }

    return List<dynamic>.from(value);
  }

  // ==========================================================
  // Strict JSON object parsing.
  // ==========================================================

  static Map<String, dynamic> _requiredMap(
      Object? value,
      String field,
      ) {
    if (value is! Map) {
      throw FormatException(
        'Missing or invalid object: $field',
      );
    }

    final result = <String, dynamic>{};

    for (final entry in value.entries) {
      final key = entry.key;

      if (key is! String) {
        throw FormatException(
          'Invalid object key: $field',
        );
      }

      result[key] = entry.value;
    }

    return result;
  }

  // ==========================================================
  // Parse finite numeric values.
  // ==========================================================

  static num _requiredNumber(
      Object? value,
      String field,
      ) {
    final num? parsed = value is num
        ? value
        : value is String
        ? num.tryParse(value.trim())
        : null;

    if (parsed == null ||
        !parsed.isFinite) {
      throw FormatException(
        'Missing or invalid number: $field',
      );
    }

    return parsed;
  }

  // ==========================================================
  // Parse non-negative whole numbers.
  // ==========================================================

  static int _requiredInt(
      Object? value,
      String field, {
        int minimum = 0,
      }) {
    final parsed = _requiredNumber(
      value,
      field,
    );

    if (parsed < minimum ||
        parsed > 9007199254740991 ||
        parsed != parsed.truncate()) {
      throw FormatException(
        'Invalid integer field: $field',
      );
    }

    return parsed.toInt();
  }

  // ==========================================================
  // Parse finite non-negative decimal values.
  // ==========================================================

  static double _requiredDouble(
      Object? value,
      String field, {
        bool strictlyPositive = false,
      }) {
    final parsed = _requiredNumber(
      value,
      field,
    ).toDouble();

    if (!parsed.isFinite ||
        parsed < 0 ||
        (strictlyPositive && parsed <= 0)) {
      throw FormatException(
        'Invalid decimal field: $field',
      );
    }

    return parsed;
  }

  // ==========================================================
  // Strict creation date parsing.
  // ==========================================================

  static DateTime _requiredDate(
      Object? value,
      String field,
      ) {
    if (value is DateTime) {
      return value;
    }

    if (value is String) {
      final parsed = DateTime.tryParse(
        value.trim(),
      );

      if (parsed != null) {
        return parsed;
      }
    }

    throw FormatException(
      'Missing or invalid date: $field',
    );
  }
}
