
import 'package:nutrivision/features/food_analysis/data/models/usda_food_model.dart';

class UsdaFoodSearchPage {
  final List<UsdaFoodModel> foods;

  final int pageNumber;
  final int pageSize;

  final int rawResultCount;

  final int? totalHits;
  final int? totalPages;

  UsdaFoodSearchPage({
    required List<UsdaFoodModel> foods,
    required this.pageNumber,
    required this.pageSize,
    required this.rawResultCount,
    this.totalHits,
    this.totalPages,
  }) : foods = List<UsdaFoodModel>.unmodifiable(
    foods,
  );

  bool get isEmpty => foods.isEmpty;

  bool get isNotEmpty => foods.isNotEmpty;

  bool get hasMore {
    // Prefer the pagination metadata returned by USDA.
    final pages = totalPages;

    if (pages != null) {
      return pageNumber < pages;
    }

    final hits = totalHits;

    if (hits != null) {
      return pageNumber * pageSize < hits;
    }

    // Fall back to the original API result count.
    // Never use the filtered or deduplicated count.
    return rawResultCount >= pageSize;
  }

  int? get nextPageNumber {
    return hasMore ? pageNumber + 1 : null;
  }
}
