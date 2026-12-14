
import 'package:nutrivision/features/food_analysis/domain/entities/food_item_entity.dart';

class FoodItemModel extends FoodItemEntity {
  const FoodItemModel({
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
    super.source,
    super.externalId,
    super.imageUrl,
    super.barcode,
    super.dataType,
    super.brandName,
    super.brandOwner,
  });

  factory FoodItemModel.fromJson(
      Map<String, dynamic> json,
      ) {
    final source = _parseSource(json['source']);

    final fiber = _readOptionalNutrient(
      json['fiberPer100g'],
    );

    final sugar = _readOptionalNutrient(
      json['sugarPer100g'],
    );

    return FoodItemModel(
      id: json['id'] as String,
      name: json['name'] as String,
      preparation: json['preparation'] as String,
      emoji: json['emoji'] as String,
      category: json['category'] as String,
      servingLabel: json['servingLabel'] as String,

      servingUnit: _parseServingUnit(
        json['servingUnit'],
      ),

      defaultServingGrams:
      (json['defaultServingGrams'] as num)
          .toDouble(),

      detailServingGrams:
      (json['detailServingGrams'] as num?)
          ?.toDouble(),

      caloriesPer100g:
      (json['caloriesPer100g'] as num)
          .toDouble(),

      proteinPer100g:
      (json['proteinPer100g'] as num)
          .toDouble(),

      carbsPer100g:
      (json['carbsPer100g'] as num)
          .toDouble(),

      fatPer100g:
      (json['fatPer100g'] as num)
          .toDouble(),

      fiberPer100g: fiber,
      sugarPer100g: sugar,

      hasFiberData: _readAvailability(
        json['hasFiberData'],
        fiber,
        source,
      ),

      hasSugarData: _readAvailability(
        json['hasSugarData'],
        sugar,
        source,
      ),

      source: source,
      externalId: json['externalId'] as String?,
      imageUrl: json['imageUrl'] as String?,
      barcode: json['barcode'] as String?,

      dataType: _readOptionalText(
        json['dataType'],
      ),

      brandName: _readOptionalText(
        json['brandName'],
      ) ??
          _readOptionalText(json['brand']),

      brandOwner: _readOptionalText(
        json['brandOwner'],
      ),
    );
  }

  factory FoodItemModel.fromEntity(
      FoodItemEntity entity,
      ) {
    return FoodItemModel(
      id: entity.id,
      name: entity.name,
      preparation: entity.preparation,
      emoji: entity.emoji,
      category: entity.category,
      servingLabel: entity.servingLabel,

      servingUnit: entity.servingUnit,

      defaultServingGrams:
      entity.defaultServingGrams,

      detailServingGrams:
      entity.detailServingGrams,

      caloriesPer100g: entity.caloriesPer100g,
      proteinPer100g: entity.proteinPer100g,
      carbsPer100g: entity.carbsPer100g,
      fatPer100g: entity.fatPer100g,

      fiberPer100g: entity.fiberPer100g,
      sugarPer100g: entity.sugarPer100g,

      hasFiberData: entity.hasFiberData,
      hasSugarData: entity.hasSugarData,

      source: entity.source,
      externalId: entity.externalId,
      imageUrl: entity.imageUrl,
      barcode: entity.barcode,

      dataType: entity.dataType,
      brandName: entity.brandName,
      brandOwner: entity.brandOwner,
    );
  }

  static String? _readOptionalText(
      dynamic value,
      ) {
    if (value is! String) {
      return null;
    }

    final text = value.trim();

    return text.isEmpty ? null : text;
  }

  static ServingUnit _parseServingUnit(
      dynamic value,
      ) {
    if (value == null) {
      return ServingUnit.grams;
    }

    return ServingUnit.values.firstWhere(
          (unit) => unit.name == value,
      orElse: () => throw FormatException(
        'Unsupported serving unit: $value',
      ),
    );
  }

  static double? _readOptionalNutrient(
      dynamic value,
      ) {
    final number = value is num
        ? value.toDouble()
        : double.tryParse(
      value?.toString() ?? '',
    );

    if (number == null ||
        !number.isFinite ||
        number < 0) {
      return null;
    }

    return number;
  }

  static bool _readAvailability(
      dynamic storedValue,
      double? nutrientValue,
      FoodSource source,
      ) {
    if (nutrientValue == null) {
      return false;
    }

    if (storedValue is bool) {
      return storedValue;
    }

    if (source == FoodSource.usda ||
        source == FoodSource.openFoodFacts) {
      return nutrientValue > 0;
    }

    return true;
  }

  static FoodSource _parseSource(
      dynamic value,
      ) {
    if (value == null) {
      return FoodSource.mock;
    }

    return FoodSource.values.firstWhere(
          (source) => source.name == value,
      orElse: () => throw FormatException(
        'Unsupported food source: $value',
      ),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'name': name,
      'preparation': preparation,
      'emoji': emoji,
      'category': category,
      'servingLabel': servingLabel,

      'servingUnit': servingUnit.name,

      'defaultServingGrams': defaultServingGrams,
      'detailServingGrams': detailServingGrams,

      'caloriesPer100g': caloriesPer100g,
      'proteinPer100g': proteinPer100g,
      'carbsPer100g': carbsPer100g,
      'fatPer100g': fatPer100g,

      'fiberPer100g': fiberPer100g,
      'sugarPer100g': sugarPer100g,

      'hasFiberData': hasFiberData,
      'hasSugarData': hasSugarData,

      'source': source.name,
      'externalId': externalId,
      'imageUrl': imageUrl,
      'barcode': barcode,

      if (dataType != null)
        'dataType': dataType,

      if (brandName != null)
        'brandName': brandName,

      if (brandOwner != null)
        'brandOwner': brandOwner,

      if (brand != null)
        'brand': brand,
    };
  }
}
