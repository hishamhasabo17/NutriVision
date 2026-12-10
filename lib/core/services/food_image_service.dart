
import 'package:nutrivision/features/food_analysis/domain/entities/food_item_entity.dart';

class FoodImageService {
  const FoodImageService._();

  static const String _basePath = 'assets/images/foods';

  // --------------------------------------------------
  // Featured USDA food identities.
  // --------------------------------------------------

  static const Map<int, List<String>> _featuredNameParts = {
    171477: [
      'chicken',
      'breast',
      'meat only',
      'cooked',
      'roasted',
    ],
    173424: [
      'egg',
      'whole',
      'cooked',
      'hard boiled',
    ],
    171986: [
      'tuna',
      'light',
      'canned',
      'in water',
      'without salt',
      'drained',
    ],
    168878: [
      'rice',
      'white',
      'long grain',
      'cooked',
    ],
    173905: [
      'oats',
      'cooked with water',
      'without salt',
    ],
    173944: [
      'bananas',
      'raw',
    ],
    171688: [
      'apples',
      'raw',
      'with skin',
    ],
    170093: [
      'potatoes',
      'baked',
      'flesh and skin',
      'without salt',
    ],
    169967: [
      'broccoli',
      'cooked',
      'boiled',
      'drained',
      'without salt',
    ],
  };

  // Only use existing and compatible food assets.

  static const Map<int, String> _featuredAssets = {
    173424: '$_basePath/boiled_egg.webp',
    171986: '$_basePath/tuna.webp',
    168878: '$_basePath/white_rice.webp',
    173905: '$_basePath/oatmeal.webp',
    173944: '$_basePath/banana.webp',
    171688: '$_basePath/apple.webp',
  };

  static const Map<int, String> _featuredEmojis = {
    171477: '🍗',
    173424: '🍳',
    171986: '🐟',
    168878: '🍚',
    173905: '🥣',
    173944: '🍌',
    171688: '🍎',
    170093: '🥔',
    169967: '🥦',
  };

  static const Set<String> _supportedGenericTypes = {
    'foundation',
    'sr legacy',
    'survey (fndds)',
  };

  // --------------------------------------------------
  // Shared text matching.
  // --------------------------------------------------

  static bool matches(
      String name,
      String pattern,
      ) {
    return RegExp(
      '\\b(?:$pattern)\\b',
      caseSensitive: false,
    ).hasMatch(name);
  }

  static String _normalizeImageText(String value) {
    return value
        .toLowerCase()
        .replaceAll(
      RegExp(r'[^a-z0-9\s]'),
      ' ',
    )
        .replaceAll(
      RegExp(r'\s+'),
      ' ',
    )
        .trim();
  }

  // --------------------------------------------------
  // Validate featured food identity.
  // --------------------------------------------------

  static int? _featuredFoodId(
      FoodItemEntity food,
      ) {
    if (food.source != FoodSource.usda ||
        isCommercialFood(food) ||
        food.servingUnit != ServingUnit.grams) {
      return null;
    }

    final dataType =
    food.dataType?.trim().toLowerCase();

    if (!_supportedGenericTypes.contains(dataType)) {
      return null;
    }

    final externalId = food.externalId;

    if (externalId == null) {
      return null;
    }

    final fdcId = int.tryParse(externalId);

    if (fdcId == null || fdcId <= 0) {
      return null;
    }

    if (food.id != 'usda_$fdcId' ||
        externalId != fdcId.toString()) {
      return null;
    }

    final requiredParts =
    _featuredNameParts[fdcId];

    if (requiredParts == null) {
      return null;
    }

    final name = _normalizeImageText(
      food.name,
    );

    final preparation = _normalizeImageText(
      food.preparation,
    );

    final matchesName = requiredParts.every(
          (part) {
        final normalizedPart =
        _normalizeImageText(part);

        return ' $name '.contains(
          ' $normalizedPart ',
        );
      },
    );

    if (!matchesName) {
      return null;
    }

    if (!_hasCompatibleFeaturedPreparation(
      fdcId,
      name,
      preparation,
    )) {
      return null;
    }

    return fdcId;
  }

