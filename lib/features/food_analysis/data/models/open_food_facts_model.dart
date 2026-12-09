
import 'package:nutrivision/core/services/food_image_service.dart';
import 'package:nutrivision/features/food_analysis/data/models/food_item_model.dart';
import 'package:nutrivision/features/food_analysis/domain/entities/food_item_entity.dart';

class OpenFoodFactsModel extends FoodItemModel {



  const OpenFoodFactsModel({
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
    super.imageUrl,
    super.barcode,
    String? brand,
  }) : super(
    source: FoodSource.openFoodFacts,
    brandName: brand,
  );


  factory OpenFoodFactsModel.fromJson(
      Map<String, dynamic> json,
      ) {
    final barcode = _readText(json['code']);

    final name =
        _readText(json['product_name']) ??
            _readText(json['product_name_en']) ??
            _readText(json['product_name_ar']);

    final brand = _readText(json['brands']);

    if (barcode == null || name == null) {
      throw const FormatException(
        'Invalid Open Food Facts product data.',
      );
    }

    final servingUnit = _detectServingUnit(json);

    final isLiquid =
        servingUnit == ServingUnit.milliliters;

    final rawNutriments = json['nutriments'];

    if (rawNutriments is! Map) {
      throw const FormatException(
        'Missing product nutrition data.',
      );
    }

    final nutriments = Map<String, dynamic>.from(
      rawNutriments,
    );

    final energyKj =
        _readNumber(nutriments['energy-kj_100g']) ??
            _readNumber(nutriments['energy_100g']);

    final calories =
        _readNumber(nutriments['energy-kcal_100g']) ??
            (energyKj == null ? null : energyKj / 4.184);

    final protein = _readNumber(
      nutriments['proteins_100g'],
    );

    final carbs = _readNumber(
      nutriments['carbohydrates_100g'],
    );

    final fat = _readNumber(
      nutriments['fat_100g'],
    );

    if (calories == null ||
        protein == null ||
        carbs == null ||
        fat == null) {
      throw const FormatException(
        'Incomplete product nutrition data.',
      );
    }

    final fiber = _readNumber(
      nutriments['fiber_100g'],
    );

    final sugar = _readNumber(
      nutriments['sugars_100g'],
    );

    final imageUrl =
        _readImageUrl(json['image_front_url']) ??
            _readImageUrl(json['image_url']) ??
            _readImageUrl(json['image_front_small_url']);

    return OpenFoodFactsModel(
      id: 'off_$barcode',
      externalId: barcode,
      barcode: barcode,

      name: name,
      brand: brand,
      preparation: '',

      emoji: FoodImageService.emojiFor(name),
      category: FoodImageService.categoryFor(name),

      servingUnit: servingUnit,

      servingLabel: isLiquid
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

      imageUrl: imageUrl,
    );
  }

  // Detect mass or volume using structured units
  // and explicit quantity descriptions.

  static ServingUnit _detectServingUnit(
      Map<String, dynamic> json,
      ) {
    final units = <ServingUnit>{
      for (final value in [
        _readUnit(json['product_quantity_unit']),
        _readUnit(json['serving_quantity_unit']),
        _readUnitFromText(json['quantity']),
        _readUnitFromText(json['serving_size']),
      ])
        ?value,
    };

    if (units.length > 1) {
      throw const FormatException(
        'Conflicting product serving units.',
      );
    }

    if (units.isNotEmpty) {
      return units.first;
    }

    // Preserve the legacy gram-based behavior
    // when no recognizable unit is available.
    return ServingUnit.grams;
  }

  static ServingUnit? _readUnit(dynamic value) {
    final unit = _readText(value)
        ?.toLowerCase()
        .replaceAll(RegExp(r'\s+'), ' ');

    const massUnits = {
      'g',
      'kg',
      'mg',
      'gram',
      'grams',
      'kilogram',
      'kilograms',
      'oz',
      'lb',
      'جم',
      'جرام',
      'غ',
      'كجم',
    };

    const volumeUnits = {
      'ml',
      'cl',
      'dl',
      'l',
      'liter',
      'liters',
      'litre',
      'litres',
      'milliliter',
      'milliliters',
      'millilitre',
      'millilitres',
      'fl oz',
      'مل',
      'ملل',
      'لتر',
      'ملليلتر',
    };

    if (massUnits.contains(unit)) {
      return ServingUnit.grams;
    }

    if (volumeUnits.contains(unit)) {
      return ServingUnit.milliliters;
    }

    return null;
  }


  static ServingUnit? _readUnitFromText(
      dynamic value,
      ) {
    final rawText = _readText(value)?.toLowerCase();

    if (rawText == null) return null;

    final text = rawText
        .replaceAll('٫', '.')
        .replaceAll('٠', '0')
        .replaceAll('١', '1')
        .replaceAll('٢', '2')
        .replaceAll('٣', '3')
        .replaceAll('٤', '4')
        .replaceAll('٥', '5')
        .replaceAll('٦', '6')
        .replaceAll('٧', '7')
        .replaceAll('٨', '8')
        .replaceAll('٩', '9')
        .replaceAllMapped(
      RegExp(r'fl\.?\s*oz\.?'),
          (_) => 'fl oz',
    );

    final volumePattern = RegExp(
      r'\d+(?:[.,]\d+)?\s*'
      r'(?:'
      r'milliliters?|millilitres?|'
      r'liters?|litres?|'
      r'fl\s*oz|ml|cl|dl|l'
      r')'
      r'(?![a-z])',
      caseSensitive: false,
    );

    final massPattern = RegExp(
      r'\d+(?:[.,]\d+)?\s*'
      r'(?:'
      r'kilograms?|milligrams?|grams?|'
      r'kg|mg|g|lb|oz'
      r')'
      r'(?![a-z])',
      caseSensitive: false,
    );

    final arabicVolumePattern = RegExp(
      r'\d+(?:[.,]\d+)?\s*'
      r'(?:ملليلتر|مليلتر|ملل|مل|لتر)',
    );

    final arabicMassPattern = RegExp(
      r'\d+(?:[.,]\d+)?\s*'
      r'(?:كيلوجرام|كجم|جرام|جم|غ)',
    );

    final hasVolume =
        volumePattern.hasMatch(text) ||
            arabicVolumePattern.hasMatch(text);

    final hasMass =
        massPattern.hasMatch(text) ||
            arabicMassPattern.hasMatch(text);

    if (hasVolume && hasMass) {
      throw const FormatException(
        'Ambiguous product quantity units.',
      );
    }

    if (hasVolume) {
      return ServingUnit.milliliters;
    }

    if (hasMass) {
      return ServingUnit.grams;
    }

    return null;
  }


  static String? _readText(dynamic value) {
    if (value is! String && value is! num) {
      return null;
    }

    final text = value.toString().trim();

    return text.isEmpty ? null : text;
  }

  static double? _readNumber(dynamic value) {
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

  static String? _readImageUrl(dynamic value) {
    final text = _readText(value);

    if (text == null) return null;

    final uri = Uri.tryParse(text);

    if (uri == null ||
        uri.scheme != 'https' ||
        uri.host.isEmpty) {
      return null;
    }

    return text;
  }

  @override
  Map<String, dynamic> toJson() {
    return {
      ...super.toJson(),
      'brand': brand,
    };
  }
}
