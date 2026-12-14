
import 'package:nutrivision/features/food_analysis/domain/entities/food_item_entity.dart';

class MealFoodItemEntity {
  final FoodItemEntity food;
  final double servingGrams;

  const MealFoodItemEntity({
    required this.food,
    required this.servingGrams,
  });

  // Serving unit helpers.

  ServingUnit get servingUnit => food.servingUnit;

  bool get isLiquid =>
      servingUnit == ServingUnit.milliliters;

  double get servingAmount => servingGrams;

  String get servingUnitSymbol =>
      food.servingUnitSymbol;

  double get weightGrams =>
      isLiquid ? 0 : servingAmount;

  double get volumeMl =>
      isLiquid ? servingAmount : 0;

  // Exact nutrition calculations.

  double get exactCalories =>
      food.exactCaloriesForGrams(servingGrams);

  double get exactProtein =>
      food.exactProteinForGrams(servingGrams);

  double get exactCarbs =>
      food.exactCarbsForGrams(servingGrams);

  double get exactFat =>
      food.exactFatForGrams(servingGrams);

  int get calories => exactCalories.round();

  int get proteinGrams => exactProtein.round();

  int get carbsGrams => exactCarbs.round();

  int get fatGrams => exactFat.round();

  MealFoodItemEntity copyWith({
    FoodItemEntity? food,
    double? servingGrams,
  }) {
    return MealFoodItemEntity(
      food: food ?? this.food,
      servingGrams:
      servingGrams ?? this.servingGrams,
    );
  }
}

class MealEntity {
  final String id;
  final String name;
  final String mealType;
  final String timeLabel;
  final String emoji;
  final List<int>? photoBytes;
  final List<MealFoodItemEntity> items;

  final DateTime? loggedAt;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  const MealEntity({
    required this.id,
    required this.name,
    required this.mealType,
    required this.timeLabel,
    required this.emoji,
    required this.items,
    this.photoBytes,
    this.loggedAt,
    this.createdAt,
    this.updatedAt,
  });

  // Nutrition totals.

  double get exactTotalCalories =>
      items.fold<double>(
        0,
            (sum, item) => sum + item.exactCalories,
      );

  double get exactTotalProtein =>
      items.fold<double>(
        0,
            (sum, item) => sum + item.exactProtein,
      );

  double get exactTotalCarbs =>
      items.fold<double>(
        0,
            (sum, item) => sum + item.exactCarbs,
      );

  double get exactTotalFat =>
      items.fold<double>(
        0,
            (sum, item) => sum + item.exactFat,
      );

  int get totalCalories =>
      exactTotalCalories.round();

  int get totalProtein =>
      exactTotalProtein.round();

  int get totalCarbs =>
      exactTotalCarbs.round();

  int get totalFat =>
      exactTotalFat.round();

  // Keep mass and volume separate.

  double get totalServingGrams =>
      items.fold<double>(
        0,
            (sum, item) => sum + item.weightGrams,
      );

  double get totalServingMl =>
      items.fold<double>(
        0,
            (sum, item) => sum + item.volumeMl,
      );

  bool get hasLiquids =>
      items.any((item) => item.isLiquid);

  bool get hasSolids =>
      items.any((item) => !item.isLiquid);

  MealEntity copyWith({
    String? id,
    String? name,
    String? mealType,
    String? timeLabel,
    String? emoji,
    List<MealFoodItemEntity>? items,
    DateTime? loggedAt,
    DateTime? createdAt,
    DateTime? updatedAt,
    List<int>? photoBytes,
  }) {
    return MealEntity(
      id: id ?? this.id,
      name: name ?? this.name,
      mealType: mealType ?? this.mealType,
      timeLabel: timeLabel ?? this.timeLabel,
      emoji: emoji ?? this.emoji,
      items: items ?? this.items,
      loggedAt: loggedAt ?? this.loggedAt,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      photoBytes: photoBytes ?? this.photoBytes,
    );
  }
}
