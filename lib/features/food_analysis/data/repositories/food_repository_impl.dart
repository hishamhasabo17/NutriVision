
import 'package:dio/dio.dart';

import 'package:nutrivision/features/food_analysis/data/datasources/food_mock_datasource.dart';
import 'package:nutrivision/features/food_analysis/data/datasources/usda_remote_datasource.dart';
import 'package:nutrivision/features/food_analysis/data/datasources/open_food_facts_remote_datasource.dart';

import 'package:nutrivision/features/food_analysis/data/models/usda_food_model.dart';

import 'package:nutrivision/features/food_analysis/data/services/food_deduplication_service.dart';
import 'package:nutrivision/features/food_analysis/data/services/food_query_translation_service.dart';
import 'package:nutrivision/features/food_analysis/data/services/food_relevance_service.dart';
import 'package:nutrivision/features/food_analysis/data/services/featured_foods_service.dart';

import 'package:nutrivision/features/food_analysis/domain/entities/food_item_entity.dart';
import 'package:nutrivision/features/food_analysis/domain/entities/food_search_page.dart';
import 'package:nutrivision/features/food_analysis/domain/repositories/food_repository.dart';
import 'package:nutrivision/features/food_analysis/domain/repositories/manual_food_repository.dart';

/// Stores the exact continuation of a USDA search.
///
/// Keeping this private prevents presentation code
/// from modifying API pagination details.
class _UsdaSearchCursor extends FoodSearchCursor {
  final String originalQuery;
  final String? category;
  final FoodSortBy sortBy;

  final String effectiveQuery;

  final int nextPageNumber;

  final bool isFallback;

  final List<UsdaFoodModel> accumulatedFoods;

  _UsdaSearchCursor({
    required this.originalQuery,
    required this.category,
    required this.sortBy,
    required this.effectiveQuery,
    required this.nextPageNumber,
    required this.isFallback,
    required List<UsdaFoodModel> accumulatedFoods,
  }) : accumulatedFoods =
  List<UsdaFoodModel>.unmodifiable(
    accumulatedFoods,
  );

  bool matchesSearch({
    required String query,
    required String? category,
    required FoodSortBy sortBy,
  }) {
    return originalQuery == query &&
        this.category == category &&
        this.sortBy == sortBy;
  }
}

