
enum MealRecognitionStatus {
  recognized,
  noFood,
  unclear,
}

class RecognizedFood {
  final String name;
  final String searchQuery;
  final double? estimatedGrams;

  const RecognizedFood({
    required this.name,
    required this.searchQuery,
    required this.estimatedGrams,
  });

  factory RecognizedFood.fromJson(
      Map<String, dynamic> json,
      ) {
    final name = json['name'];
    final searchQuery = json['searchQuery'];
    final grams = json['estimatedGrams'];

    if (name is! String ||
        name.trim().isEmpty ||
        name.length > 160 ||
        searchQuery is! String ||
        searchQuery.trim().isEmpty ||
        searchQuery.length > 160) {
      throw const FormatException(
        'Invalid recognized food.',
      );
    }

    if (grams != null &&
        (grams is! num ||
            !grams.isFinite ||
            grams <= 0 ||
            grams > 5000)) {
      throw const FormatException(
        'Invalid estimated portion.',
      );
    }

    return RecognizedFood(
      name: name.trim(),
      searchQuery: searchQuery.trim(),
      estimatedGrams: (grams as num?)?.toDouble(),
    );
  }
}

class RecognizedMeal {
  final MealRecognitionStatus status;

  final List<RecognizedFood> foods;

  RecognizedMeal({
    required this.status,
    required List<RecognizedFood> foods,
  }) : foods = List<RecognizedFood>.unmodifiable(
    foods,
  );

  bool get hasFoods =>
      status == MealRecognitionStatus.recognized &&
          foods.isNotEmpty;

  factory RecognizedMeal.fromJson(
      Map<String, dynamic> json,
      ) {
    final status = switch (json['status']) {
      'recognized' => MealRecognitionStatus.recognized,
      'no_food' => MealRecognitionStatus.noFood,
      'unclear' => MealRecognitionStatus.unclear,
      _ => throw const FormatException(
        'Invalid recognition status.',
      ),
    };

    final rawFoods = json['foods'];

    if (rawFoods is! List || rawFoods.length > 12) {
      throw const FormatException(
        'Invalid recognized foods.',
      );
    }

    final foods = <RecognizedFood>[];

    for (final item in rawFoods) {
      if (item is! Map<String, dynamic>) {
        throw const FormatException(
          'Invalid food structure.',
        );
      }

      foods.add(
        RecognizedFood.fromJson(item),
      );
    }

    if (status == MealRecognitionStatus.recognized &&
        foods.isEmpty) {
      throw const FormatException(
        'Missing recognized foods.',
      );
    }

    if (status != MealRecognitionStatus.recognized &&
        foods.isNotEmpty) {
      throw const FormatException(
        'Inconsistent recognition result.',
      );
    }

    return RecognizedMeal(
      status: status,
      foods: foods,
    );
  }
}
