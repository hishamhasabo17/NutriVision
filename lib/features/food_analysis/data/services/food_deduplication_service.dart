
import 'dart:convert';

import 'package:nutrivision/features/food_analysis/data/models/usda_food_model.dart';

class FoodDeduplicationService {
  const FoodDeduplicationService._();

  static List<UsdaFoodModel> deduplicate(
      List<UsdaFoodModel> foods,
      ) {
    final seenIds = <String>{};
    final seenContent = <String>{};

    final results = <UsdaFoodModel>[];

    for (final food in foods) {
      if (!seenIds.add(food.id)) {
        continue;
      }

      final key = _contentKey(food);

      if (key != null && !seenContent.add(key)) {
        continue;
      }

      results.add(food);
    }

    return results;
  }

  static String? _contentKey(
      UsdaFoodModel food,
      ) {
    final name = _normalizeName(food.name);

    if (name.isEmpty) {
      return null;
    }

    final dataType = _normalizeText(
      food.dataType ?? '',
    );

    final barcode = food.barcode?.trim() ?? '';

    final knownGenericType = {
      'foundation',
      'sr legacy',
      'survey (fndds)',
    }.contains(dataType);

    // Do not merge unknown or branded products
    // without sufficient identity information.
    if (food.isBranded && barcode.isEmpty) {
      return null;
    }

    if (!food.isBranded && !knownGenericType) {
      return null;
    }

    return jsonEncode([
      food.source.name,

      name,

      _normalizeText(food.preparation),

      _normalizeText(food.category),

      dataType,

      food.isBranded,

      _normalizeText(food.brandName ?? ''),

      _normalizeText(food.brandOwner ?? ''),

      barcode,

      food.servingUnit.name,

      food.defaultServingAmount,

      food.detailServingAmount,

      food.caloriesPer100g,

      food.proteinPer100g,

      food.carbsPer100g,

      food.fatPer100g,

      food.hasFiberData,

      if (food.hasFiberData)
        food.fiberPer100g,

      food.hasSugarData,

      if (food.hasSugarData)
        food.sugarPer100g,
    ]);
  }

  static String _normalizeName(
      String value,
      ) {
    var normalized = _normalizeText(value)
        .replaceAll(
      RegExp(r'[,;]'),
      ' ',
    )
        .replaceAll(
      RegExp(r'\s+'),
      ' ',
    )
        .trim();

    // Normalize only known singular/plural
    // equivalents. Avoid aggressive stemming.
    const equivalentWords = <String, String>{
      'bananas': 'banana',
      'apples': 'apple',
      'oranges': 'orange',
      'carrots': 'carrot',
      'potatoes': 'potato',
      'tomatoes': 'tomato',
      'eggs': 'egg',
      'mangoes': 'mango',
      'strawberries': 'strawberry',
      'blueberries': 'blueberry',
    };

    normalized = normalized
        .split(' ')
        .map(
          (word) => equivalentWords[word] ?? word,
    )
        .join(' ');

    return normalized;
  }

  static String _normalizeText(
      String value,
      ) {
    return value
        .trim()
        .toLowerCase()
        .replaceAll(
      RegExp(r'\s+'),
      ' ',
    );
  }
}
