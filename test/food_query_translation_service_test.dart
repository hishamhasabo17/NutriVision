
import 'package:flutter_test/flutter_test.dart';

import 'package:nutrivision/features/food_analysis/data/services/food_query_translation_service.dart';
import 'package:nutrivision/features/food_analysis/data/services/food_relevance_service.dart';
import 'package:nutrivision/features/food_analysis/domain/entities/food_item_entity.dart';

FoodItemEntity makeFood({
  required String name,
  String preparation = '',
  String category = 'Fruits',
  String? brandName,
  String dataType = 'SR Legacy',
  FoodSource source = FoodSource.usda,
}) {
  return FoodItemEntity(
    id: name,
    name: name,
    preparation: preparation,
    emoji: '🍽️',
    category: category,
    servingLabel: '100 g',
    defaultServingGrams: 100,
    caloriesPer100g: 89,
    proteinPer100g: 1.09,
    carbsPer100g: 22.84,
    fatPer100g: 0.33,
    source: source,
    dataType: dataType,
    brandName: brandName,
  );
}

void main() {
  group('FoodQueryTranslationService', () {
    final translations = <String, String>{
      'موز': 'banana',
      'موزة': 'banana',
      'تفاح': 'apple',
      'برتقال': 'orange',
      'مانجا': 'mango',
      'مانجه': 'mango',
      'فراخ': 'chicken',
      'دجاج': 'chicken',
      'رز': 'rice',
      'أرز': 'rice',
      'عيش': 'bread',
      'لبن': 'milk',
      'حليب': 'milk',
      'بيض': 'egg',
      'بطاطس': 'potato',
      'تونة': 'tuna',
      'شوفان': 'oatmeal',
      'لحمة': 'meat',
      'جمبري': 'shrimp',
      'طماطم': 'tomato',
      'موز مجفف': 'banana dried',
      'فراخ مشوية': 'chicken grilled',
      'صدور فراخ مشوية':
      'grilled chicken breast',
      'صدر دجاج مشوي':
      'grilled chicken breast',
      'رز أبيض': 'white rice',
      'أرز بني': 'brown rice',
      'بطاطس مقلية': 'french fries',
      'بيض مسلوق': 'boiled egg',
      'لبن خالي الدسم': 'skim milk',
      'حليب كامل الدسم': 'whole milk',
      'زبادي يوناني': 'greek yogurt',
      'جبنة قريش': 'cottage cheese',
      'فول سوداني': 'peanut',
      'زبدة فول سوداني': 'peanut butter',
      'زيت زيتون': 'olive oil',
      'عصير برتقال': 'orange juice',
      'تونة في الماء': 'tuna in water',
      'تونة في الزيت': 'tuna in oil',
      'عيش بلدي': 'baladi bread',
      'كشري': 'koshari',
      'طعمية': 'falafel',
      'شوربة عدس': 'lentil soup',
      'عين جمل': 'walnut',
      'الموز': 'banana',
      'التفاح': 'apple',
      'البيض المسلوق': 'boiled egg',
      '  مُــوز  ': 'banana',
      'أَرُزّ أبيض': 'white rice',
      'فراخ، مشوية': 'chicken grilled',
      'موز protein': 'banana protein',
      'موز ExampleBrand':
      'banana examplebrand',
    };

    for (final entry in translations.entries) {
      test(
        'translates "${entry.key}"',
            () {
          expect(
            FoodQueryTranslationService.translate(
              entry.key,
            ),
            entry.value,
          );
        },
      );
    }

    test('detects Arabic text', () {
      expect(
        FoodQueryTranslationService.containsArabic(
          'موز',
        ),
        isTrue,
      );

      expect(
        FoodQueryTranslationService.containsArabic(
          'banana',
        ),
        isFalse,
      );
    });

    test('preserves English-only query', () {
      expect(
        FoodQueryTranslationService.translate(
          '  Grilled Chicken Breast  ',
        ),
        'Grilled Chicken Breast',
      );
    });

    test('returns empty for empty input', () {
      expect(
        FoodQueryTranslationService.translate(''),
        isEmpty,
      );
    });

    test('returns empty for whitespace input', () {
      expect(
        FoodQueryTranslationService.translate(
          '   ',
        ),
        isEmpty,
      );
    });

    test('preserves unknown Arabic words', () {
      expect(
        FoodQueryTranslationService.translate(
          'موز براندغيرمعروف',
        ),
        'banana براندغيرمعروف',
      );
    });

    test('does not turn punctuation into empty search', () {
      expect(
        FoodQueryTranslationService.translate(
          'مجهول؟',
        ),
        isNotEmpty,
      );
    });
  });

  group(
    'Arabic query and relevance integration',
        () {
      final rawBanana = makeFood(
        name: 'Bananas, raw',
        preparation: 'Raw',
      );

      final driedBanana = makeFood(
        name: 'Bananas, dried',
        preparation: 'Dried',
      );

      final driedPeach = makeFood(
        name: 'Peaches, dried',
        preparation: 'Dried',
      );

      final bananaChips = makeFood(
        name: 'Banana chips',
      );

      final chicken = makeFood(
        name: 'Chicken breast, grilled',
        preparation: 'Grilled',
        category: 'Meat',
      );

      final foods = [
        driedPeach,
        driedBanana,
        bananaChips,
        rawBanana,
        chicken,
      ];

      test(
        'Arabic banana ranks fresh banana first',
            () {
          final query =
          FoodQueryTranslationService.translate(
            'موز',
          );

          final filtered =
          FoodRelevanceService.filter(
            foods,
            query: query,
          );

          final ranked =
          FoodRelevanceService.rank(
            filtered,
            query: query,
          );

          expect(ranked.first, rawBanana);
          expect(
            ranked,
            isNot(contains(driedPeach)),
          );
          expect(
            ranked,
            isNot(contains(chicken)),
          );
        },
      );

      test(
        'Arabic dried banana excludes raw banana',
            () {
          final query =
          FoodQueryTranslationService.translate(
            'موز مجفف',
          );

          final filtered =
          FoodRelevanceService.filter(
            foods,
            query: query,
          );

          expect(filtered, [driedBanana]);
        },
      );

      test(
        'Arabic dried banana excludes dried peach',
            () {
          final query =
          FoodQueryTranslationService.translate(
            'موز مجفف',
          );

          expect(
            FoodRelevanceService.matches(
              driedPeach,
              query: query,
            ),
            isFalse,
          );
        },
      );

      test(
        'Arabic chicken breast preserves preparation',
            () {
          final query =
          FoodQueryTranslationService.translate(
            'صدور فراخ مشوية',
          );

          final filtered =
          FoodRelevanceService.filter(
            foods,
            query: query,
          );

          expect(filtered, [chicken]);
        },
      );

      test(
        'Arabic fallback extracts main ingredient',
            () {
          final query =
          FoodQueryTranslationService.translate(
            'موز مجفف',
          );

          expect(
            FoodRelevanceService.fallbackQuery(
              query,
            ),
            'banana',
          );
        },
      );

      test(
        'Arabic chicken fallback preserves breast cut',
            () {
          final query =
          FoodQueryTranslationService.translate(
            'صدور فراخ مشوية',
          );

          expect(
            FoodRelevanceService.fallbackQuery(
              query,
            ),
            'chicken breast',
          );
        },
      );

      test(
        'Arabic and English queries match same foods',
            () {
          final arabicQuery =
          FoodQueryTranslationService.translate(
            'موز',
          );

          final arabicResults =
          FoodRelevanceService.filter(
            foods,
            query: arabicQuery,
          );

          final englishResults =
          FoodRelevanceService.filter(
            foods,
            query: 'banana',
          );

          expect(
            arabicResults,
            orderedEquals(englishResults),
          );
        },
      );

      test(
        'unknown Arabic word does not match all foods',
            () {
          final query =
          FoodQueryTranslationService.translate(
            'براندغيرمعروف',
          );

          final filtered =
          FoodRelevanceService.filter(
            foods,
            query: query,
          );

          expect(filtered, isEmpty);
        },
      );

      test(
        'translation does not change nutrition data',
            () {
          final query =
          FoodQueryTranslationService.translate(
            'موز',
          );

          final filtered =
          FoodRelevanceService.filter(
            foods,
            query: query,
          );

          final ranked =
          FoodRelevanceService.rank(
            filtered,
            query: query,
          );

          expect(
            ranked.first.caloriesPer100g,
            89,
          );
          expect(
            ranked.first.proteinPer100g,
            1.09,
          );
          expect(
            ranked.first.carbsPer100g,
            22.84,
          );
          expect(
            ranked.first.fatPer100g,
            0.33,
          );
        },
      );
    },
  );

  group('Expanded Arabic vocabulary', () {
    final translations = <String, String>{
      'موز ناشف': 'dried banana',
      'لبن بودرة': 'milk powder',
      'لبن منزوع الدسم': 'skim milk',
      'عيش توست': 'toast',
      'بطاطس مهروسة': 'mashed potato',
      'كبدة فراخ': 'chicken liver',
      'لحمة بقري مفرومة': 'ground beef',
      'سمك مشوي': 'grilled fish',
      'تونة معلبة': 'canned tuna',
      'هوت دوج': 'hot dog',
      'مياه معدنية': 'mineral water',
      'توت أزرق': 'blueberry',
      'مشروم': 'mushroom',
      'تين شوكي': 'prickly pear',
      'فرولة': 'strawberry',
    };

    for (final entry in translations.entries) {
      test(
        'supports expanded vocabulary "${entry.key}"',
            () {
          expect(
            FoodQueryTranslationService.translate(
              entry.key,
            ),
            entry.value,
          );
        },
      );
    }
  });

  group('Expanded relevance synonyms', () {
    test('matches prawn and shrimp synonyms', () {
      final food = makeFood(
        name: 'Prawns, cooked',
        category: 'Seafood',
      );

      expect(
        FoodRelevanceService.matches(
          food,
          query: 'shrimp',
        ),
        isTrue,
      );
    });

    test('matches singular and plural peanuts', () {
      final food = makeFood(
        name: 'Peanuts, roasted',
      );

      expect(
        FoodRelevanceService.matches(
          food,
          query: 'peanut',
        ),
        isTrue,
      );
    });

    test('matches yogurt spelling variants', () {
      final food = makeFood(
        name: 'Greek yoghurt',
        category: 'Dairy',
      );

      expect(
        FoodRelevanceService.matches(
          food,
          query: 'greek yogurt',
        ),
        isTrue,
      );
    });

    test('matches brand metadata on base entity', () {
      final food = makeFood(
        name: 'Banana drink',
        source: FoodSource.openFoodFacts,
        dataType: 'Branded',
        brandName: 'Example Brand',
      );

      expect(
        FoodRelevanceService.matches(
          food,
          query: 'example brand banana',
        ),
        isTrue,
      );
    });

    test('preserves distinction between raw and fresh', () {
      final food = makeFood(
        name: 'Fresh chicken, cooked',
        preparation: 'Cooked',
        category: 'Meat',
      );

      expect(
        FoodRelevanceService.matches(
          food,
          query: 'raw chicken',
        ),
        isFalse,
      );
    });
  });
}
