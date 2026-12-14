
class FoodQueryTranslationService {
  const FoodQueryTranslationService._();

  static final _arabicPattern = RegExp(
    r'[\u0621-\u063A\u0641-\u064A\u0671-\u06D3]',
  );

  static const _phrases = <String, String>{
    // Poultry and meat.
    'صدور فراخ': 'chicken breast',
    'صدر فراخ': 'chicken breast',
    'صدور دجاج': 'chicken breast',
    'صدر دجاج': 'chicken breast',
    'صدور الدجاج': 'chicken breast',
    'صدور الفراخ': 'chicken breast',
    'صدور دجاج مشويه': 'grilled chicken breast',
    'صدور فراخ مشويه': 'grilled chicken breast',
    'صدر دجاج مشوي': 'grilled chicken breast',
    'صدر فراخ مشوي': 'grilled chicken breast',
    'وراك فراخ': 'chicken thigh',
    'ورك فراخ': 'chicken thigh',
    'افخاذ دجاج': 'chicken thigh',
    'فخذ دجاج': 'chicken thigh',
    'اجنحه دجاج': 'chicken wings',
    'اجنحه فراخ': 'chicken wings',
    'فراخ بانيه': 'breaded chicken',
    'دجاج بانيه': 'breaded chicken',
    'لحم بقري': 'beef',
    'لحمه بقري': 'beef',
    'لحم مفروم': 'ground meat',
    'لحمه مفرومه': 'ground meat',
    'لحم بقري مفروم': 'ground beef',
    'لحمه بقري مفرومه': 'ground beef',
    'لحم ضاني': 'lamb',
    'لحمه ضاني': 'lamb',
    'ديك رومي': 'turkey',
    'كبد فراخ': 'chicken liver',
    'كبده فراخ': 'chicken liver',
    'كبده بقري': 'beef liver',
    'هوت دوج': 'hot dog',

    // Fruits.
    'موز ناشف': 'dried banana',
    'توت ازرق': 'blueberry',
    'توت اسود': 'blackberry',
    'تين شوكي': 'prickly pear',

    // Grains and bread.
    'رز ابيض': 'white rice',
    'ارز ابيض': 'white rice',
    'رز بني': 'brown rice',
    'ارز بني': 'brown rice',
    'رز بسمتي': 'basmati rice',
    'ارز بسمتي': 'basmati rice',
    'رز مسلوق': 'boiled rice',
    'ارز مسلوق': 'boiled rice',
    'عيش بلدي': 'baladi bread',
    'عيش ابيض': 'white bread',
    'عيش اسمر': 'whole wheat bread',
    'عيش توست': 'toast',
    'عيش سن': 'bran bread',
    'خبز ابيض': 'white bread',
    'خبز اسمر': 'whole wheat bread',
    'خبز بلدي': 'baladi bread',
    'دقيق قمح': 'wheat flour',
    'مكرونه مسلوقه': 'boiled pasta',
    'شوفان مطبوخ': 'cooked oatmeal',

    // Vegetables.
    'بطاطس مقليه': 'french fries',
    'بطاطس مسلوقه': 'boiled potato',
    'بطاطس مهروسه': 'mashed potato',
    'بطاطا حلوه': 'sweet potato',
    'فلفل رومي': 'bell pepper',
    'فلفل اخضر': 'green pepper',
    'فاصوليا خضراء': 'green beans',
    'فول مدمس': 'cooked fava beans',
    'فول سوداني': 'peanut',

    // Dairy.
    'لبن كامل الدسم': 'whole milk',
    'حليب كامل الدسم': 'whole milk',
    'لبن خالي الدسم': 'skim milk',
    'حليب خالي الدسم': 'skim milk',
    'لبن قليل الدسم': 'low fat milk',
    'حليب قليل الدسم': 'low fat milk',
    'لبن منزوع الدسم': 'skim milk',
    'حليب منزوع الدسم': 'skim milk',
    'لبن نص دسم': 'reduced fat milk',
    'لبن بودره': 'milk powder',
    'حليب بودره': 'milk powder',
    'زبادي يوناني': 'greek yogurt',
    'جبنه قريش': 'cottage cheese',
    'جبنه شيدر': 'cheddar cheese',
    'جبنه موتزاريلا': 'mozzarella cheese',
    'جبنه فيتا': 'feta cheese',

    // Eggs.
    'بيض مسلوق': 'boiled egg',
    'بيض مقلي': 'fried egg',
    'بياض البيض': 'egg white',
    'صفار البيض': 'egg yolk',

    // Seafood.
    'تونه في الماء': 'tuna in water',
    'تونه في ميه': 'tuna in water',
    'تونه في الزيت': 'tuna in oil',
    'تونه معلبه': 'canned tuna',
    'سمك بلطي': 'tilapia',
    'سمك سلمون': 'salmon',
    'سمك مشوي': 'grilled fish',

    // Drinks.
    'عصير برتقال': 'orange juice',
    'عصير تفاح': 'apple juice',
    'عصير مانجو': 'mango juice',
    'عصير ليمون': 'lemon juice',
    'عصير جوافه': 'guava juice',
    'عصير فراوله': 'strawberry juice',
    'قهوه سوداء': 'black coffee',
    'شاي اخضر': 'green tea',
    'شاي اسود': 'black tea',
    'لبن رايب': 'fermented milk',
    'مياه غازيه': 'carbonated water',
    'مياه معدنيه': 'mineral water',
    'مشروب طاقه': 'energy drink',

    // Fats and sweets.
    'زيت زيتون': 'olive oil',
    'زيت عباد الشمس': 'sunflower oil',
    'زيت جوز الهند': 'coconut oil',
    'زيت ذره': 'corn oil',
    'زيت سمسم': 'sesame oil',
    'زبده فول سوداني': 'peanut butter',
    'جوز هند': 'coconut',
    'عين جمل': 'walnut',
    'عسل ابيض': 'honey',
    'عسل اسود': 'molasses',
    'شوكولاته دارك': 'dark chocolate',
    'شيكولاته دارك': 'dark chocolate',
    'شوكولاته بالحليب': 'milk chocolate',
    'شوكولاته بيضاء': 'white chocolate',
    'ايس كريم': 'ice cream',

    // Egyptian dishes.
    'كشري مصري': 'koshari',
    'سلطه خضراء': 'vegetable salad',
    'شوربه عدس': 'lentil soup',
    'شوربه فراخ': 'chicken soup',
    'شوربه دجاج': 'chicken soup',
    'شوربه خضار': 'vegetable soup',
    'ورق عنب': 'stuffed grape leaves',
  };

