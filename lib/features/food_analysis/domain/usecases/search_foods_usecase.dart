
import 'package:nutrivision/features/food_analysis/domain/entities/food_item_entity.dart';
import 'package:nutrivision/features/food_analysis/domain/entities/food_search_page.dart';
import 'package:nutrivision/features/food_analysis/domain/repositories/food_repository.dart';

class SearchFoodsUseCase {
  final FoodRepository repository;

  const SearchFoodsUseCase(
      this.repository,
      );

  /// Existing search method.
  Future<List<FoodItemEntity>> call({
    String query = '',
    String? category,
    FoodSortBy sortBy = FoodSortBy.relevance,
  }) {
    return repository.searchFoods(
      query: query,
      category: category,
      sortBy: sortBy,
    );
  }

  /// New paginated search method.
  ///
  /// Legacy repositories remain compatible
  /// and are treated as single-page sources.
  Future<FoodSearchPage> searchPage({
    String query = '',
    String? category,
    FoodSortBy sortBy = FoodSortBy.relevance,
    FoodSearchCursor? cursor,
    FoodSearchCancellation? cancellation,
  }) async {
    cancellation?.throwIfCancelled();

    final activeRepository = repository;

    if (activeRepository
    is PaginatedFoodRepository) {
      return activeRepository.searchFoodsPage(
        query: query,
        category: category,
        sortBy: sortBy,
        cursor: cursor,
        cancellation: cancellation,
      );
    }

    if (cursor != null) {
      throw ArgumentError(
        'This repository does not support pagination.',
      );
    }

    final results =
    await activeRepository.searchFoods(
      query: query,
      category: category,
      sortBy: sortBy,
    );

    cancellation?.throwIfCancelled();

    return FoodSearchPage(
      results: results,
    );
  }
}
