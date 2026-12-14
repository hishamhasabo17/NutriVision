
import 'package:nutrivision/core/services/food_image_service.dart';
import 'package:nutrivision/features/food_analysis/data/models/food_item_model.dart';
import 'package:nutrivision/features/food_analysis/domain/entities/food_item_entity.dart';

class UsdaFoodModel extends FoodItemModel {


  const UsdaFoodModel({
    required super.id,
    required super.name,
    required super.preparation,
    required super.emoji,
    required super.category,
    required super.servingLabel,
    super.servingUnit,
    required super.defaultServingGrams,
    super.detailServingGrams,
    required super.caloriesPer100g,
    required super.proteinPer100g,
    required super.carbsPer100g,
    required super.fatPer100g,
    super.fiberPer100g,
    super.sugarPer100g,
    super.hasFiberData,
    super.hasSugarData,
    super.externalId,
    super.barcode,
    super.dataType,
    super.brandName,
    super.brandOwner,
  }) : super(source: FoodSource.usda);



  factory UsdaFoodModel.fromJson(
      Map<String, dynamic> json,
      ) {
    final fdcId = int.tryParse(
      json['fdcId']?.toString() ?? '',
    );

    final name = _readText(json['description']);

    if (fdcId == null || fdcId <= 0 || name == null) {
      throw const FormatException(
        'Invalid USDA food data.',
      );
    }

    final dataType = _readText(json['dataType']);
    final brandName = _readText(json['brandName']);
    final brandOwner = _readText(json['brandOwner']);

    final rawNutrients = json['foodNutrients'];

    final nutrients = rawNutrients is List
        ? rawNutrients
        : const <dynamic>[];

    final calories = _findEnergy(
      nutrients,
      dataType: dataType,
    );

    final protein = _findNutrient(
      nutrients,
      [1003],
      'g',
    );

    final carbs = _findNutrient(
      nutrients,
      [1005],
      'g',
    );

    final fat = _findNutrient(
      nutrients,
      [1004],
      'g',
    );

    if (calories == null ||
        protein == null ||
        carbs == null ||
        fat == null) {
      throw const FormatException(
        'Incomplete USDA nutrition data.',
      );
    }

    final fiber = _findNutrient(
      nutrients,
      [1079],
      'g',
    );

    final sugar = _findNutrient(
      nutrients,
      [2000, 1063],
      'g',
    );

    final servingUnit = _detectServingUnit(
      json,
      dataType,
    );

    return UsdaFoodModel(
      id: 'usda_$fdcId',
      externalId: fdcId.toString(),

      name: name,
      dataType: dataType,
      brandName: brandName,
      brandOwner: brandOwner,

      preparation: _detectPreparation(name),

      emoji: FoodImageService.emojiFor(name),
      category: FoodImageService.categoryFor(name),

      servingUnit: servingUnit,

      servingLabel:
      servingUnit == ServingUnit.milliliters
          ? '100 ml serving'
          : '100g serving',

      defaultServingGrams: 100,
      detailServingGrams: 100,

      caloriesPer100g: calories,
      proteinPer100g: protein,
      carbsPer100g: carbs,
      fatPer100g: fat,

      fiberPer100g: fiber,
      sugarPer100g: sugar,

      hasFiberData: fiber != null,
      hasSugarData: sugar != null,

      barcode: _readText(json['gtinUpc']),
    );
  }

  static double? _findEnergy(
      List<dynamic> nutrients, {
        String? dataType,
      }) {
    final isFoundation =
        dataType?.toLowerCase() == 'foundation';

    final energyIds = isFoundation
        ? <int>[2048, 2047, 1008]
        : <int>[1008, 2048, 2047];

    final calories = _findNutrient(
      nutrients,
      energyIds,
      'kcal',
    );

    if (calories != null) {
      return calories;
    }

    final kilojoules = _findNutrient(
      nutrients,
      [1062],
      'kj',
    );

    return kilojoules == null
        ? null
        : kilojoules / 4.184;
  }

  static double? _findNutrient(
      List<dynamic> nutrients,
      List<int> ids,
      String expectedUnit,
      ) {
    for (final id in ids) {
      for (final item in nutrients) {
        if (item is! Map) continue;

        final nested = item['nutrient'];

        final nutrientId = nested is Map
            ? nested['id'] ?? item['nutrientId']
            : item['nutrientId'];

        final rawUnit = nested is Map
            ? nested['unitName'] ?? item['unitName']
            : item['unitName'];

        if (int.tryParse('$nutrientId') != id) {
          continue;
        }

        final unit = rawUnit
            ?.toString()
            .trim()
            .toLowerCase();

        if (unit != expectedUnit.toLowerCase()) {
          continue;
        }

        final rawValue =
            item['amount'] ?? item['value'];

        final value = rawValue is num
            ? rawValue.toDouble()
            : double.tryParse('$rawValue');

        if (value != null &&
            value.isFinite &&
            value >= 0) {
          return value;
        }
      }
    }

    return null;
  }

  static ServingUnit _detectServingUnit(
      Map<String, dynamic> json,
      String? dataType,
      ) {
    final isBranded =
        dataType?.toLowerCase() == 'branded';

    if (!isBranded) {
      return ServingUnit.grams;
    }

    final unit = _readText(
      json['servingSizeUnit'],
    )?.toLowerCase();

    const volumeUnits = {
      'ml',
      'milliliter',
      'milliliters',
      'millilitre',
      'millilitres',
    };

    if (volumeUnits.contains(unit)) {
      return ServingUnit.milliliters;
    }

    return ServingUnit.grams;
  }

  static String _detectPreparation(String name) {
    final text = name.toLowerCase();

    bool matches(String pattern) {
      return RegExp(
        '\\b(?:$pattern)\\b',
        caseSensitive: false,
      ).hasMatch(text);
    }

    if (matches(r'freeze[\s-]+dried')) {
      return 'Freeze-dried';
    }

    if (matches('dehydrated')) return 'Dehydrated';
    if (matches('dried')) return 'Dried';
    if (matches('grilled')) return 'Grilled';
    if (matches('boiled')) return 'Boiled';
    if (matches('steamed')) return 'Steamed';
    if (matches('roasted')) return 'Roasted';
    if (matches('baked')) return 'Baked';
    if (matches('fried')) return 'Fried';
    if (matches('uncooked')) return 'Uncooked';
    if (matches('cooked')) return 'Cooked';
    if (matches('canned')) return 'Canned';
    if (matches('frozen')) return 'Frozen';
    if (matches('raw')) return 'Raw';
    if (matches('fresh')) return 'Fresh';

    return '';
  }

  static String? _readText(dynamic value) {
    if (value is! String && value is! num) {
      return null;
    }

    final text = value.toString().trim();

    return text.isEmpty ? null : text;
  }

  @override
  Map<String, dynamic> toJson() {
    return {
      ...super.toJson(),
      'dataType': dataType,
      'brandName': brandName,
      'brandOwner': brandOwner,
    };
  }
}
