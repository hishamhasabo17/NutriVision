
import 'package:nutrivision/features/recommendations/domain/entities/recipe_entity.dart';

/// Serializes complete recipe snapshots without depending
/// on a remote AI response or the mock recipe repository.
class RecipeSnapshotModel {
  static const int schemaVersion = 1;

  const RecipeSnapshotModel._();

  // ==========================================================
  // Snapshot validation.
  // ==========================================================

  static bool isValid(
      RecipeEntity recipe, {
        required String expectedId,
      }) {
    if (expectedId.trim().isEmpty ||
        recipe.id != expectedId ||
        recipe.id.trim().isEmpty ||
        recipe.title.trim().isEmpty) {
      return false;
    }

    if (!recipe.rating.isFinite ||
        recipe.rating < 0 ||
        recipe.rating > 5) {
      return false;
    }

    if (recipe.calories < 0 ||
        recipe.proteinGrams < 0 ||
        recipe.carbsGrams < 0 ||
        recipe.fatGrams < 0) {
      return false;
    }

    return true;
  }

  // ==========================================================
  // Convert entity to JSON.
  // ==========================================================

  static Map<String, dynamic> toJson(
      RecipeEntity recipe,
      ) {
    if (!isValid(
      recipe,
      expectedId: recipe.id,
    )) {
      throw const FormatException(
        'Invalid recipe snapshot.',
      );
    }

    return {
      'schemaVersion': schemaVersion,
      'id': recipe.id,
      'title': recipe.title,
      'description': recipe.description,
      'emoji': recipe.emoji,
      'isAiGenerated': recipe.isAiGenerated,
      'rating': recipe.rating,
      'calories': recipe.calories,
      'proteinGrams': recipe.proteinGrams,
      'carbsGrams': recipe.carbsGrams,
      'fatGrams': recipe.fatGrams,
      'prepTimeLabel': recipe.prepTimeLabel,
      'difficulty': recipe.difficulty,
      'ingredients': List<String>.from(
        recipe.ingredients,
      ),
      'steps': List<String>.from(
        recipe.steps,
      ),
    };
  }

  // ==========================================================
  // Restore recipe from JSON.
  // ==========================================================

  static RecipeEntity fromJson(
      Map<String, dynamic> json, {
        required String expectedId,
      }) {
    if (json['schemaVersion'] != schemaVersion) {
      throw const FormatException(
        'Unsupported recipe snapshot version.',
      );
    }

    final recipe = RecipeEntity(
      id: _readString(json, 'id'),

      title: _readString(json, 'title'),

      description: _readString(
        json,
        'description',
      ),

      emoji: _readString(json, 'emoji'),

      isAiGenerated: _readBool(
        json,
        'isAiGenerated',
      ),

      rating: _readRating(
        json['rating'],
      ),

      calories: _readNonNegativeInt(
        json,
        'calories',
      ),

      proteinGrams: _readNonNegativeInt(
        json,
        'proteinGrams',
      ),

      carbsGrams: _readNonNegativeInt(
        json,
        'carbsGrams',
      ),

      fatGrams: _readNonNegativeInt(
        json,
        'fatGrams',
      ),

      prepTimeLabel: _readString(
        json,
        'prepTimeLabel',
      ),

      difficulty: _readString(
        json,
        'difficulty',
      ),

      ingredients: _readStringList(
        json,
        'ingredients',
      ),

      steps: _readStringList(
        json,
        'steps',
      ),
    );

    if (!isValid(
      recipe,
      expectedId: expectedId,
    )) {
      throw const FormatException(
        'Invalid recipe snapshot identity or data.',
      );
    }

    return recipe;
  }

  // ==========================================================
  // Safely decode optional stored snapshots.
  // ==========================================================

  static RecipeEntity? tryFromJson(
      dynamic value, {
        required String expectedId,
      }) {
    if (value is! Map) {
      return null;
    }

    try {
      return fromJson(
        Map<String, dynamic>.from(value),
        expectedId: expectedId,
      );
    } on FormatException {
      return null;
    } on TypeError {
      return null;
    } on ArgumentError {
      return null;
    }
  }

  // ==========================================================
  // Typed JSON readers.
  // ==========================================================

  static String _readString(
      Map<String, dynamic> json,
      String key,
      ) {
    final value = json[key];

    if (value is! String) {
      throw FormatException(
        'Invalid recipe field: $key',
      );
    }

    return value;
  }

  static bool _readBool(
      Map<String, dynamic> json,
      String key,
      ) {
    final value = json[key];

    if (value is! bool) {
      throw FormatException(
        'Invalid recipe field: $key',
      );
    }

    return value;
  }

  static int _readNonNegativeInt(
      Map<String, dynamic> json,
      String key,
      ) {
    final value = json[key];

    if (value is! num ||
        !value.isFinite ||
        value < 0 ||
        value != value.roundToDouble()) {
      throw FormatException(
        'Invalid recipe nutrition field: $key',
      );
    }

    final result = value.toInt();

    if (result < 0 || result != value) {
      throw FormatException(
        'Recipe nutrition value out of range: $key',
      );
    }

    return result;
  }

  static double _readRating(
      dynamic value,
      ) {
    if (value is! num ||
        !value.isFinite ||
        value < 0 ||
        value > 5) {
      throw const FormatException(
        'Invalid recipe rating.',
      );
    }

    return value.toDouble();
  }

  static List<String> _readStringList(
      Map<String, dynamic> json,
      String key,
      ) {
    final value = json[key];

    if (value is! List ||
        value.any((item) => item is! String)) {
      throw FormatException(
        'Invalid recipe list: $key',
      );
    }

    return List<String>.unmodifiable(
      value.cast<String>(),
    );
  }
}
