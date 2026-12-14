
import 'dart:async';

import 'package:flutter_test/flutter_test.dart';

import 'package:nutrivision/features/food_analysis/domain/entities/food_item_entity.dart';
import 'package:nutrivision/features/food_analysis/domain/entities/food_search_page.dart';
import 'package:nutrivision/features/food_analysis/domain/repositories/food_repository.dart';
import 'package:nutrivision/features/food_analysis/domain/usecases/search_foods_usecase.dart';

import 'package:nutrivision/features/food_analysis/presentation/cubit/search_food_cubit.dart';
import 'package:nutrivision/features/food_analysis/presentation/cubit/search_food_state.dart';

class TestSearchCursor extends FoodSearchCursor {
  final int page;

  const TestSearchCursor(this.page);
}

class SearchRequest {
  final String query;

  final String? category;

  final FoodSortBy sortBy;

  final FoodSearchCursor? cursor;

  final FoodSearchCancellation? cancellation;

  const SearchRequest({
    required this.query,
    required this.category,
    required this.sortBy,
    this.cursor,
    this.cancellation,
  });

  int get page {
    final activeCursor = cursor;

    if (activeCursor is TestSearchCursor) {
      return activeCursor.page;
    }

    return 1;
  }
}

class TestPaginatedFoodRepository
    implements PaginatedFoodRepository {
  final List<SearchRequest> requests = [];

  FutureOr<FoodSearchPage> Function(
      SearchRequest request,
      )? onSearch;

  @override
  Future<FoodSearchPage> searchFoodsPage({
    String query = '',
    String? category,
    FoodSortBy sortBy = FoodSortBy.relevance,
    FoodSearchCursor? cursor,
    FoodSearchCancellation? cancellation,
  }) async {
    final request = SearchRequest(
      query: query,
      category: category,
      sortBy: sortBy,
      cursor: cursor,
      cancellation: cancellation,
    );

    requests.add(request);

    final handler = onSearch;

    if (handler == null) {
      throw StateError(
        'No test response configured.',
      );
    }

    return await handler(request);
  }

  @override
  Future<List<FoodItemEntity>> searchFoods({
    String query = '',
    String? category,
    FoodSortBy sortBy = FoodSortBy.relevance,
  }) async {
    final page = await searchFoodsPage(
      query: query,
      category: category,
      sortBy: sortBy,
    );

    return page.results;
  }

  @override
  Future<FoodItemEntity?> getFoodById(
      String id,
      ) async {
    return null;
  }

  @override
  Future<FoodItemEntity?> getFoodByBarcode(
      String barcode,
      ) async {
    return null;
  }

  @override
  List<String> getPopularCategories() {
    return [
      'Fruits',
      'Vegetables',
      'Meat',
      'Dairy',
    ];
  }
}

FoodItemEntity makeFood({
  required String id,
  required String name,
  String category = 'Fruits',
  double calories = 89,
  double protein = 1.09,
}) {
  return FoodItemEntity(
    id: id,
    name: name,
    preparation: 'Raw',
    emoji: '🍽️',
    category: category,
    servingLabel: '100 g',
    defaultServingGrams: 100,
    caloriesPer100g: calories,
    proteinPer100g: protein,
    carbsPer100g: 22.84,
    fatPer100g: 0.33,
    source: FoodSource.usda,
  );
}

