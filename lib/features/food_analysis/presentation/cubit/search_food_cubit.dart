
import 'package:flutter_bloc/flutter_bloc.dart';

import 'package:nutrivision/features/food_analysis/domain/entities/food_item_entity.dart';
import 'package:nutrivision/features/food_analysis/domain/entities/food_search_page.dart';

import 'package:nutrivision/features/food_analysis/domain/repositories/food_repository.dart';
import 'package:nutrivision/features/food_analysis/domain/usecases/search_foods_usecase.dart';

import 'package:nutrivision/features/food_analysis/presentation/cubit/search_food_state.dart';

class SearchFoodCubit extends Cubit<SearchFoodState> {
  final SearchFoodsUseCase searchFoodsUseCase;

  final FoodRepository foodRepository;

  final Duration debounceDuration;

  // Maximum number of pages to automatically inspect
  // during an initial search with no matching results.
  static const int _maxInitialPages = 3;

  static const String _loadMoreErrorMessage =
      'Unable to load more foods. Please try again.';

  int _requestId = 0;

  FoodSearchCancellation? _activeCancellation;

  SearchFoodCubit({
    required this.searchFoodsUseCase,
    required this.foodRepository,
    this.debounceDuration =
    const Duration(milliseconds: 450),
  }) : super(const SearchFoodState());

  // --------------------------------------------------
  // Initial search.
  // --------------------------------------------------

  Future<void> loadInitial() async {
    if (isClosed) return;

    await _loadFoods(
      nextState: state,
      errorMessage:
      'Failed to load foods. Please try again.',
    );
  }

  // --------------------------------------------------
  // Search query.
  // --------------------------------------------------

  Future<void> updateQuery(String query) async {
    if (isClosed) return;

    await _loadFoods(
      nextState: state.copyWith(
        query: query,
      ),
      errorMessage:
      'Unable to search foods right now.',
      delay: query.trim().isEmpty
          ? Duration.zero
          : debounceDuration,
    );
  }

  // --------------------------------------------------
  // Category filtering.
  // --------------------------------------------------

  Future<void> toggleCategory(
      String category,
      ) async {
    if (isClosed) return;

    final isSame =
        state.selectedCategory == category;

    final nextCategory =
    isSame ? null : category;

    await _loadFoods(
      nextState: state.copyWith(
        selectedCategory: nextCategory,
        clearCategory: isSame,
      ),
      errorMessage:
      'Unable to filter by category.',
    );
  }

  // --------------------------------------------------
  // Nutrition sorting.
  // --------------------------------------------------

  Future<void> selectSort(
      FoodSortBy sortBy,
      ) async {
    if (isClosed) return;

    if (state.sortBy == sortBy &&
        !state.isLoading &&
        state.errorMessage == null) {
      return;
    }

    await _loadFoods(
      nextState: state.copyWith(
        sortBy: sortBy,
      ),
      errorMessage:
      'Unable to sort foods.',
    );
  }

  // --------------------------------------------------
  // Clear filters.
  // --------------------------------------------------

  Future<void> clearFilters() async {
    if (isClosed) return;

    await _loadFoods(
      nextState: state.copyWith(
        query: '',
        clearCategory: true,
        sortBy: FoodSortBy.relevance,
      ),
      errorMessage:
      'Failed to load foods. Please try again.',
    );
  }

  // --------------------------------------------------
  // Search and first-page loading.
  // --------------------------------------------------

  Future<void> _loadFoods({
    required SearchFoodState nextState,
    required String errorMessage,
    Duration delay = Duration.zero,
  }) async {
    if (isClosed) return;

    final currentRequestId = ++_requestId;

    // Cancel any previous initial search or page request.
    _cancelActiveRequest();

    final cancellation =
    FoodSearchCancellation();

    _activeCancellation = cancellation;

    emit(
      nextState.copyWith(
        isLoading: true,
        isLoadingMore: false,
        clearError: true,
        clearLoadMoreError: true,
        clearCursor: true,
        results: const [],
      ),
    );

    // Keep the last successfully loaded page so that
    // a later failure does not lose its continuation.
    FoodSearchPage? lastSuccessfulPage;

    try {
      if (delay > Duration.zero) {
        await Future<void>.delayed(delay);
      }

      if (!_isCurrentRequest(
        currentRequestId,
        cancellation,
      )) {
        return;
      }

      final categories =
      foodRepository.getPopularCategories();

      emit(
        state.copyWith(
          categories: categories,
        ),
      );

      var pagesLoaded = 0;

      FoodSearchCursor? cursor;

      // Inspect a limited number of empty pages.
      //
      // A page without matching foods does not mean
      // the API has no more results.
      while (pagesLoaded < _maxInitialPages) {
        final page =
        await searchFoodsUseCase.searchPage(
          query: nextState.query,
          category: nextState.selectedCategory,
          sortBy: nextState.sortBy,
          cursor: cursor,
          cancellation: cancellation,
        );

        if (!_isCurrentRequest(
          currentRequestId,
          cancellation,
        )) {
          return;
        }

        lastSuccessfulPage = page;

        pagesLoaded++;

        cursor = page.nextCursor;

        // Stop as soon as matching foods are found,
        // or when no further pages are available.
        if (page.results.isNotEmpty ||
            !page.hasMore) {
          break;
        }
      }

      if (!_isCurrentRequest(
        currentRequestId,
        cancellation,
      )) {
        return;
      }

      final page = lastSuccessfulPage;

      if (page == null) {
        emit(
          state.copyWith(
            isLoading: false,
            clearCursor: true,
            results: const [],
          ),
        );

        return;
      }

      final orderedFoods =
      _applyFeaturedOrder(
        page.results,
        query: nextState.query,
        category: nextState.selectedCategory,
        sortBy: nextState.sortBy,
      );

      emit(
        state.copyWith(
          isLoading: false,
          isLoadingMore: false,
          results: orderedFoods,
          nextCursor: page.nextCursor,
          clearCursor: !page.hasMore,
          clearError: true,
          clearLoadMoreError: true,
        ),
      );
    } catch (_) {
      if (!_isCurrentRequest(
        currentRequestId,
        cancellation,
      )) {
        return;
      }

      final previousPage = lastSuccessfulPage;

      if (previousPage != null &&
          previousPage.hasMore) {
        // An automatic continuation failed.
        //
        // Preserve the successful page and its cursor,
        // allowing the user to retry the failed page.
        emit(
          state.copyWith(
            isLoading: false,
            isLoadingMore: false,
            results: previousPage.results,
            nextCursor: previousPage.nextCursor,
            clearError: true,
            loadMoreError: _loadMoreErrorMessage,
          ),
        );

        return;
      }

      emit(
        state.copyWith(
          isLoading: false,
          isLoadingMore: false,
          clearCursor: true,
          clearLoadMoreError: true,
          errorMessage: errorMessage,
        ),
      );
    } finally {
      _releaseCancellation(cancellation);
    }
  }

