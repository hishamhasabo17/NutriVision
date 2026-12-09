
enum FoodSortBy {
  calories,
  protein,
  carbs,
  fat,
  relevance,
}

enum FoodSource {
  mock,
  usda,
  openFoodFacts,
  manual,
}

enum ServingUnit {
  grams,
  milliliters,
}

class FoodItemEntity {
  final String id;
  final String name;
  final String preparation;
  final String emoji;
  final String category;
  final String servingLabel;
  final String? dataType;
  final String? brandName;
  final String? brandOwner;
  final ServingUnit servingUnit;

  // Legacy field names retained for compatibility.
  // Values represent the product's serving unit.

  final double defaultServingGrams;
  final double detailServingGrams;

  final double caloriesPer100g;
  final double proteinPer100g;
  final double carbsPer100g;
  final double fatPer100g;
  final double fiberPer100g;
  final double sugarPer100g;

  final bool hasFiberData;
  final bool hasSugarData;

  final FoodSource source;
  final String? externalId;
  final String? imageUrl;
  final String? barcode;

  const FoodItemEntity({
    required this.id,
    required this.name,
    required this.preparation,
    required this.emoji,
    required this.category,
    required this.servingLabel,

    this.servingUnit = ServingUnit.grams,

    required this.defaultServingGrams,
    double? detailServingGrams,

    required this.caloriesPer100g,
    required this.proteinPer100g,
    required this.carbsPer100g,
    required this.fatPer100g,

    double? fiberPer100g,
    double? sugarPer100g,

    bool? hasFiberData,
    bool? hasSugarData,

    this.source = FoodSource.mock,
    this.externalId,
    this.imageUrl,
    this.barcode,
    this.dataType,
    this.brandName,
    this.brandOwner,
  }) : detailServingGrams =
      detailServingGrams ?? defaultServingGrams,
        fiberPer100g = fiberPer100g ?? 0,
        sugarPer100g = sugarPer100g ?? 0,
        hasFiberData =
            hasFiberData ?? (fiberPer100g != null),
        hasSugarData =
            hasSugarData ?? (sugarPer100g != null);

  String? get brand => brandName ?? brandOwner;

  bool get isBranded =>
      dataType?.trim().toLowerCase() == 'branded' ||
          (brandName?.trim().isNotEmpty ?? false) ||
          (brandOwner?.trim().isNotEmpty ?? false) ||
          (barcode?.trim().isNotEmpty ?? false);
  // Serving unit helpers.

  bool get isLiquid =>
      servingUnit == ServingUnit.milliliters;

  String get servingUnitSymbol =>
      isLiquid ? 'ml' : 'g';

  double get defaultServingAmount =>
      defaultServingGrams;

  double get detailServingAmount =>
      detailServingGrams;

  // Nutrition values are per 100 units:
  // 100 g for solids or 100 ml for liquids.

  double exactCaloriesForGrams(double grams) =>
      (caloriesPer100g * grams) / 100;

  double exactProteinForGrams(double grams) =>
      (proteinPer100g * grams) / 100;

  double exactCarbsForGrams(double grams) =>
      (carbsPer100g * grams) / 100;

  double exactFatForGrams(double grams) =>
      (fatPer100g * grams) / 100;

  double exactFiberForGrams(double grams) =>
      (fiberPer100g * grams) / 100;

  double exactSugarForGrams(double grams) =>
      (sugarPer100g * grams) / 100;

  int caloriesForGrams(double grams) =>
      exactCaloriesForGrams(grams).round();

  int proteinForGrams(double grams) =>
      exactProteinForGrams(grams).round();

  int carbsForGrams(double grams) =>
      exactCarbsForGrams(grams).round();

  int fatForGrams(double grams) =>
      exactFatForGrams(grams).round();

  int fiberForGrams(double grams) =>
      exactFiberForGrams(grams).round();

  int sugarForGrams(double grams) =>
      exactSugarForGrams(grams).round();

  int? availableFiberForGrams(double grams) =>
      hasFiberData ? fiberForGrams(grams) : null;

  int? availableSugarForGrams(double grams) =>
      hasSugarData ? sugarForGrams(grams) : null;

  int get defaultCalories =>
      caloriesForGrams(defaultServingGrams);

  int get defaultProtein =>
      proteinForGrams(defaultServingGrams);

  int get defaultCarbs =>
      carbsForGrams(defaultServingGrams);

  int get defaultFat =>
      fatForGrams(defaultServingGrams);
}
