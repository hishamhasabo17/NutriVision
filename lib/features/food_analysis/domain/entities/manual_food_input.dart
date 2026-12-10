import 'package:nutrivision/features/food_analysis/domain/entities/serving_size_policy.dart';
import 'package:nutrivision/features/food_analysis/domain/entities/food_item_entity.dart';

enum ManualFoodValidationError {
  invalidName,
  invalidServingAmount,
  invalidCalories,
  invalidProtein,
  invalidCarbs,
  invalidFat,
  invalidFiber,
  invalidSugar,
  invalidNormalizedNutrition,
}

class ManualFoodInput {
  final String name;

  final String category;

  final double servingAmount;

  final ServingUnit servingUnit;

  // Nutrition values per entered serving.

  final double calories;

  final double protein;

  final double carbs;

  final double fat;

  final double? fiber;

  final double? sugar;

  const ManualFoodInput({
    required this.name,
    this.category = 'Other',
    required this.servingAmount,
    this.servingUnit = ServingUnit.grams,
    required this.calories,
    required this.protein,
    required this.carbs,
    required this.fat,
    this.fiber,
    this.sugar,
  });

  // --------------------------------------------------
  // Validation.
  // --------------------------------------------------

  static bool _isValidNutrient(double value) {
    return value.isFinite && value >= 0;
  }

  List<ManualFoodValidationError> validate() {
    final errors = <ManualFoodValidationError>[];

    final normalizedName = name.trim();

    if (normalizedName.isEmpty ||
        normalizedName.length > 120) {
      errors.add(
        ManualFoodValidationError.invalidName,
      );
    }

    if (!ServingSizePolicy.isValidManualServing(
      servingAmount,
    )) {
      errors.add(
        ManualFoodValidationError.invalidServingAmount,
      );
    }

    if (!_isValidNutrient(calories)) {
      errors.add(
        ManualFoodValidationError.invalidCalories,
      );
    }

    if (!_isValidNutrient(protein)) {
      errors.add(
        ManualFoodValidationError.invalidProtein,
      );
    }

    if (!_isValidNutrient(carbs)) {
      errors.add(
        ManualFoodValidationError.invalidCarbs,
      );
    }

    if (!_isValidNutrient(fat)) {
      errors.add(
        ManualFoodValidationError.invalidFat,
      );
    }

    if (fiber != null &&
        !_isValidNutrient(fiber!)) {
      errors.add(
        ManualFoodValidationError.invalidFiber,
      );
    }

    if (sugar != null &&
        !_isValidNutrient(sugar!)) {
      errors.add(
        ManualFoodValidationError.invalidSugar,
      );
    }

    // Ensure nutrition can be normalized safely.

    if (errors.isEmpty) {
      final nutrients = <double>[
        calories,
        protein,
        carbs,
        fat,
        ?fiber,
        ?sugar,
      ];

      final hasInvalidNormalizedValue =
      nutrients.any((value) {
        final normalized = _per100(value);

        return !_isValidNutrient(normalized);
      });

      if (hasInvalidNormalizedValue) {
        errors.add(
          ManualFoodValidationError
              .invalidNormalizedNutrition,
        );
      }
    }

    return List<ManualFoodValidationError>
        .unmodifiable(errors);
  }

  bool get isValid => validate().isEmpty;

  // --------------------------------------------------
  // Nutrition normalization.
  // --------------------------------------------------

  double _per100(double value) {
    return (value / servingAmount) * 100;
  }

  String get servingUnitSymbol {
    return servingUnit == ServingUnit.milliliters
        ? 'ml'
        : 'g';
  }

  String get _formattedServingAmount {
    if (servingAmount == servingAmount.truncateToDouble()) {
      return servingAmount.toStringAsFixed(0);
    }

    return servingAmount.toString();
  }

  // --------------------------------------------------
  // Convert manual input into the existing food entity.
  // --------------------------------------------------

  FoodItemEntity toEntity({
    required String id,
  }) {
    final errors = validate();

    if (errors.isNotEmpty) {
      throw ArgumentError(
        'Invalid manual food input: '
            '${errors.map((error) => error.name).join(', ')}',
      );
    }

    final normalizedId = id.trim();

    if (!normalizedId.startsWith('manual_') ||
        normalizedId.length <= 'manual_'.length) {
      throw ArgumentError(
        'Manual food ID must start with manual_.',
      );
    }

    final normalizedCategory = category.trim();

    return FoodItemEntity(
      id: normalizedId,

      name: name.trim(),

      preparation: '',

      emoji: servingUnit == ServingUnit.milliliters
          ? '🥤'
          : '🍽️',

      category: normalizedCategory.isEmpty
          ? 'Other'
          : normalizedCategory,

      servingLabel:
      '$_formattedServingAmount $servingUnitSymbol',

      servingUnit: servingUnit,

      defaultServingGrams: servingAmount,

      detailServingGrams: servingAmount,

      caloriesPer100g: _per100(calories),

      proteinPer100g: _per100(protein),

      carbsPer100g: _per100(carbs),

      fatPer100g: _per100(fat),

      fiberPer100g:
      fiber == null ? null : _per100(fiber!),

      sugarPer100g:
      sugar == null ? null : _per100(sugar!),

      hasFiberData: fiber != null,

      hasSugarData: sugar != null,

      source: FoodSource.manual,

      externalId: null,

      imageUrl: null,

      barcode: null,
    );
  }
}

