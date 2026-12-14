class FeaturedFoodDefinition {
  final int fdcId;

  final List<String> requiredNameParts;

  const FeaturedFoodDefinition({
    required this.fdcId,
    required this.requiredNameParts,
  });

  String get foodId => 'usda_$fdcId';

  bool matchesName(String name) {
    final normalized = name
        .toLowerCase()
        .replaceAll(
      RegExp(r'[^a-z0-9]+'),
      ' ',
    )
        .trim();

    return requiredNameParts.every(
          (part) {
        final normalizedPart = part
            .toLowerCase()
            .replaceAll(
          RegExp(r'[^a-z0-9]+'),
          ' ',
        )
            .trim();

        return ' $normalized '.contains(
          ' $normalizedPart ',
        );
      },
    );
  }
}

class FeaturedFoodsCatalog {
  FeaturedFoodsCatalog._();

  static const List<FeaturedFoodDefinition>
  foods = [
    // Chicken breast, roasted, meat only.
    FeaturedFoodDefinition(
      fdcId: 171477,
      requiredNameParts: [
        'chicken',
        'breast',
        'meat only',
        'cooked',
        'roasted',
      ],
    ),

    // Whole hard-boiled egg.
    FeaturedFoodDefinition(
      fdcId: 173424,
      requiredNameParts: [
        'egg',
        'whole',
        'cooked',
        'hard boiled',
      ],
    ),

    // Light tuna in water, without salt.
    FeaturedFoodDefinition(
      fdcId: 171986,
      requiredNameParts: [
        'tuna',
        'light',
        'canned',
        'in water',
        'without salt',
        'drained',
      ],
    ),

    // Cooked white long-grain rice.
    FeaturedFoodDefinition(
      fdcId: 168878,
      requiredNameParts: [
        'rice',
        'white',
        'long grain',
        'cooked',
      ],
    ),

    // Plain oatmeal cooked with water.
    FeaturedFoodDefinition(
      fdcId: 173905,
      requiredNameParts: [
        'oats',
        'cooked with water',
        'without salt',
      ],
    ),

    // Raw banana.
    FeaturedFoodDefinition(
      fdcId: 173944,
      requiredNameParts: [
        'bananas',
        'raw',
      ],
    ),

    // Raw apple with skin.
    FeaturedFoodDefinition(
      fdcId: 171688,
      requiredNameParts: [
        'apples',
        'raw',
        'with skin',
      ],
    ),

    // Baked potato with flesh and skin.
    FeaturedFoodDefinition(
      fdcId: 170093,
      requiredNameParts: [
        'potatoes',
        'baked',
        'flesh and skin',
        'without salt',
      ],
    ),

    // Boiled and drained broccoli.
    FeaturedFoodDefinition(
      fdcId: 169967,
      requiredNameParts: [
        'broccoli',
        'cooked',
        'boiled',
        'drained',
        'without salt',
      ],
    ),
  ];
}