  static bool _hasCompatibleFeaturedPreparation(
      int fdcId,
      String name,
      String preparation,
      ) {
    final text = '$name $preparation'.trim();

    if (matches(
      text,
      'oil|oils|supplement|supplements|'
          'fried|sandwich|salad|'
          'freeze dried|dehydrated|uncooked',
    )) {
      return false;
    }

    switch (fdcId) {
    // Chicken breast, roasted.

      case 171477:
        return !matches(
          text,
          'raw|grilled|dried|boiled|steamed',
        ) &&
            {
              '',
              'cooked',
              'roasted',
            }.contains(preparation);

    // Whole hard-boiled egg.

      case 173424:
        return !matches(
          text,
          'raw|dried|scrambled|'
              'roasted|baked|poached',
        ) &&
            {
              '',
              'cooked',
              'boiled',
              'hard boiled',
            }.contains(preparation);

    // Tuna canned in water.

      case 171986:
        return !matches(
          text,
          'raw|smoked|dried|'
              'grilled|roasted|baked',
        ) &&
            {
              '',
              'canned',
              'drained',
              'cooked',
            }.contains(preparation);

    // Cooked white rice.

      case 168878:
        return !matches(
          text,
          'raw|dry|dried|'
              'roasted|baked',
        ) &&
            {
              '',
              'cooked',
              'boiled',
              'steamed',
            }.contains(preparation);

    // Plain cooked oats.

      case 173905:
        return !matches(
          text,
          'raw|dry|dried|milk|'
              'cookie|cookies|bread|'
              'roasted|baked',
        ) &&
            {
              '',
              'cooked',
              'boiled',
            }.contains(preparation);

    // Raw bananas and apples.

      case 173944:
      case 171688:
        return !matches(
          text,
          'dried|cooked|fried|'
              'baked|roasted|boiled|'
              'juice|pie|cake|sauce|'
              'chips|smoothie',
        ) &&
            {
              '',
              'raw',
              'fresh',
            }.contains(preparation);

    // Baked potato with flesh and skin.

      case 170093:
        return !matches(
          text,
          'raw|dried|boiled|'
              'mashed|steamed',
        ) &&
            {
              '',
              'baked',
              'cooked',
              'roasted',
            }.contains(preparation);

    // Boiled and drained broccoli.

      case 169967:
        return !matches(
          text,
          'raw|dried|steamed|'
              'roasted|baked|'
              'soup|sauce',
        ) &&
            {
              '',
              'boiled',
              'cooked',
              'drained',
              'frozen',
            }.contains(preparation);

      default:
        return false;
    }
  }

  // --------------------------------------------------
  // Existing generic image lookup.
  // Preserve legacy mock food behavior.
  // --------------------------------------------------

