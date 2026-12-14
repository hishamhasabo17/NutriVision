
import 'package:nutrivision/features/food_analysis/domain/entities/food_item_entity.dart';

class FoodRelevanceService {
  const FoodRelevanceService._();

  static const _freshWords = {
    'raw',
    'fresh',
  };

  static const _processingWords = {
    'dried',
    'dehydrated',
    'freeze',
    'fried',
    'chips',
    'juice',
    'cake',
    'cereal',
    'bread',
    'candy',
    'sweetened',
    'flavored',
    'flavoured',
    'powder',
    'syrup',
    'dessert',
    'snack',
    'concentrate',
    'canned',
    'frozen',
    'cooked',
    'roasted',
    'grilled',
    'boiled',
    'steamed',
    'baked',
    'uncooked',
    'smoothie',
    'pudding',
    'cookies',
    'crackers',
    'puree',
    'smoked',
    'mashed',
    'ground',
    'breaded',
    'fermented',
    'pickled',
    'toasted',
    'browned',
  };

  static const _ignoredWords = {
    'a',
    'an',
    'the',
    'of',
    'with',
    'and',
  };

  static const _equivalentWords =
  <String, String>{
    'bananas': 'banana',
    'apples': 'apple',
    'oranges': 'orange',
    'carrots': 'carrot',
    'potatoes': 'potato',
    'tomatoes': 'tomato',
    'eggs': 'egg',
    'mangoes': 'mango',
    'mangos': 'mango',
    'strawberries': 'strawberry',
    'strawberrys': 'strawberry',
    'blueberries': 'blueberry',
    'blackberries': 'blackberry',
    'breasts': 'breast',
    'peaches': 'peach',
    'pears': 'pear',
    'grapes': 'grape',
    'vegetables': 'vegetable',
    'fruits': 'fruit',
    'snacks': 'snack',
    'dehydrated': 'dried',
    'flavoured': 'flavored',
    'peanuts': 'peanut',
    'almonds': 'almond',
    'walnuts': 'walnut',
    'beans': 'bean',
    'lentils': 'lentil',
    'chickpeas': 'chickpea',
    'raisins': 'raisin',
    'dates': 'date',
    'thighs': 'thigh',
    'wings': 'wing',
    'fillets': 'fillet',
    'mushrooms': 'mushroom',
    'cucumbers': 'cucumber',
    'onions': 'onion',
    'peppers': 'pepper',
    'shrimps': 'shrimp',
    'prawns': 'shrimp',
    'prawn': 'shrimp',
    'fries': 'fry',
    'yoghurt': 'yogurt',
    'nonfat': 'skim',
    'dehydration': 'dried',
  };

  static String normalize(String value) {
    final normalized = value
        .toLowerCase()
        .trim()
        .replaceAll(
      RegExp(r'[,;()/\-]'),
      ' ',
    )
        .replaceAll(
      RegExp(r'\s+'),
      ' ',
    )
        .trim();

    return normalized
        .split(' ')
        .map(
          (word) =>
      _equivalentWords[word] ?? word,
    )
        .join(' ');
  }

  static Set<String> _words(String value) {
    return normalize(value)
        .split(' ')
        .where(
          (word) =>
      word.isNotEmpty &&
          !_ignoredWords.contains(word),
    )
        .toSet();
  }

  static Set<String> _brandWords(
      FoodItemEntity food,
      ) {
    return _words(
      '${food.brandName ?? ''} '
          '${food.brandOwner ?? ''}',
    );
  }

  static Set<String> _searchableWords(
      FoodItemEntity food,
      ) {
    return {
      ..._words(food.name),
      ..._words(food.preparation),
      ..._brandWords(food),
    };
  }

  static bool matches(
      FoodItemEntity food, {
        required String query,
      }) {
    final queryWords = _words(query);

    if (queryWords.isEmpty) {
      return true;
    }

    final searchableWords =
    _searchableWords(food);

    return searchableWords.containsAll(
      queryWords,
    );
  }

