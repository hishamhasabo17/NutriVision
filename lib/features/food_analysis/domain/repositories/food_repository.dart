
import 'package:nutrivision/features/food_analysis/domain/entities/food_item_entity.dart';
import 'package:nutrivision/features/food_analysis/domain/entities/food_search_page.dart';

abstract class FoodRepository {
  Future<List<FoodItemEntity>> searchFoods({
    String query = '',
    String? category,
    FoodSortBy sortBy = FoodSortBy.relevance,
  });

  Future<FoodItemEntity?> getFoodById(
      String id,
      );

  Future<FoodItemEntity?> getFoodByBarcode(
      String barcode,
      );

  List<String> getPopularCategories();
}

/// Optional pagination capability.
///
/// Existing repository implementations can continue
/// implementing FoodRepository without modification.
abstract class PaginatedFoodRepository
    implements FoodRepository {
  Future<FoodSearchPage> searchFoodsPage({
    String query = '',
    String? category,
    FoodSortBy sortBy = FoodSortBy.relevance,
    FoodSearchCursor? cursor,
    FoodSearchCancellation? cancellation,
  });
}