  static String? assetFor(String name) {
    final text = _normalizeImageText(name);

    // Avoid misleading images for oils and supplements.

    if (matches(
      text,
      'oil|oils|supplement|supplements',
    )) {
      return null;
    }

    if (matches(
      text,
      'fish sticks?|fish fingers?',
    )) {
      return '$_basePath/fish_sticks.webp';
    }

    if (matches(
      text,
      'french fries|potato fries',
    )) {
      return '$_basePath/french_fries.webp';
    }

    if (matches(text, 'chicken') &&
        matches(text, 'fried') &&
        !matches(
          text,
          'rice|sandwich|salad',
        )) {
      return '$_basePath/fried_chicken.webp';
    }

    if (matches(text, 'chicken breast') &&
        !matches(
          text,
          'raw|fried|sandwich|salad',
        )) {
      return '$_basePath/chicken_breast.webp';
    }

    if (matches(text, 'salmon') &&
        !matches(
          text,
          'raw|sandwich|cake|patty|salad|smoked',
        )) {
      return '$_basePath/salmon.webp';
    }

    if (matches(text, 'white rice') &&
        !matches(
          text,
          'raw|dry|uncooked|fried',
        )) {
      return '$_basePath/white_rice.webp';
    }

    if (matches(text, 'boiled') &&
        matches(text, 'eggs?')) {
      return '$_basePath/boiled_egg.webp';
    }

    if (matches(text, 'bananas?') &&
        !matches(
          text,
          'cake|bread|milk|chips|dried|'
              'pie|pudding|smoothie',
        )) {
      return '$_basePath/banana.webp';
    }

    if (matches(text, 'apples?') &&
        !matches(
          text,
          'juice|pie|cake|sauce|'
              'dried|candy|butter',
        )) {
      return '$_basePath/apple.webp';
    }

    if (matches(text, 'oatmeal') &&
        !matches(
          text,
          'cookie|cookies|bread|raw|dry',
        )) {
      return '$_basePath/oatmeal.webp';
    }

    if (matches(text, 'broccoli') &&
        !matches(
          text,
          'soup|salad|sauce|raw',
        )) {
      return '$_basePath/broccoli.webp';
    }

    if (matches(text, 'tuna') &&
        matches(text, 'water|canned') &&
        !matches(
          text,
          'salad|sandwich|oil',
        )) {
      return '$_basePath/tuna.webp';
    }

    if (matches(text, 'salad') &&
        !matches(
          text,
          'chicken|tuna|potato|egg|'
              'pasta|fish|fruit',
        )) {
      return '$_basePath/salad.webp';
    }

    return null;
  }

  // --------------------------------------------------
  // Food category detection.
  // --------------------------------------------------

  static String categoryFor(String name) {
    final text = name.toLowerCase();

    if (matches(text, 'oil|oils')) {
      return 'Other';
    }

    if (matches(
      text,
      'french fries|potato|potatoes',
    )) {
      return 'Potatoes';
    }

    if (matches(text, 'chicken')) {
      return 'Chicken';
    }

    if (matches(text, 'tuna')) {
      return 'Tuna';
    }

    if (matches(
      text,
      'fish|salmon|cod|tilapia|'
          'sardines?|mackerel|trout|'
          'herring|anchovies|eel',
    )) {
      return 'Fish';
    }

    if (matches(text, 'rice')) {
      return 'Rice';
    }

    if (matches(text, 'eggs?')) {
      return 'Eggs';
    }

    if (matches(text, 'oats?|oatmeal')) {
      return 'Oats';
    }

    if (matches(
      text,
      'apples?|bananas?|oranges?|'
          'mango|mangoes|grapes?|'
          'strawberry|strawberries|'
          'watermelon|peaches|peach|'
          'pineapple|pears?',
    )) {
      return 'Fruits';
    }

    if (matches(
      text,
      'broccoli|carrots?|spinach|'
          'lettuce|cucumbers?|'
          'tomatoes|tomato|cabbage|'
          'cauliflower|salad',
    )) {
      return 'Vegetables';
    }

    if (matches(
      text,
      'beef|steak|lamb|meat',
    )) {
      return 'Meat';
    }

    if (matches(
      text,
      'milk|cheese|yogurt',
    )) {
      return 'Dairy';
    }

    if (matches(
      text,
      'bread|toast|bun|buns',
    )) {
      return 'Bread';
    }

    if (matches(
      text,
      'pasta|spaghetti|macaroni',
    )) {
      return 'Pasta';
    }

    return 'Other';
  }

  // --------------------------------------------------
  // Existing generic emoji lookup.
  // --------------------------------------------------