  static const _words = <String, String>{
    // Fruits.
    'موز': 'banana',
    'موزه': 'banana',
    'تفاح': 'apple',
    'تفاحه': 'apple',
    'برتقال': 'orange',
    'برتقاله': 'orange',
    'مانجو': 'mango',
    'مانجا': 'mango',
    'مانجه': 'mango',
    'فراوله': 'strawberry',
    'فروله': 'strawberry',
    'فريز': 'strawberry',
    'عنب': 'grape',
    'خوخ': 'peach',
    'كمثري': 'pear',
    'بطيخ': 'watermelon',
    'بطيخه': 'watermelon',
    'شمام': 'melon',
    'كنتالوب': 'cantaloupe',
    'اناناس': 'pineapple',
    'كيوي': 'kiwi',
    'جوافه': 'guava',
    'رمان': 'pomegranate',
    'تين': 'fig',
    'تمر': 'date',
    'بلح': 'date',
    'مشمش': 'apricot',
    'ليمون': 'lemon',
    'ليمونه': 'lemon',
    'يوسفي': 'mandarin',
    'افوكادو': 'avocado',
    'زبيب': 'raisin',
    'توت': 'berry',

    // Vegetables.
    'بطاطس': 'potato',
    'بطاطه': 'potato',
    'بطاطا': 'sweet potato',
    'طماطم': 'tomato',
    'بندوره': 'tomato',
    'خيار': 'cucumber',
    'جزر': 'carrot',
    'بصل': 'onion',
    'ثوم': 'garlic',
    'توم': 'garlic',
    'خس': 'lettuce',
    'كابوتشا': 'lettuce',
    'كابوتشي': 'lettuce',
    'جرجير': 'arugula',
    'سبانخ': 'spinach',
    'بروكلي': 'broccoli',
    'قرنبيط': 'cauliflower',
    'كرنب': 'cabbage',
    'ملفوف': 'cabbage',
    'كوسه': 'zucchini',
    'كوسا': 'zucchini',
    'باذنجان': 'eggplant',
    'بتنجان': 'eggplant',
    'باميه': 'okra',
    'بسله': 'peas',
    'بسيله': 'peas',
    'بازلاء': 'peas',
    'فاصوليا': 'beans',
    'ملوخيه': 'molokhia',
    'بنجر': 'beet',
    'فجل': 'radish',
    'بقدونس': 'parsley',
    'كرفس': 'celery',
    'فلفل': 'pepper',
    'ذره': 'corn',
    'دره': 'corn',
    'مشروم': 'mushroom',
    'فطر': 'mushroom',
    'قرع': 'pumpkin',

    // Meat and poultry.
    'دجاج': 'chicken',
    'فراخ': 'chicken',
    'فرخه': 'chicken',
    'فروج': 'chicken',
    'لحمه': 'meat',
    'لحم': 'meat',
    'بقري': 'beef',
    'بتلو': 'veal',
    'كبد': 'liver',
    'كبده': 'liver',
    'بط': 'duck',
    'ارنب': 'rabbit',
    'كفته': 'kofta',
    'برجر': 'burger',
    'هامبرجر': 'hamburger',
    'سجق': 'sausage',
    'سوسيس': 'sausage',
    'بسطرمه': 'pastrami',
    'لانشون': 'luncheon meat',
    'شاورما': 'shawarma',

    // Seafood.
    'سمك': 'fish',
    'تونه': 'tuna',
    'سلمون': 'salmon',
    'بلطي': 'tilapia',
    'جمبري': 'shrimp',
    'روبيان': 'shrimp',
    'سردين': 'sardine',
    'ماكريل': 'mackerel',
    'كاليماري': 'squid',

    // Grains and legumes.
    'رز': 'rice',
    'ارز': 'rice',
    'عيش': 'bread',
    'خبز': 'bread',
    'توست': 'toast',
    'شوفان': 'oatmeal',
    'مكرونه': 'pasta',
    'معكرونه': 'pasta',
    'مكروني': 'pasta',
    'اسباجتي': 'spaghetti',
    'برغل': 'bulgur',
    'كينوا': 'quinoa',
    'قمح': 'wheat',
    'دقيق': 'flour',
    'عدس': 'lentil',
    'فول': 'fava beans',
    'حمص': 'chickpea',
    'لوبيا': 'black eyed peas',
    'ترمس': 'lupin',
    'فريك': 'freekeh',
    'بقسماط': 'rusk',

    // Eggs and dairy.
    'بيض': 'egg',
    'بيضه': 'egg',
    'لبن': 'milk',
    'حليب': 'milk',
    'زبادي': 'yogurt',
    'روب': 'yogurt',
    'جبنه': 'cheese',
    'جبن': 'cheese',
    'قشطه': 'cream',
    'كريمه': 'cream',

    // Nuts and fats.
    'لوز': 'almond',
    'بندق': 'hazelnut',
    'كاجو': 'cashew',
    'فستق': 'pistachio',
    'سمسم': 'sesame',
    'طحينه': 'tahini',
    'زيت': 'oil',
    'زبده': 'butter',
    'سمن': 'ghee',
    'سمنه': 'ghee',
    'لب': 'seeds',

    // Drinks and sweets.
    'مياه': 'water',
    'ماء': 'water',
    'ميه': 'water',
    'عصير': 'juice',
    'شاي': 'tea',
    'قهوه': 'coffee',
    'نسكافيه': 'instant coffee',
    'كاكاو': 'cocoa',
    'سكر': 'sugar',
    'عسل': 'honey',
    'مربي': 'jam',
    'شوكولاته': 'chocolate',
    'شيكولاته': 'chocolate',
    'بسكويت': 'biscuit',
    'كوكيز': 'cookies',
    'كيك': 'cake',
    'كيكه': 'cake',
    'شيبسي': 'chips',
    'شيبس': 'chips',
    'بيتزا': 'pizza',

    // Sauces and seasonings.
    'دقه': 'dukkah',
    'مايونيز': 'mayonnaise',
    'كاتشب': 'ketchup',
    'مسترده': 'mustard',

    // Common dishes.
    'كشري': 'koshari',
    'فلافل': 'falafel',
    'طعميه': 'falafel',
    'سلطه': 'salad',
    'شوربه': 'soup',
    'شربه': 'soup',
    'ساندوتش': 'sandwich',
    'ساندويتش': 'sandwich',
    'محشي': 'stuffed vegetables',
    'بسبوسه': 'basbousa',
    'كنافه': 'kunafa',

    // Preparation.
    'مشوي': 'grilled',
    'مشويه': 'grilled',
    'مشويات': 'grilled',
    'مشويين': 'grilled',
    'مسلوق': 'boiled',
    'مسلوقه': 'boiled',
    'مسلوقين': 'boiled',
    'مقلي': 'fried',
    'مقليه': 'fried',
    'محمر': 'browned',
    'محمره': 'browned',
    'مجفف': 'dried',
    'مجففه': 'dried',
    'ناشف': 'dried',
    'ناشفه': 'dried',
    'طازج': 'fresh',
    'طازجه': 'fresh',
    'فريش': 'fresh',
    'ني': 'raw',
    'نيه': 'raw',
    'نيء': 'raw',
    'نييه': 'raw',
    'مطبوخ': 'cooked',
    'مطبوخه': 'cooked',
    'محمص': 'roasted',
    'محمصه': 'roasted',
    'مخبوز': 'baked',
    'مخبوزه': 'baked',
    'مجمد': 'frozen',
    'مجمده': 'frozen',
    'معلب': 'canned',
    'معلبه': 'canned',
    'مدخن': 'smoked',
    'مدخنه': 'smoked',
    'مهروس': 'mashed',
    'مهروسه': 'mashed',
    'مفروم': 'ground',
    'مفرومه': 'ground',
    'بودره': 'powder',

    // Descriptions.
    'ابيض': 'white',
    'اسمر': 'brown',
    'بني': 'brown',
    'اسود': 'black',
    'احمر': 'red',
    'اخضر': 'green',
    'حلو': 'sweet',
    'حلوه': 'sweet',
    'كامل': 'whole',
    'بروتين': 'protein',
    'لايت': 'light',
    'دايت': 'diet',
    'زيرو': 'zero',
    'بدون': 'without',
    'مع': 'with',
    'في': 'in',
  };