  static List<FoodItemEntity> filter(
      List<FoodItemEntity> foods, {
        required String query,
      }) {
    return foods
        .where(
          (food) => matches(
        food,
        query: query,
      ),
    )
        .toList();
  }

  static List<FoodItemEntity> rank(
      List<FoodItemEntity> foods, {
        required String query,
      }) {
    final normalizedQuery = normalize(
      query,
    );

    if (normalizedQuery.isEmpty) {
      return List<FoodItemEntity>.from(
        foods,
      );
    }

    final scores = foods
        .map(
          (food) => _score(
        food,
        normalizedQuery,
      ),
    )
        .toList();

    final indices = List<int>.generate(
      foods.length,
          (index) => index,
    );

    indices.sort((a, b) {
      final comparison =
      scores[b].compareTo(scores[a]);

      if (comparison != 0) {
        return comparison;
      }

      // Preserve API order for equal scores.
      return a.compareTo(b);
    });

    return indices
        .map((index) => foods[index])
        .toList();
  }

  static int _score(
      FoodItemEntity food,
      String query,
      ) {
    final name = normalize(food.name);

    final queryWords = _words(query);

    final nameWords = _words(name);

    final preparationWords =
    _words(food.preparation);

    final brandWords = _brandWords(food);

    final searchableWords =
    _searchableWords(food);

    final matchedWords = queryWords
        .intersection(searchableWords)
        .length;

    final allWordsMatched =
    searchableWords.containsAll(
      queryWords,
    );

    var score = matchedWords * 200;

    if (!allWordsMatched) {
      score -= 2000;
    }

    if (name == query) {
      score += 350;
    } else if (allWordsMatched) {
      score += 250;
    }

    if (name.startsWith('$query ')) {
      score += 80;
    }

    if (name.contains(query)) {
      score += 40;
    }

    final extraWords =
    nameWords.difference(queryWords);

    score -= extraWords.length * 12;

    final requestedProcessing =
    queryWords.intersection(
      _processingWords,
    );

    final foodProcessing = {
      ...nameWords,
      ...preparationWords,
    }.intersection(_processingWords);

    final unexpectedProcessing =
    foodProcessing.difference(
      requestedProcessing,
    );

    score -= unexpectedProcessing.length * 180;

    if (requestedProcessing.isNotEmpty &&
        foodProcessing.containsAll(
          requestedProcessing,
        )) {
      score += 220;
    }

    final isBranded =
        food.isBranded ||
            food.source == FoodSource.openFoodFacts;

    final brandRequested =
        queryWords.intersection(
          brandWords,
        ).isNotEmpty;

    final explicitFresh = {
      ...nameWords,
      ...preparationWords,
    }.intersection(_freshWords).isNotEmpty;

    final freshRequested =
        queryWords.intersection(
          _freshWords,
        ).isNotEmpty;

    final isFreshFruit =
        food.category.toLowerCase() ==
            'fruits' &&
            explicitFresh &&
            foodProcessing.isEmpty &&
            !isBranded;

    // Prefer fresh fruit for plain fruit queries.
    if (allWordsMatched &&
        isFreshFruit &&
        requestedProcessing.isEmpty) {
      score += 650;
    }

    if (freshRequested && explicitFresh) {
      score += 180;
    }

    if (food.source == FoodSource.usda &&
        allWordsMatched) {
      if (isBranded) {
        if (brandRequested) {
          score += 180;
        } else {
          score -= 500;
        }
      } else {
        switch (
        food.dataType
            ?.trim()
            .toLowerCase()) {
          case 'foundation':
            score += 100;
            break;

          case 'sr legacy':
            score += 80;
            break;

          case 'survey (fndds)':
            score += 50;
            break;

          default:
            break;
        }
      }
    }

    return score;
  }

  static String fallbackQuery(String query) {
    final words = normalize(query)
        .split(' ')
        .where(
          (word) =>
      word.isNotEmpty &&
          !_ignoredWords.contains(word) &&
          !_processingWords.contains(word) &&
          !_freshWords.contains(word),
    )
        .toList();

    return words.join(' ');
  }
}