  static String emojiFor(
      String name, {
        String fallback = '🍽️',
      }) {
    if (matches(name, 'oil|oils')) {
      return '🫗';
    }

    if (matches(name, 'french fries')) {
      return '🍟';
    }

    if (matches(name, 'bananas?')) {
      return '🍌';
    }

    if (matches(name, 'pineapple')) {
      return '🍍';
    }

    if (matches(name, 'apples?')) {
      return '🍎';
    }

    if (matches(name, 'oranges?')) {
      return '🍊';
    }

    if (matches(name, 'grapes?')) {
      return '🍇';
    }

    if (matches(
      name,
      'strawberry|strawberries',
    )) {
      return '🍓';
    }

    if (matches(name, 'watermelon')) {
      return '🍉';
    }

    if (matches(name, 'carrots?')) {
      return '🥕';
    }

    if (matches(
      name,
      'tomatoes|tomato',
    )) {
      return '🍅';
    }

    return switch (categoryFor(name)) {
      'Chicken' => '🍗',
      'Rice' => '🍚',
      'Eggs' => '🍳',
      'Tuna' => '🐟',
      'Fish' => '🐟',
      'Potatoes' => '🥔',
      'Oats' => '🥣',
      'Fruits' => '🍎',
      'Vegetables' => '🥦',
      'Meat' => '🥩',
      'Dairy' => '🥛',
      'Bread' => '🍞',
      'Pasta' => '🍝',
      _ => fallback.trim().isEmpty
          ? '🍽️'
          : fallback,
    };
  }

  // --------------------------------------------------
  // Commercial food detection.
  // --------------------------------------------------

  static bool isCommercialFood(
      FoodItemEntity food,
      ) {
    return food.isBranded ||
        food.source == FoodSource.openFoodFacts;
  }

  // --------------------------------------------------
  // Safe image lookup using full food identity.
  // --------------------------------------------------

  static String? assetForFood(
      FoodItemEntity food,
      ) {
    // Commercial products must not use generic
    // ingredient photographs.

    if (isCommercialFood(food)) {
      return null;
    }

    final name = _normalizeImageText(
      food.name,
    );

    final preparation = _normalizeImageText(
      food.preparation,
    );

    final text = '$name $preparation'.trim();

    // Preserve existing mock assets.

    if (food.source == FoodSource.mock) {
      return assetFor(text);
    }

    // Do not guess images for custom foods.

    if (food.source != FoodSource.usda) {
      return null;
    }

    final dataType =
    food.dataType?.trim().toLowerCase();

    if (!_supportedGenericTypes.contains(dataType)) {
      return null;
    }

    // Featured foods have verified local mappings.
    // Their original USDA descriptions are preserved.

    final featuredId = _featuredFoodId(food);

    if (featuredId != null) {
      return _featuredAssets[featuredId];
    }

    // A known featured ID with conflicting metadata
    // must not fall through to a generic image.

    final externalId = int.tryParse(
      food.externalId ?? '',
    );

    if (_featuredNameParts.containsKey(externalId)) {
      return null;
    }

    // Fresh fruits.

    if (RegExp(
      r'^(?:bananas?|apples?)(?: (?:raw|fresh))?$',
    ).hasMatch(name)) {
      final isFresh = matches(
        text,
        'raw|fresh',
      );

      final isCompatiblePreparation =
          preparation.isEmpty ||
              preparation == 'raw' ||
              preparation == 'fresh';

      if (isFresh && isCompatiblePreparation) {
        return assetFor(name);
      }

      return null;
    }

    // Fried chicken.

    if (RegExp(
      r'^(?:fried chicken|chicken fried)$',
    ).hasMatch(name)) {
      if (preparation.isEmpty ||
          preparation == 'fried') {
        return '$_basePath/fried_chicken.webp';
      }

      return null;
    }

    // Grilled chicken breast.

    if (RegExp(
      r'^(?:chicken breast|grilled chicken breast|chicken breast grilled)$',
    ).hasMatch(name)) {
      if (matches(text, 'grilled') &&
          !matches(
            text,
            'raw|fried|uncooked',
          )) {
        return '$_basePath/chicken_breast.webp';
      }

      return null;
    }

    // French fries.

    if (RegExp(
      r'^(?:french fries|potato fries)$',
    ).hasMatch(name)) {
      if (preparation.isEmpty ||
          preparation == 'fried') {
        return '$_basePath/french_fries.webp';
      }

      return null;
    }

    // Fish sticks.

    if (RegExp(
      r'^(?:fish sticks?|fish fingers?)$',
    ).hasMatch(name)) {
      if (preparation.isEmpty ||
          preparation == 'fried') {
        return '$_basePath/fish_sticks.webp';
      }

      return null;
    }

    // Boiled eggs.

    if (RegExp(
      r'^(?:boiled eggs?|hard boiled eggs?|eggs? hard boiled|eggs? boiled)$',
    ).hasMatch(name)) {
      if (preparation.isEmpty ||
          preparation == 'boiled' ||
          preparation == 'hard boiled') {
        return '$_basePath/boiled_egg.webp';
      }

      return null;
    }

    // Cooked white rice.

    if (RegExp(
      r'^(?:white rice|cooked white rice|white rice cooked)$',
    ).hasMatch(name)) {
      if (matches(text, 'cooked') &&
          !matches(
            text,
            'raw|dry|uncooked|fried',
          )) {
        return '$_basePath/white_rice.webp';
      }

      return null;
    }

    // Steamed broccoli.

    if (RegExp(
      r'^(?:broccoli|steamed broccoli|broccoli steamed)$',
    ).hasMatch(name)) {
      if (matches(text, 'steamed') &&
          !matches(
            text,
            'raw|fried|uncooked',
          )) {
        return '$_basePath/broccoli.webp';
      }

      return null;
    }

    // Grilled salmon.

    if (RegExp(
      r'^(?:salmon|grilled salmon|salmon grilled)$',
    ).hasMatch(name)) {
      if (matches(text, 'grilled') &&
          !matches(
            text,
            'raw|smoked|uncooked',
          )) {
        return '$_basePath/salmon.webp';
      }

      return null;
    }

    // Tuna in water.

    if (RegExp(
      r'^(?:tuna in water|canned tuna in water|tuna canned in water)$',
    ).hasMatch(name)) {
      if (!matches(
        text,
        'oil|raw|salad',
      )) {
        return '$_basePath/tuna.webp';
      }

      return null;
    }

    // Cooked oatmeal.

    if (RegExp(
      r'^(?:oatmeal|cooked oatmeal|oatmeal cooked)$',
    ).hasMatch(name)) {
      if (matches(text, 'cooked') &&
          !matches(
            text,
            'raw|dry|uncooked',
          )) {
        return '$_basePath/oatmeal.webp';
      }

      return null;
    }

    // Unknown and composite foods receive
    // no speculative ingredient photograph.

    return null;
  }