class FoodRepositoryImpl
    implements PaginatedFoodRepository {
  static const _pageSize = 50;

  final FoodMockDataSource mockDataSource;

  final UsdaRemoteDataSource? usdaRemoteDataSource;

  final OpenFoodFactsRemoteDataSource?
  openFoodFactsRemoteDataSource;

  final FeaturedFoodsService? featuredFoodsService;

  final ManualFoodRepository? manualFoodRepository;

  final String? Function()? currentManualUserId;

  const FoodRepositoryImpl({
    required this.mockDataSource,
    this.usdaRemoteDataSource,
    this.openFoodFactsRemoteDataSource,
    this.featuredFoodsService,
    this.manualFoodRepository,
    this.currentManualUserId,
  });

  // --------------------------------------------------
  // Popular categories.
  // --------------------------------------------------

  @override
  List<String> getPopularCategories() {
    return FoodMockDataSource.popularCategories;
  }

  // --------------------------------------------------
  // Food details.
  // --------------------------------------------------

  @override
  Future<FoodItemEntity?> getFoodById(
      String id,
      ) async {
    if (id.startsWith('manual_')) {
      final userId = currentManualUserId?.call();

      if (userId == null ||
          userId.trim().isEmpty) {
        return null;
      }

      final food =
      await manualFoodRepository?.getFoodById(id);

      _ensureManualUserUnchanged(userId);

      return food;
    }

    if (id.startsWith('usda_')) {
      return usdaRemoteDataSource?.getFoodById(id);
    }

    if (id.startsWith('off_')) {
      return getFoodByBarcode(
        id.substring(4),
      );
    }

    return mockDataSource.getFoodById(id);
  }

  // --------------------------------------------------
  // Barcode lookup.
  // --------------------------------------------------

  @override
  Future<FoodItemEntity?> getFoodByBarcode(
      String barcode,
      ) async {
    final remote = openFoodFactsRemoteDataSource;

    if (remote == null) {
      throw StateError(
        'Barcode lookup is not configured.',
      );
    }

    return remote.getProductByBarcode(
      barcode.trim(),
    );
  }

  // --------------------------------------------------
  // Unified non-paginated search.
  // --------------------------------------------------

  @override
  Future<List<FoodItemEntity>> searchFoods({
    String query = '',
    String? category,
    FoodSortBy sortBy = FoodSortBy.relevance,
  }) async {
    final userId = currentManualUserId?.call();

    final manualFoods = await _searchManualFoods(
      query: query,
      category: category,
      userId: userId,
    );

    _ensureManualUserUnchanged(userId);

    late final List<FoodItemEntity> existingFoods;

    try {
      existingFoods = await _searchExistingFoods(
        query: query,
        category: category,
        sortBy: sortBy,
      );
    } on DioException catch (error) {
      _ensureManualUserUnchanged(userId);

      if (manualFoods.isEmpty ||
          CancelToken.isCancel(error)) {
        rethrow;
      }

      return _mergeManualFoods(
        manualFoods: manualFoods,
        existingFoods: const [],
        sortBy: sortBy,
      );
    }

    _ensureManualUserUnchanged(userId);

    return _mergeManualFoods(
      manualFoods: manualFoods,
      existingFoods: existingFoods,
      sortBy: sortBy,
    );
  }

  // --------------------------------------------------
  // Existing non-paginated search.
  // Preserves backward compatibility.
  // --------------------------------------------------

  Future<List<FoodItemEntity>> _searchExistingFoods({
    String query = '',
    String? category,
    FoodSortBy sortBy = FoodSortBy.relevance,
  }) async {
    final trimmedQuery = query.trim();

    final translatedQuery =
    FoodQueryTranslationService.translate(
      trimmedQuery,
    );

    final normalizedCategory =
    _normalizeCategory(category);

    final hasCategory =
        normalizedCategory != null;

    final remote = usdaRemoteDataSource;

    // An empty search without category filters
    // displays the curated featured foods catalog.

    if (trimmedQuery.isEmpty && !hasCategory) {
      return _loadFeaturedFoods(
        sortBy: sortBy,
      );
    }

    // Preserve explicit mock mode for legacy
    // configurations and existing tests.

    if (remote == null) {
      return _searchMockFoods(
        query: translatedQuery,
        category: category,
        sortBy: sortBy,
      );
    }

    final effectiveQuery =
    trimmedQuery.isNotEmpty
        ? translatedQuery
        : category!.trim();

    final candidates = <UsdaFoodModel>[
      ...await remote.searchFoods(
        query: effectiveQuery,
        pageSize: _pageSize,
      ),
    ];

    List<UsdaFoodModel> matchingFoods() {
      return _filterUsdaFoods(
        candidates,
        query: translatedQuery,
        normalizedCategory: normalizedCategory,
      );
    }

    var filtered = matchingFoods();

    if (filtered.isEmpty &&
        trimmedQuery.isNotEmpty) {
      final fallback =
      _getFallbackQuery(translatedQuery);

      if (fallback != null) {
        candidates.addAll(
          await remote.searchFoods(
            query: fallback,
            pageSize: _pageSize,
          ),
        );

        filtered = matchingFoods();
      }
    }

    return _sortFoods(
      filtered,
      sortBy,
      query: effectiveQuery,
    );
  }

  // --------------------------------------------------
  // Unified paginated search.
  // --------------------------------------------------

  @override
  Future<FoodSearchPage> searchFoodsPage({
    String query = '',
    String? category,
    FoodSortBy sortBy = FoodSortBy.relevance,
    FoodSearchCursor? cursor,
    FoodSearchCancellation? cancellation,
  }) async {
    cancellation?.throwIfCancelled();

    final userId = currentManualUserId?.call();

    final manualFoods = await _searchManualFoods(
      query: query,
      category: category,
      userId: userId,
    );

    cancellation?.throwIfCancelled();

    _ensureManualUserUnchanged(userId);

    late final FoodSearchPage existingPage;

    try {
      existingPage =
      await _searchExistingFoodsPage(
        query: query,
        category: category,
        sortBy: sortBy,
        cursor: cursor,
        cancellation: cancellation,
      );
    } on DioException catch (error) {
      cancellation?.throwIfCancelled();

      _ensureManualUserUnchanged(userId);

      // Preserve existing pagination error handling.
      // Local fallback is only used on initial search.

      if (cursor != null ||
          manualFoods.isEmpty ||
          CancelToken.isCancel(error)) {
        rethrow;
      }

      return FoodSearchPage(
        results: _mergeManualFoods(
          manualFoods: manualFoods,
          existingFoods: const [],
          sortBy: sortBy,
        ),
      );
    }

    cancellation?.throwIfCancelled();

    _ensureManualUserUnchanged(userId);

    if (manualFoods.isEmpty) {
      return existingPage;
    }

    return FoodSearchPage(
      results: _mergeManualFoods(
        manualFoods: manualFoods,
        existingFoods: existingPage.results,
        sortBy: sortBy,
      ),

      nextCursor: existingPage.nextCursor,
    );
  }

  // --------------------------------------------------
  // Existing paginated search.
  // --------------------------------------------------

  Future<FoodSearchPage> _searchExistingFoodsPage({
    String query = '',
    String? category,
    FoodSortBy sortBy = FoodSortBy.relevance,
    FoodSearchCursor? cursor,
    FoodSearchCancellation? cancellation,
  }) async {
    cancellation?.throwIfCancelled();

    final trimmedQuery = query.trim();

    final translatedQuery =
    FoodQueryTranslationService.translate(
      trimmedQuery,
    );

    final normalizedCategory =
    _normalizeCategory(category);

    final remote = usdaRemoteDataSource;

    _UsdaSearchCursor? activeCursor;

    if (cursor != null) {
      if (cursor is! _UsdaSearchCursor) {
        throw ArgumentError(
          'Unsupported food search cursor.',
        );
      }

      if (!cursor.matchesSearch(
        query: trimmedQuery,
        category: normalizedCategory,
        sortBy: sortBy,
      )) {
        throw ArgumentError(
          'Search parameters changed. '
              'Start a new search without a cursor.',
        );
      }

      activeCursor = cursor;
    }

    // Featured foods are always a single-page result.

    if (trimmedQuery.isEmpty &&
        normalizedCategory == null) {
      if (activeCursor != null) {
        throw StateError(
          'Cannot continue a featured foods search.',
        );
      }

      final results = await _loadFeaturedFoods(
        sortBy: sortBy,
        cancellation: cancellation,
      );

      cancellation?.throwIfCancelled();

      return FoodSearchPage(
        results: results,
      );
    }

    // Preserve explicit mock mode.

    if (remote == null) {
      if (activeCursor != null) {
        throw StateError(
          'Cannot continue a non-paginated search.',
        );
      }

      final results = await _searchMockFoods(
        query: translatedQuery,
        category: category,
        sortBy: sortBy,
      );

      cancellation?.throwIfCancelled();

      return FoodSearchPage(
        results: results,
      );
    }

    // Keep retrieval and filtering queries separate.
    //
    // Retrieval may use a broader fallback.
    // Filtering always uses the full translated query.

    final initialEffectiveQuery =
    trimmedQuery.isNotEmpty
        ? translatedQuery
        : category!.trim();

    final effectiveQuery =
        activeCursor?.effectiveQuery ??
            initialEffectiveQuery;

    final pageNumber =
        activeCursor?.nextPageNumber ?? 1;

    final isFallback =
        activeCursor?.isFallback ?? false;

    final cancelToken = CancelToken();

    final detachCancellation =
    cancellation?.addListener(() {
      cancelToken.cancel(
        'Food search cancelled.',
      );
    });

    try {
      cancellation?.throwIfCancelled();

      final page = await remote.searchFoodsPage(
        query: effectiveQuery,
        pageNumber: pageNumber,
        pageSize: _pageSize,
        cancelToken: cancelToken,
      );

      cancellation?.throwIfCancelled();

      // Combine matching foods from all previous pages
      // with the newly loaded page.

      final candidates = <UsdaFoodModel>[
        ...?activeCursor?.accumulatedFoods,
        ...page.foods,
      ];

      final filtered = _filterUsdaFoods(
        candidates,
        query: translatedQuery,
        normalizedCategory: normalizedCategory,
      );

      // Sort the entire accumulated result set.

      final ranked = _sortFoods(
        filtered,
        sortBy,
        query: initialEffectiveQuery,
      );

      FoodSearchCursor? nextCursor;

      final nextPageNumber = page.nextPageNumber;

      if (nextPageNumber != null) {
        // Continue the same retrieval query.
        //
        // Empty filtered results do not mean that
        // the API has no more pages.

        nextCursor = _UsdaSearchCursor(
          originalQuery: trimmedQuery,
          category: normalizedCategory,
          sortBy: sortBy,
          effectiveQuery: effectiveQuery,
          nextPageNumber: nextPageNumber,
          isFallback: isFallback,
          accumulatedFoods: filtered,
        );
      } else if (!isFallback &&
          filtered.isEmpty &&
          trimmedQuery.isNotEmpty) {
        // Only switch to fallback after exhausting
        // the original query without any matches.

        final fallback =
        _getFallbackQuery(translatedQuery);

        if (fallback != null) {
          nextCursor = _UsdaSearchCursor(
            originalQuery: trimmedQuery,
            category: normalizedCategory,
            sortBy: sortBy,
            effectiveQuery: fallback,
            nextPageNumber: 1,
            isFallback: true,
            accumulatedFoods: filtered,
          );
        }
      }

      cancellation?.throwIfCancelled();

      return FoodSearchPage(
        results: ranked,
        nextCursor: nextCursor,
      );
    } catch (_) {
      // Expose a consistent cancellation exception
      // instead of leaking HTTP-specific errors.

      cancellation?.throwIfCancelled();

      rethrow;
    } finally {
      // Avoid keeping completed request listeners.

      detachCancellation?.call();
    }
  }

  // --------------------------------------------------
  // Featured foods.
  // --------------------------------------------------

  Future<List<FoodItemEntity>> _loadFeaturedFoods({
    required FoodSortBy sortBy,
    FoodSearchCancellation? cancellation,
  }) async {
    cancellation?.throwIfCancelled();

    final service = featuredFoodsService;

    // Preserve legacy behavior when the featured
    // foods service has not been configured.
    //
    // Once configured, service failures must never
    // silently fall back to mock data.

    if (service == null) {
      final foods = await _searchMockFoods(
        query: '',
        category: null,
        sortBy: sortBy,
      );

      cancellation?.throwIfCancelled();

      return foods;
    }

    final cancelToken = CancelToken();

    final detachCancellation =
    cancellation?.addListener(() {
      if (!cancelToken.isCancelled) {
        cancelToken.cancel(
          'Featured foods request cancelled.',
        );
      }
    });

    try {
      cancellation?.throwIfCancelled();

      final foods = await service.getFeaturedFoods(
        cancelToken: cancelToken,
      );

      cancellation?.throwIfCancelled();

      // Preserve the curated catalog order when
      // relevance sorting is selected.

      if (sortBy == FoodSortBy.relevance) {
        return List<FoodItemEntity>.unmodifiable(
          foods,
        );
      }

      // Apply the existing nutrition sorting logic.

      return _sortFoods(
        foods,
        sortBy,
        query: '',
      );
    } catch (_) {
      // Convert consumer cancellation to the
      // domain-level cancellation exception.

      cancellation?.throwIfCancelled();

      rethrow;
    } finally {
      // Remove the cancellation listener after
      // success, failure or cancellation.

      detachCancellation?.call();
    }
  }

  // --------------------------------------------------
  // Manual food integration.
  // --------------------------------------------------

  void _ensureManualUserUnchanged(
      String? userId,
      ) {
    if (currentManualUserId?.call() != userId) {
      throw StateError(
        'The active user session has changed.',
      );
    }
  }

  Future<List<FoodItemEntity>> _searchManualFoods({
    required String query,
    required String? category,
    required String? userId,
  }) async {
    final repository = manualFoodRepository;

    if (repository == null ||
        userId == null ||
        userId.trim().isEmpty) {
      return const [];
    }

    final normalizedQuery =
    query.trim().toLowerCase();

    final normalizedCategory =
    _normalizeCategory(category);

    // Preserve the curated featured foods catalog.

    if (normalizedQuery.isEmpty &&
        normalizedCategory == null) {
      return const [];
    }

    final translatedQuery =
    FoodQueryTranslationService.translate(
      query.trim(),
    ).trim().toLowerCase();

    final foods = await repository.getFoods();

    _ensureManualUserUnchanged(userId);

    return foods.where((food) {
      if (food.source != FoodSource.manual) {
        return false;
      }

      final foodName =
      food.name.trim().toLowerCase();

      final foodCategory =
      food.category.trim().toLowerCase();

      final matchesCategory =
          normalizedCategory == null ||
              foodCategory == normalizedCategory;

      if (!matchesCategory) {
        return false;
      }

      if (normalizedQuery.isEmpty) {
        return true;
      }

      return foodName.contains(normalizedQuery) ||
          foodCategory.contains(normalizedQuery) ||
          (translatedQuery.isNotEmpty &&
              foodName.contains(translatedQuery));
    }).toList();
  }

  // --------------------------------------------------
  // Merge manual foods with existing search results.
  // --------------------------------------------------

  List<FoodItemEntity> _mergeManualFoods({
    required List<FoodItemEntity> manualFoods,
    required List<FoodItemEntity> existingFoods,
    required FoodSortBy sortBy,
  }) {
    if (manualFoods.isEmpty) {
      return existingFoods;
    }

    final seenIds = <String>{};

    final merged = <FoodItemEntity>[
      ...manualFoods,
      ...existingFoods,
    ].where(
          (food) => seenIds.add(food.id),
    ).toList();

    if (sortBy == FoodSortBy.relevance) {
      return List<FoodItemEntity>.unmodifiable(
        merged,
      );
    }

    double nutrientValue(FoodItemEntity food) {
      final amount = food.defaultServingAmount;

      return switch (sortBy) {
        FoodSortBy.calories =>
            food.exactCaloriesForGrams(amount),

        FoodSortBy.protein =>
            food.exactProteinForGrams(amount),

        FoodSortBy.carbs =>
            food.exactCarbsForGrams(amount),

        FoodSortBy.fat =>
            food.exactFatForGrams(amount),

        FoodSortBy.relevance => 0.0,
      };
    }

    final indices = List<int>.generate(
      merged.length,
          (index) => index,
    );

    indices.sort((a, b) {
      final comparison =
      nutrientValue(merged[b]).compareTo(
        nutrientValue(merged[a]),
      );

      if (comparison != 0) {
        return comparison;
      }

      return a.compareTo(b);
    });

    return List<FoodItemEntity>.unmodifiable(
      indices.map(
            (index) => merged[index],
      ),
    );
  }

  // --------------------------------------------------
  // Shared search helpers.
  // --------------------------------------------------

  static String? _normalizeCategory(
      String? category,
      ) {
    final normalized =
    category?.trim().toLowerCase();

    if (normalized == null ||
        normalized.isEmpty) {
      return null;
    }

    return normalized;
  }

  static String? _getFallbackQuery(
      String translatedQuery,
      ) {
    final fallback =
    FoodRelevanceService.fallbackQuery(
      translatedQuery,
    );

    final normalizedOriginal =
    FoodRelevanceService.normalize(
      translatedQuery,
    );

    if (fallback.isEmpty ||
        fallback == normalizedOriginal) {
      return null;
    }

    return fallback;
  }

  List<UsdaFoodModel> _filterUsdaFoods(
      List<UsdaFoodModel> candidates, {
        required String query,
        required String? normalizedCategory,
      }) {
    final uniqueFoods =
    FoodDeduplicationService.deduplicate(
      candidates,
    );

    return uniqueFoods.where((food) {
      final matchesCategory =
          normalizedCategory == null ||
              food.category.trim().toLowerCase() ==
                  normalizedCategory;

      if (!matchesCategory) {
        return false;
      }

      if (query.trim().isEmpty) {
        return true;
      }

      return FoodRelevanceService.matches(
        food,
        query: query,
      );
    }).toList();
  }

  // --------------------------------------------------
  // Legacy mock search.
  // --------------------------------------------------

  Future<List<FoodItemEntity>> _searchMockFoods({
    required String query,
    required String? category,
    required FoodSortBy sortBy,
  }) async {
    final allFoods =
    await mockDataSource.getAllFoods();

    final normalizedQuery =
    query.trim().toLowerCase();

    final normalizedCategory =
    _normalizeCategory(category);

    final filtered = allFoods.where((food) {
      final matchesQuery =
          normalizedQuery.isEmpty ||
              food.name.toLowerCase().contains(
                normalizedQuery,
              ) ||
              food.category.toLowerCase().contains(
                normalizedQuery,
              ) ||
              food.preparation.toLowerCase().contains(
                normalizedQuery,
              ) ||
              FoodRelevanceService.matches(
                food,
                query: query,
              );

      final matchesCategory =
          normalizedCategory == null ||
              food.category.trim().toLowerCase() ==
                  normalizedCategory;

      return matchesQuery && matchesCategory;
    }).toList();

    return _sortFoods(
      filtered,
      sortBy,
      query: query,
    );
  }

  // --------------------------------------------------
  // Shared food sorting.
  // --------------------------------------------------

  List<FoodItemEntity> _sortFoods(
      List<FoodItemEntity> foods,
      FoodSortBy sortBy, {
        required String query,
      }) {
    final ranked =
    FoodRelevanceService.rank(
      foods,
      query: query,
    );

    if (sortBy == FoodSortBy.relevance) {
      return ranked;
    }

    final indices = List<int>.generate(
      ranked.length,
          (index) => index,
    );

    double nutrientValue(
        FoodItemEntity food,
        ) {
      switch (sortBy) {
        case FoodSortBy.calories:
          return food.exactCaloriesForGrams(
            food.defaultServingAmount,
          );

        case FoodSortBy.protein:
          return food.exactProteinForGrams(
            food.defaultServingAmount,
          );

        case FoodSortBy.carbs:
          return food.exactCarbsForGrams(
            food.defaultServingAmount,
          );

        case FoodSortBy.fat:
          return food.exactFatForGrams(
            food.defaultServingAmount,
          );

        case FoodSortBy.relevance:
          return 0;
      }
    }

    indices.sort((a, b) {
      final comparison =
      nutrientValue(ranked[b]).compareTo(
        nutrientValue(ranked[a]),
      );

      if (comparison != 0) {
        return comparison;
      }

      // Keep relevance order when values are equal.

      return a.compareTo(b);
    });

    return indices
        .map((index) => ranked[index])
        .toList();
  }
}
