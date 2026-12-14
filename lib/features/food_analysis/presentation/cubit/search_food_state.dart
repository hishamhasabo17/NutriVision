
import 'package:nutrivision/features/food_analysis/domain/entities/food_item_entity.dart';
import 'package:nutrivision/features/food_analysis/domain/entities/food_search_page.dart';

class SearchFoodState {
  final bool isLoading;

  final String? errorMessage;

  final String query;

  final String? selectedCategory;

  final FoodSortBy sortBy;

  final List<String> categories;

  final List<FoodItemEntity> results;

  // Pagination state.
  final bool isLoadingMore;

  final String? loadMoreError;

  final FoodSearchCursor? nextCursor;

  const SearchFoodState({
    this.isLoading = false,
    this.errorMessage,
    this.query = '',
    this.selectedCategory,
    this.sortBy = FoodSortBy.relevance,
    this.categories = const [],
    this.results = const [],
    this.isLoadingMore = false,
    this.loadMoreError,
    this.nextCursor,
  });

  bool get hasMore => nextCursor != null;

  bool get canLoadMore =>
      hasMore &&
          !isLoading &&
          !isLoadingMore &&
          errorMessage == null;

  bool get hasResults => results.isNotEmpty;

  bool get isEmpty =>
      !isLoading &&
          !isLoadingMore &&
          errorMessage == null &&
          loadMoreError == null &&
          results.isEmpty &&
          !hasMore;

  SearchFoodState copyWith({
    bool? isLoading,
    String? errorMessage,
    bool clearError = false,
    String? query,
    String? selectedCategory,
    bool clearCategory = false,
    FoodSortBy? sortBy,
    List<String>? categories,
    List<FoodItemEntity>? results,
    bool? isLoadingMore,
    String? loadMoreError,
    bool clearLoadMoreError = false,
    FoodSearchCursor? nextCursor,
    bool clearCursor = false,
  }) {
    return SearchFoodState(
      isLoading:
      isLoading ?? this.isLoading,

      errorMessage: clearError
          ? null
          : (errorMessage ?? this.errorMessage),

      query:
      query ?? this.query,

      selectedCategory: clearCategory
          ? null
          : (selectedCategory ??
          this.selectedCategory),

      sortBy:
      sortBy ?? this.sortBy,

      categories:
      categories ?? this.categories,

      results:
      results ?? this.results,

      isLoadingMore:
      isLoadingMore ?? this.isLoadingMore,

      loadMoreError: clearLoadMoreError
          ? null
          : (loadMoreError ??
          this.loadMoreError),

      nextCursor: clearCursor
          ? null
          : (nextCursor ?? this.nextCursor),
    );
  }
}
