
import 'package:nutrivision/features/food_analysis/domain/entities/analyzed_meal_item.dart';
import 'package:nutrivision/features/food_analysis/domain/entities/food_item_entity.dart';
import 'package:nutrivision/features/food_analysis/domain/services/meal_nutrition_matching_service.dart';

enum MealAnalysisStatus {
  initial,
  recognizing,
  matching,
  review,
  failure,
  sessionInvalid,
}

enum MealAnalysisError {
  invalidInput,
  recognitionFailed,
  matchingFailed,
  noFood,
  unclearImage,
  authenticationRequired,
  sessionChanged,
}

// ============================================================
// Individual recognized food review.
// ============================================================

class MealAnalysisEntry {
  final MealFoodMatch match;

  final FoodItemEntity? selectedFood;

  final double? grams;

  final bool excluded;

  const MealAnalysisEntry({
    required this.match,
    this.selectedFood,
    this.grams,
    this.excluded = false,
  });

  factory MealAnalysisEntry.fromMatch(
      MealFoodMatch match,
      ) {
    return MealAnalysisEntry(
      match: match,
      grams: match.recognizedFood.estimatedGrams,
    );
  }

  AnalyzedMealItem? get confirmedItem {
    final food = selectedFood;
    final amount = grams;

    if (excluded ||
        food == null ||
        amount == null ||
        !amount.isFinite ||
        amount <= 0 ||
        amount > 5000) {
      return null;
    }

    try {
      return AnalyzedMealItem(
        food: food,
        grams: amount,
      );
    } on ArgumentError {
      return null;
    }
  }

  bool get isComplete =>
      excluded || confirmedItem != null;
}

// ============================================================
// Complete meal analysis state.
// ============================================================

class MealAnalysisState {
  final MealAnalysisStatus status;

  final List<MealAnalysisEntry> entries;

  final MealAnalysisError? error;

  final int? matchingIndex;

  const MealAnalysisState({
    this.status = MealAnalysisStatus.initial,
    this.entries = const [],
    this.error,
    this.matchingIndex,
  });

  bool get isRecognizing =>
      status == MealAnalysisStatus.recognizing;

  bool get isMatching =>
      status == MealAnalysisStatus.matching ||
          matchingIndex != null;

  bool get isBusy =>
      isRecognizing || isMatching;

  bool get isReview =>
      status == MealAnalysisStatus.review;

  bool get isFailure =>
      status == MealAnalysisStatus.failure;

  bool get isSessionInvalid =>
      status == MealAnalysisStatus.sessionInvalid;

  List<AnalyzedMealItem> get selectedItems =>
      List<AnalyzedMealItem>.unmodifiable(
        entries
            .map((entry) => entry.confirmedItem)
            .whereType<AnalyzedMealItem>(),
      );

  int get unresolvedCount => entries
      .where((entry) => !entry.isComplete)
      .length;

  bool get canConfirm =>
      isReview &&
          !isBusy &&
          selectedItems.isNotEmpty &&
          unresolvedCount == 0;

  double get totalCalories =>
      selectedItems.fold<double>(
        0,
            (sum, item) => sum + item.calories,
      );

  double get totalProtein =>
      selectedItems.fold<double>(
        0,
            (sum, item) => sum + item.protein,
      );

  double get totalCarbs =>
      selectedItems.fold<double>(
        0,
            (sum, item) => sum + item.carbs,
      );

  double get totalFat =>
      selectedItems.fold<double>(
        0,
            (sum, item) => sum + item.fat,
      );
}