void main() {
  late TestPaginatedFoodRepository repository;

  late SearchFoodCubit cubit;

  final banana = makeFood(
    id: 'usda_101',
    name: 'Bananas, raw',
  );

  final driedBanana = makeFood(
    id: 'usda_102',
    name: 'Bananas, dried',
    calories: 336,
  );

  final bananaChips = makeFood(
    id: 'usda_103',
    name: 'Banana chips',
    calories: 519,
  );

  final chicken = makeFood(
    id: 'usda_104',
    name: 'Chicken breast',
    category: 'Meat',
    calories: 165,
    protein: 31,
  );

  const secondPage = TestSearchCursor(2);

  const thirdPage = TestSearchCursor(3);

  const fourthPage = TestSearchCursor(4);

  setUp(() {
    repository = TestPaginatedFoodRepository();

    cubit = SearchFoodCubit(
      searchFoodsUseCase:
      SearchFoodsUseCase(repository),
      foodRepository: repository,
      debounceDuration: Duration.zero,
    );
  });

  tearDown(() async {
    if (!cubit.isClosed) {
      await cubit.close();
    }
  });

  List<String> resultIds() {
    return cubit.state.results
        .map((food) => food.id)
        .toList();
  }

  List<int> requestedPages() {
    return repository.requests
        .map((request) => request.page)
        .toList();
  }

  group('SearchFoodState pagination', () {
    // 1.
    test('initial state has no pagination cursor', () {
      const state = SearchFoodState();

      expect(state.hasMore, isFalse);
      expect(state.canLoadMore, isFalse);
      expect(state.isLoadingMore, isFalse);
      expect(state.loadMoreError, isNull);
      expect(state.nextCursor, isNull);
    });

    // 2.
    test('copyWith can clear cursor and continuation error', () {
      const state = SearchFoodState(
        nextCursor: secondPage,
        loadMoreError: 'Previous error',
      );

      final updated = state.copyWith(
        clearCursor: true,
        clearLoadMoreError: true,
      );

      expect(updated.nextCursor, isNull);
      expect(updated.hasMore, isFalse);
      expect(updated.loadMoreError, isNull);

      expect(state.nextCursor, secondPage);
      expect(
        state.loadMoreError,
        'Previous error',
      );
    });
  });

  group('Initial search and pagination', () {
    // 3.
    test('loads initial page and stores cursor', () async {
      repository.onSearch = (request) {
        return FoodSearchPage(
          results: [banana],
          nextCursor: secondPage,
        );
      };

      await cubit.updateQuery('banana');

      expect(cubit.state.query, 'banana');
      expect(cubit.state.isLoading, isFalse);
      expect(cubit.state.isLoadingMore, isFalse);
      expect(cubit.state.hasMore, isTrue);
      expect(cubit.state.canLoadMore, isTrue);
      expect(cubit.state.nextCursor, secondPage);

      expect(resultIds(), ['usda_101']);
      expect(requestedPages(), [1]);
    });

    // 4.
    test('loads additional accumulated results', () async {
      repository.onSearch = (request) {
        if (request.page == 1) {
          return FoodSearchPage(
            results: [banana],
            nextCursor: secondPage,
          );
        }

        return FoodSearchPage(
          results: [
            banana,
            driedBanana,
          ],
          nextCursor: thirdPage,
        );
      };

      await cubit.updateQuery('banana');

      await cubit.loadMore();

      expect(
        resultIds(),
        [
          'usda_101',
          'usda_102',
        ],
      );

      expect(cubit.state.nextCursor, thirdPage);
      expect(cubit.state.hasMore, isTrue);
      expect(cubit.state.isLoadingMore, isFalse);

      expect(requestedPages(), [1, 2]);
    });

    // 5.
    test('clears cursor when final page is loaded', () async {
      repository.onSearch = (request) {
        if (request.page == 1) {
          return FoodSearchPage(
            results: [banana],
            nextCursor: secondPage,
          );
        }

        return FoodSearchPage(
          results: [
            banana,
            driedBanana,
          ],
        );
      };

      await cubit.updateQuery('banana');

      await cubit.loadMore();

      expect(cubit.state.hasMore, isFalse);
      expect(cubit.state.nextCursor, isNull);
      expect(cubit.state.canLoadMore, isFalse);
      expect(cubit.state.results.length, 2);

      await cubit.loadMore();

      expect(requestedPages(), [1, 2]);
    });

    // 6.
    test('keeps existing results while loading more', () async {
      final pending =
      Completer<FoodSearchPage>();

      repository.onSearch = (request) {
        if (request.page == 1) {
          return FoodSearchPage(
            results: [banana],
            nextCursor: secondPage,
          );
        }

        return pending.future;
      };

      await cubit.updateQuery('banana');

      final loading = cubit.loadMore();

      expect(cubit.state.isLoadingMore, isTrue);
      expect(cubit.state.isLoading, isFalse);
      expect(cubit.state.canLoadMore, isFalse);
      expect(resultIds(), ['usda_101']);

      pending.complete(
        FoodSearchPage(
          results: [
            banana,
            driedBanana,
          ],
        ),
      );

      await loading;

      expect(cubit.state.isLoadingMore, isFalse);
      expect(cubit.state.results.length, 2);
    });

    // 7.
    test('prevents concurrent loadMore requests', () async {
      final pending =
      Completer<FoodSearchPage>();

      repository.onSearch = (request) {
        if (request.page == 1) {
          return FoodSearchPage(
            results: [banana],
            nextCursor: secondPage,
          );
        }

        return pending.future;
      };

      await cubit.updateQuery('banana');

      final firstLoad = cubit.loadMore();

      await cubit.loadMore();
      await cubit.loadMore();

      expect(requestedPages(), [1, 2]);

      pending.complete(
        FoodSearchPage(
          results: [
            banana,
            driedBanana,
          ],
        ),
      );

      await firstLoad;

      expect(cubit.state.results.length, 2);
    });

    // 8.
    test('replaces results with repository sorting order', () async {
      repository.onSearch = (request) {
        if (request.page == 1) {
          return FoodSearchPage(
            results: [
              driedBanana,
              banana,
            ],
            nextCursor: secondPage,
          );
        }

        return FoodSearchPage(
          results: [
            bananaChips,
            driedBanana,
            banana,
          ],
        );
      };

      await cubit.selectSort(
        FoodSortBy.calories,
      );

      await cubit.loadMore();

      expect(
        resultIds(),
        [
          'usda_103',
          'usda_102',
          'usda_101',
        ],
      );

      expect(
        cubit.state.sortBy,
        FoodSortBy.calories,
      );

      expect(
        repository.requests.last.sortBy,
        FoodSortBy.calories,
      );
    });

    // 9.
    test('preserves original Arabic query on loadMore', () async {
      repository.onSearch = (request) {
        if (request.page == 1) {
          return FoodSearchPage(
            results: [banana],
            nextCursor: secondPage,
          );
        }

        return FoodSearchPage(
          results: [
            banana,
            driedBanana,
          ],
        );
      };

      await cubit.updateQuery('موز');

      await cubit.loadMore();

      expect(cubit.state.query, 'موز');

      expect(
        repository.requests
            .map((request) => request.query),
        ['موز', 'موز'],
      );

      expect(cubit.state.results.length, 2);
    });
  });

  group('Empty pages and continuation', () {
    // 10.
    test('automatically continues an empty first page', () async {
      repository.onSearch = (request) {
        if (request.page == 1) {
          return FoodSearchPage(
            results: const [],
            nextCursor: secondPage,
          );
        }

        return FoodSearchPage(
          results: [banana],
        );
      };

      await cubit.updateQuery('banana');

      expect(requestedPages(), [1, 2]);

      expect(resultIds(), ['usda_101']);
      expect(cubit.state.isLoading, isFalse);
      expect(cubit.state.hasMore, isFalse);
    });

    // 11.
    test('limits automatic empty-page requests to three', () async {
      repository.onSearch = (request) {
        return FoodSearchPage(
          results: const [],
          nextCursor: TestSearchCursor(
            request.page + 1,
          ),
        );
      };

      await cubit.updateQuery('rare food');

      expect(requestedPages(), [1, 2, 3]);

      expect(cubit.state.results, isEmpty);
      expect(cubit.state.isLoading, isFalse);
      expect(cubit.state.hasMore, isTrue);
      expect(cubit.state.isEmpty, isFalse);
      expect(cubit.state.canLoadMore, isTrue);

      final cursor =
      cubit.state.nextCursor
      as TestSearchCursor;

      expect(cursor.page, 4);
    });

    // 12.
    test('can continue manually after empty-page limit', () async {
      repository.onSearch = (request) {
        switch (request.page) {
          case 1:
            return FoodSearchPage(
              results: const [],
              nextCursor: secondPage,
            );

          case 2:
            return FoodSearchPage(
              results: const [],
              nextCursor: thirdPage,
            );

          case 3:
            return FoodSearchPage(
              results: const [],
              nextCursor: fourthPage,
            );

          default:
            return FoodSearchPage(
              results: [banana],
            );
        }
      };

      await cubit.updateQuery('banana');

      expect(cubit.state.results, isEmpty);
      expect(cubit.state.hasMore, isTrue);

      await cubit.loadMore();

      expect(requestedPages(), [1, 2, 3, 4]);
      expect(resultIds(), ['usda_101']);

      expect(cubit.state.hasMore, isFalse);
      expect(cubit.state.isEmpty, isFalse);
    });

    // 13.
    test('reports true empty state only after search exhaustion', () async {
      repository.onSearch = (request) {
        return FoodSearchPage(
          results: const [],
        );
      };

      await cubit.updateQuery('unknown food');

      expect(cubit.state.results, isEmpty);
      expect(cubit.state.hasMore, isFalse);
      expect(cubit.state.isEmpty, isTrue);
      expect(cubit.state.errorMessage, isNull);
      expect(requestedPages(), [1]);
    });
  });

  group('Error handling and retries', () {
    // 14.
    test('preserves results and cursor after loadMore error', () async {
      repository.onSearch = (request) {
        if (request.page == 1) {
          return FoodSearchPage(
            results: [banana],
            nextCursor: secondPage,
          );
        }

        throw StateError(
          'Simulated network failure.',
        );
      };

      await cubit.updateQuery('banana');

      await cubit.loadMore();

      expect(resultIds(), ['usda_101']);

      expect(cubit.state.nextCursor, secondPage);
      expect(cubit.state.hasMore, isTrue);

      expect(cubit.state.isLoadingMore, isFalse);
      expect(cubit.state.errorMessage, isNull);
      expect(cubit.state.loadMoreError, isNotNull);
    });

    // 15.
    test('retries the same failed page successfully', () async {
      var attempts = 0;

      repository.onSearch = (request) {
        if (request.page == 1) {
          return FoodSearchPage(
            results: [banana],
            nextCursor: secondPage,
          );
        }

        attempts++;

        if (attempts == 1) {
          throw StateError(
            'Temporary error.',
          );
        }

        return FoodSearchPage(
          results: [
            banana,
            driedBanana,
          ],
        );
      };

      await cubit.updateQuery('banana');

      await cubit.loadMore();

      expect(cubit.state.loadMoreError, isNotNull);

      await cubit.retryLoadMore();

      expect(requestedPages(), [1, 2, 2]);

      expect(
        resultIds(),
        [
          'usda_101',
          'usda_102',
        ],
      );

      expect(cubit.state.loadMoreError, isNull);
      expect(cubit.state.hasMore, isFalse);
    });

    // 16.
    test('preserves continuation if automatic empty-page loading fails', () async {
      var attempts = 0;

      repository.onSearch = (request) {
        if (request.page == 1) {
          return FoodSearchPage(
            results: const [],
            nextCursor: secondPage,
          );
        }

        attempts++;

        if (attempts == 1) {
          throw StateError(
            'Temporary error.',
          );
        }

        return FoodSearchPage(
          results: [banana],
        );
      };

      await cubit.updateQuery('banana');

      expect(cubit.state.results, isEmpty);
      expect(cubit.state.errorMessage, isNull);
      expect(cubit.state.loadMoreError, isNotNull);
      expect(cubit.state.nextCursor, secondPage);
      expect(cubit.state.hasMore, isTrue);
      expect(cubit.state.isEmpty, isFalse);

      await cubit.retryLoadMore();

      expect(requestedPages(), [1, 2, 2]);

      expect(resultIds(), ['usda_101']);
      expect(cubit.state.loadMoreError, isNull);
    });
  });

  group('Cancellation and filter resets', () {
    // 17.
    test('new query cancels and ignores stale initial search', () async {
      final oldResponse =
      Completer<FoodSearchPage>();

      repository.onSearch = (request) {
        if (request.query == 'banana') {
          return oldResponse.future;
        }

        return FoodSearchPage(
          results: [chicken],
        );
      };

      final oldSearch =
      cubit.updateQuery('banana');

      final oldCancellation =
          repository.requests.first.cancellation;

      await cubit.updateQuery('chicken');

      expect(oldCancellation, isNotNull);
      expect(
        oldCancellation!.isCancelled,
        isTrue,
      );

      oldResponse.complete(
        FoodSearchPage(
          results: [banana],
          nextCursor: secondPage,
        ),
      );

      await oldSearch;

      expect(cubit.state.query, 'chicken');
      expect(resultIds(), ['usda_104']);
      expect(cubit.state.hasMore, isFalse);
      expect(cubit.state.errorMessage, isNull);
    });

    // 18.
    test('category change cancels pending pagination', () async {
      final oldPage =
      Completer<FoodSearchPage>();

      repository.onSearch = (request) {
        if (request.category == 'Meat') {
          return FoodSearchPage(
            results: [chicken],
          );
        }

        if (request.page == 1) {
          return FoodSearchPage(
            results: [banana],
            nextCursor: secondPage,
          );
        }

        return oldPage.future;
      };

      await cubit.loadInitial();

      final loadingMore = cubit.loadMore();

      final pageCancellation =
          repository.requests.last.cancellation;

      await cubit.toggleCategory('Meat');

      expect(
        pageCancellation!.isCancelled,
        isTrue,
      );

      oldPage.complete(
        FoodSearchPage(
          results: [
            banana,
            driedBanana,
          ],
        ),
      );

      await loadingMore;

      expect(
        cubit.state.selectedCategory,
        'Meat',
      );

      expect(resultIds(), ['usda_104']);
      expect(cubit.state.isLoadingMore, isFalse);
      expect(cubit.state.hasMore, isFalse);
      expect(requestedPages(), [1, 2, 1]);
    });

    // 19.
    test('sorting and clearFilters reset pagination', () async {
      repository.onSearch = (request) {
        return FoodSearchPage(
          results: [banana],
          nextCursor: secondPage,
        );
      };

      await cubit.updateQuery('موز');

      await cubit.toggleCategory('Fruits');

      await cubit.selectSort(
        FoodSortBy.protein,
      );

      expect(
        cubit.state.sortBy,
        FoodSortBy.protein,
      );

      expect(
        repository.requests.last.cursor,
        isNull,
      );

      await cubit.clearFilters();

      expect(cubit.state.query, '');
      expect(cubit.state.selectedCategory, isNull);

      expect(
        cubit.state.sortBy,
        FoodSortBy.relevance,
      );

      expect(
        repository.requests.last.cursor,
        isNull,
      );

      expect(requestedPages(), [1, 1, 1, 1]);
    });

    // 20.
    test('closing cubit cancels pending request', () async {
      final pending =
      Completer<FoodSearchPage>();

      repository.onSearch = (request) {
        return pending.future;
      };

      final loading =
      cubit.updateQuery('banana');

      final cancellation =
          repository.requests.single.cancellation;

      await cubit.close();

      expect(cubit.isClosed, isTrue);
      expect(cancellation, isNotNull);
      expect(cancellation!.isCancelled, isTrue);

      pending.complete(
        FoodSearchPage(
          results: [banana],
        ),
      );

      await loading;
    });
  });
}
