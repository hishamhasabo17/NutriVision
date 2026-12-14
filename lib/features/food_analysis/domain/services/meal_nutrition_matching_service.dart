import 'dart:async';
import 'dart:developer' as developer;
import 'package:nutrivision/core/services/auth_session_service.dart';
import 'package:nutrivision/features/food_analysis/domain/entities/food_item_entity.dart';
import 'package:nutrivision/features/food_analysis/domain/entities/recognized_meal.dart';
import 'package:nutrivision/features/food_analysis/domain/repositories/food_repository.dart';

// ============================================================
// Nutrition matching result.
// ============================================================

enum MealFoodMatchStatus {
  candidatesAvailable,
  noMatch,
  failure,
}

class MealFoodMatch {
  final RecognizedFood recognizedFood;

  final MealFoodMatchStatus status;

  final List<FoodItemEntity> candidates;

  MealFoodMatch({
    required this.recognizedFood,
    required this.status,
    List<FoodItemEntity> candidates = const [],
  }) : candidates =
  List<FoodItemEntity>.unmodifiable(
    candidates,
  );

  bool get hasCandidates =>
      candidates.isNotEmpty;

  bool get hasFailed =>
      status == MealFoodMatchStatus.failure;

  bool get needsManualEntry =>
      status == MealFoodMatchStatus.noMatch;
}

// ============================================================
// USDA nutrition matching service.
// ============================================================

class MealNutritionMatchingService {
  final FoodRepository foodRepository;

  final AuthSessionService authSessionService;

  static const int maxCandidates = 8;

  static const int _parallelRequests = 2;

  static const Duration _lookupTimeout =
  Duration(seconds: 45);

  const MealNutritionMatchingService({
    required this.foodRepository,
    required this.authSessionService,
  });

  // ==========================================================
  // Match all recognized meal components.
  // ==========================================================

  Future<List<MealFoodMatch>> matchMeal({
    required RecognizedMeal meal,
    required AuthSessionSnapshot session,
  }) async {
    authSessionService.ensureCurrent(session);

    if (!meal.hasFoods) {
      return const [];
    }

    if (meal.foods.length > 12) {
      throw const FormatException(
        'Too many recognized food components.',
      );
    }

    final results = <MealFoodMatch>[];

    // Limit concurrent requests to avoid excessive
    // simultaneous calls to the nutrition database.

    for (var index = 0;
    index < meal.foods.length;
    index += _parallelRequests) {
      authSessionService.ensureCurrent(session);

      final batch = meal.foods
          .skip(index)
          .take(_parallelRequests);

      final matches = await Future.wait(
        batch.map(
              (food) => matchFood(
            food: food,
            session: session,
          ),
        ),
      );

      authSessionService.ensureCurrent(session);

      results.addAll(matches);
    }

    return List<MealFoodMatch>.unmodifiable(
      results,
    );
  }

  // ==========================================================
  // Match one recognized food.
  // ==========================================================

  Future<MealFoodMatch> matchFood({
    required RecognizedFood food,
    required AuthSessionSnapshot session,
    String? customQuery,
  }) async {
    authSessionService.ensureCurrent(session);

    final query =
    (customQuery ?? food.searchQuery).trim();

    if (query.isEmpty || query.length > 160) {
      throw ArgumentError(
        'Invalid nutrition search query.',
      );
    }

    try {
      final results = await foodRepository
          .searchFoods(
        query: query,
        sortBy: FoodSortBy.relevance,
      )
          .timeout(_lookupTimeout);

      authSessionService.ensureCurrent(session);

      final candidates = <FoodItemEntity>[];

      final seenIds = <String>{};

      for (final candidate in results) {
        if (!_isValidCandidate(candidate)) {
          continue;
        }

        if (!seenIds.add(candidate.id)) {
          continue;
        }

        candidates.add(candidate);

        if (candidates.length >= maxCandidates) {
          break;
        }
      }

      return MealFoodMatch(
        recognizedFood: food,
        status: candidates.isEmpty
            ? MealFoodMatchStatus.noMatch
            : MealFoodMatchStatus
            .candidatesAvailable,
        candidates: candidates,
      );

    } on TimeoutException {
      authSessionService.ensureCurrent(session);

      developer.log(
        'Nutrition lookup timed out.',
        name: 'NutriVision.MealMatching',
      );

      return MealFoodMatch(
        recognizedFood: food,
        status: MealFoodMatchStatus.failure,
      );
    } catch (error, stackTrace) {
      authSessionService.ensureCurrent(session);

      developer.log(
        'Nutrition lookup failed. Type: ${error.runtimeType}',
        name: 'NutriVision.MealMatching',
        stackTrace: stackTrace,
      );

      return MealFoodMatch(
        recognizedFood: food,
        status: MealFoodMatchStatus.failure,
      );
    }

  }

  // ==========================================================
  // Accept only supported USDA nutrition candidates.
  // ==========================================================

  static bool _isValidCandidate(
      FoodItemEntity food,
      ) {
    if (food.source != FoodSource.usda ||
        food.isBranded ||
        food.servingUnit != ServingUnit.grams ||
        food.id.trim().isEmpty ||
        food.id != food.id.trim() ||
        food.name.trim().isEmpty) {
      return false;
    }

    final nutrients = <double>[
      food.caloriesPer100g,
      food.proteinPer100g,
      food.carbsPer100g,
      food.fatPer100g,
    ];

    return nutrients.every(
          (value) => value.isFinite && value >= 0,
    );
  }
}