  // --------------------------------------------------
  // Load additional pages.
  // --------------------------------------------------

  Future<void> loadMore() async {
    if (isClosed || !state.canLoadMore) {
      return;
    }

    final cursor = state.nextCursor;

    if (cursor == null) {
      return;
    }

    final currentRequestId = _requestId;

    final query = state.query;

    final category = state.selectedCategory;

    final sortBy = state.sortBy;

    _cancelActiveRequest();

    final cancellation =
    FoodSearchCancellation();

    _activeCancellation = cancellation;

    // Keep all currently displayed foods.
    emit(
      state.copyWith(
        isLoadingMore: true,
        clearLoadMoreError: true,
      ),
    );

    try {
      final page =
      await searchFoodsUseCase.searchPage(
        query: query,
        category: category,
        sortBy: sortBy,
        cursor: cursor,
        cancellation: cancellation,
      );

      if (!_isCurrentRequest(
        currentRequestId,
        cancellation,
      )) {
        return;
      }

      // The repository already returns accumulated,
      // deduplicated and sorted results.
      //
      // Replace the list instead of appending to it.
      final orderedFoods =
      _applyFeaturedOrder(
        page.results,
        query: query,
        category: category,
        sortBy: sortBy,
      );

      emit(
        state.copyWith(
          isLoadingMore: false,
          results: orderedFoods,
          nextCursor: page.nextCursor,
          clearCursor: !page.hasMore,
          clearLoadMoreError: true,
        ),
      );
    } catch (_) {
      if (!_isCurrentRequest(
        currentRequestId,
        cancellation,
      )) {
        return;
      }

      // Preserve both existing results and the cursor.
      // Retrying must request the same failed page.
      emit(
        state.copyWith(
          isLoadingMore: false,
          loadMoreError: _loadMoreErrorMessage,
        ),
      );
    } finally {
      _releaseCancellation(cancellation);
    }
  }

  // --------------------------------------------------
  // Retry a failed continuation.
  // --------------------------------------------------

  Future<void> retryLoadMore() async {
    if (isClosed ||
        state.loadMoreError == null) {
      return;
    }

    await loadMore();
  }

  // --------------------------------------------------
  // Cancellation and stale-response protection.
  // --------------------------------------------------

  bool _isCurrentRequest(
      int requestId,
      FoodSearchCancellation cancellation,
      ) {
    return !isClosed &&
        requestId == _requestId &&
        !cancellation.isCancelled &&
        identical(
          _activeCancellation,
          cancellation,
        );
  }

  void _cancelActiveRequest() {
    final cancellation = _activeCancellation;

    _activeCancellation = null;

    cancellation?.cancel();
  }

  void _releaseCancellation(
      FoodSearchCancellation cancellation,
      ) {
    // An old request must never clear the cancellation
    // handle of a newer request.
    if (identical(
      _activeCancellation,
      cancellation,
    )) {
      _activeCancellation = null;
    }
  }

  // --------------------------------------------------
  // Existing featured food ordering.
  // --------------------------------------------------

  List<FoodItemEntity> _applyFeaturedOrder(
      List<FoodItemEntity> results, {
        required String query,
        required String? category,
        required FoodSortBy sortBy,
      }) {
    if (sortBy == FoodSortBy.relevance &&
        query.trim().isEmpty &&
        category == null) {
      const featuredOrder = [
        'food_chicken_breast',
        'food_boiled_egg',
        'food_tuna_water',
      ];

      final ordered = <FoodItemEntity>[];

      for (final id in featuredOrder) {
        ordered.addAll(
          results.where(
                (food) => food.id == id,
          ),
        );
      }

      ordered.addAll(
        results.where(
              (food) =>
          !featuredOrder.contains(food.id),
        ),
      );

      return List<FoodItemEntity>.unmodifiable(
        ordered,
      );
    }

    return List<FoodItemEntity>.unmodifiable(
      results,
    );
  }

  // --------------------------------------------------
  // Dispose.
  // --------------------------------------------------

  @override
  Future<void> close() {
    _requestId++;

    _cancelActiveRequest();

    return super.close();
  }
}