  // --------------------------------------------------
  // Safe emoji lookup using full food identity.
  // --------------------------------------------------


  static String emojiForFood(
      FoodItemEntity food,
      ) {
    // Manual foods must not receive speculative
    // ingredient images or emojis.

    if (food.source == FoodSource.manual) {
      return food.isLiquid ? '🥤' : '🍽️';
    }

    if (isCommercialFood(food)) {
      return '📦';
    }

    if (food.source == FoodSource.mock) {
      return emojiFor(
        food.name,
        fallback: food.emoji,
      );
    }

    // Featured foods can use verified emojis.

    final featuredId = _featuredFoodId(food);

    if (featuredId != null) {
      return _featuredEmojis[featuredId] ?? '🍽️';
    }

    if (assetForFood(food) != null) {
      return emojiFor(
        food.name,
        fallback: '🍽️',
      );
    }

    return '🍽️';
  }


  // --------------------------------------------------
  // Backward compatibility for legacy favorites.
  // --------------------------------------------------

  static String? assetForLegacyFavorite({
    required String id,
    required String name,
  }) {
    // Old external favorites may not contain
    // enough metadata to identify the food safely.

    if (!id.startsWith('food_')) {
      return null;
    }

    return assetFor(name);
  }


  static String emojiForLegacyFavorite({
    required String id,
    required String name,
    required String fallback,
  }) {
    if (id.startsWith('manual_')) {
      return fallback.trim() == '🥤'
          ? '🥤'
          : '🍽️';
    }

    if (id.startsWith('off_')) {
      return '📦';
    }

    if (id.startsWith('food_')) {
      return emojiFor(
        name,
        fallback: fallback,
      );
    }

    return '🍽️';
  }

}