  static bool containsArabic(String value) {
    return _arabicPattern.hasMatch(value);
  }

  static String normalizeArabic(String value) {
    return value
        .toLowerCase()
        .replaceAll(
      RegExp(
        r'[\u0610-\u061A\u064B-\u065F\u0670\u06D6-\u06ED]',
      ),
      '',
    )
        .replaceAll('ـ', '')
        .replaceAll(RegExp(r'[أإآٱ]'), 'ا')
        .replaceAll('ى', 'ي')
        .replaceAll('ة', 'ه')
        .replaceAll('ؤ', 'و')
        .replaceAll('ئ', 'ي')
        .replaceAll(
      RegExp(r'[,،;؛!?؟()/\-]'),
      ' ',
    )
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
  }

  static String? _translateWord(String word) {
    final direct = _words[word];

    if (direct != null) {
      return direct;
    }

    if (word.startsWith('ال') &&
        word.length > 3) {
      return _words[word.substring(2)];
    }

    return null;
  }

  static String? _translatePhrase(
      List<String> tokens,
      ) {
    final phrase = tokens.join(' ');

    final direct =
        _phrases[phrase] ?? _words[phrase];

    if (direct != null) {
      return direct;
    }

    final withoutArticles =
    tokens.map((token) {
      if (token.startsWith('ال') &&
          token.length > 3) {
        return token.substring(2);
      }

      return token;
    }).join(' ');

    return _phrases[withoutArticles] ??
        _words[withoutArticles];
  }

  static String translate(String query) {
    final trimmed = query.trim();

    if (trimmed.isEmpty) {
      return '';
    }

    // Preserve English-only queries.
    if (!containsArabic(trimmed)) {
      return trimmed;
    }

    final normalized = normalizeArabic(
      trimmed,
    );

    // Never convert a non-empty query into
    // an empty featured-foods request.
    if (normalized.isEmpty) {
      return trimmed;
    }

    final tokens = normalized.split(' ');

    final translated = <String>[];

    var index = 0;

    while (index < tokens.length) {
      var matchedPhrase = false;

      // Longer phrases take priority.
      for (var length = 4;
      length >= 2;
      length--) {
        if (index + length > tokens.length) {
          continue;
        }

        final phrase = _translatePhrase(
          tokens.sublist(
            index,
            index + length,
          ),
        );

        if (phrase != null) {
          translated.add(phrase);

          index += length;

          matchedPhrase = true;

          break;
        }
      }

      if (matchedPhrase) {
        continue;
      }

      final token = tokens[index];

      // Preserve unknown words.
      translated.add(
        _translateWord(token) ?? token,
      );

      index++;
    }

    return translated
        .join(' ')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
  }
}
