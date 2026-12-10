import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'package:nutrivision/core/di/injection_container.dart';
import 'package:nutrivision/core/routes/app_routes.dart';
import 'package:nutrivision/core/theme/app_theme_colors.dart';

import 'package:nutrivision/core/widgets/app_back_button.dart';
import 'package:nutrivision/core/widgets/nutri_bottom_nav_bar.dart';
import 'package:nutrivision/core/widgets/nutri_state_views.dart';

import 'package:nutrivision/features/food_analysis/domain/entities/food_item_entity.dart';

import 'package:nutrivision/features/food_analysis/presentation/cubit/search_food_cubit.dart';
import 'package:nutrivision/features/food_analysis/presentation/cubit/search_food_state.dart';

import 'package:nutrivision/features/food_analysis/presentation/widgets/food_result_card.dart';
import 'package:nutrivision/features/food_analysis/presentation/widgets/food_search_bar.dart';
import 'package:nutrivision/features/food_analysis/presentation/widgets/selectable_filter_chip.dart';

import 'package:nutrivision/features/food_analysis/presentation/localization/food_localization.dart';

import 'package:nutrivision/l10n/app_localizations.dart';
import 'package:nutrivision/core/routes/bottom_navigation_handler.dart';
class SearchFoodScreen extends StatelessWidget {
  final String? targetMealId;

  const SearchFoodScreen({
    super.key,
    this.targetMealId,
  });

  @override
  Widget build(BuildContext context) {
    return BlocProvider<SearchFoodCubit>(
      create: (_) =>
      sl<SearchFoodCubit>()..loadInitial(),
      child: _SearchFoodView(
        targetMealId: targetMealId,
      ),
    );
  }
}

class _SearchFoodView extends StatefulWidget {
  final String? targetMealId;

  const _SearchFoodView({
    this.targetMealId,
  });

  @override
  State<_SearchFoodView> createState() =>
      _SearchFoodViewState();
}

class _SearchFoodViewState
    extends State<_SearchFoodView> {
  static const double _paginationThreshold = 350;

  final TextEditingController _searchController =
  TextEditingController();

  final ScrollController _scrollController =
  ScrollController();

  bool _isOpeningManualFood = false;

  // --------------------------------------------------
  // Scroll management.
  // --------------------------------------------------

  void _resetScrollPosition() {
    if (_scrollController.hasClients) {
      _scrollController.jumpTo(0);
    }
  }

  bool _handleScrollNotification(
      ScrollNotification notification,
      ) {
    // Ignore horizontal filter-chip scrolling
    // and notifications from nested scrollables.

    if (notification.depth != 0 ||
        notification.metrics.axis != Axis.vertical) {
      return false;
    }

    if (notification is! ScrollUpdateNotification) {
      return false;
    }

    // Only react when scrolling towards the
    // end of the vertical result list.

    final delta = notification.scrollDelta ?? 0;

    if (delta <= 0) {
      return false;
    }

    if (notification.metrics.extentAfter >
        _paginationThreshold) {
      return false;
    }

    final cubit = context.read<SearchFoodCubit>();

    final state = cubit.state;

    // Do not automatically retry failed requests.
    // Do not auto-request pages from an empty list.

    if (!state.canLoadMore ||
        state.loadMoreError != null ||
        state.results.isEmpty) {
      return false;
    }

    cubit.loadMore();

    return false;
  }

  // --------------------------------------------------
  // Search and filter actions.
  // --------------------------------------------------

  void _updateQuery(String query) {
    context
        .read<SearchFoodCubit>()
        .updateQuery(query);

    _resetScrollPosition();
  }

  void _clearSearch() {
    _searchController.clear();

    _updateQuery('');
  }

  void _toggleCategory(String category) {
    context
        .read<SearchFoodCubit>()
        .toggleCategory(category);

    _resetScrollPosition();
  }

  void _selectSort(FoodSortBy sortBy) {
    final cubit = context.read<SearchFoodCubit>();

    final previousSort = cubit.state.sortBy;

    cubit.selectSort(sortBy);

    if (previousSort != sortBy) {
      _resetScrollPosition();
    }
  }

  void _clearFilters() {
    _searchController.clear();

    FocusScope.of(context).unfocus();

    context
        .read<SearchFoodCubit>()
        .clearFilters();

    _resetScrollPosition();
  }

  void _retrySearch() {
    context
        .read<SearchFoodCubit>()
        .loadInitial();

    _resetScrollPosition();
  }

  void _loadMoreFoods() {
    final cubit = context.read<SearchFoodCubit>();

    if (!cubit.state.canLoadMore ||
        cubit.state.loadMoreError != null) {
      return;
    }

    cubit.loadMore();
  }

  void _retryLoadMore() {
    context
        .read<SearchFoodCubit>()
        .retryLoadMore();
  }

  // --------------------------------------------------
  // Food navigation.
  // --------------------------------------------------

  void _openFoodDetails(
      FoodItemEntity food,
      ) {
    FocusScope.of(context).unfocus();

    Navigator.pushNamed(
      context,
      AppRoutes.foodDetails,
      arguments: FoodDetailsArgs(
        foodId: food.id,
        initialFood: food,
        targetMealId: widget.targetMealId,
      ),
    );
  }

  void _openBarcodeLookup() {
    FocusScope.of(context).unfocus();

    Navigator.pushNamed(
      context,
      AppRoutes.barcodeLookup,
      arguments: BarcodeLookupArgs(
        targetMealId: widget.targetMealId,
      ),
    );
  }

  // --------------------------------------------------
  // Manual food entry navigation.
  // --------------------------------------------------

  Future<void> _openManualFoodEntry() async {
    if (_isOpeningManualFood) {
      return;
    }

    final cubit = context.read<SearchFoodCubit>();

    FocusScope.of(context).unfocus();

    setState(() {
      _isOpeningManualFood = true;
    });

    try {
      final wasSaved = await Navigator.pushNamed<bool>(
        context,
        AppRoutes.manualFoodEntry,
        arguments: ManualFoodEntryArgs(
          targetMealId: widget.targetMealId,
        ),
      );

      if (!mounted || cubit.isClosed) {
        return;
      }

      // A cancelled manual entry does not require
      // another search request.

      if (wasSaved != true) {
        return;
      }

      // Refresh the current search without resetting
      // the query, category or selected sorting.

      _resetScrollPosition();

      await cubit.loadInitial();
    } finally {
      if (mounted) {
        setState(() {
          _isOpeningManualFood = false;
        });
      }
    }
  }

  // --------------------------------------------------
// Centralized bottom navigation.
// --------------------------------------------------

  void _handleNavTab(
      BuildContext context,
      NutriNavTab tab,
      ) {
    BottomNavigationHandler.onTabSelected(
      context,
      tab,
    );
  }

  // --------------------------------------------------
  // Localization helpers.
  // --------------------------------------------------

  bool get _isArabic =>
      Localizations.localeOf(context)
          .languageCode ==
          'ar';

  bool _hasActiveFilters(
      SearchFoodState state,
      ) {
    return state.query.trim().isNotEmpty ||
        state.selectedCategory != null ||
        state.sortBy != FoodSortBy.relevance;
  }

  String _localizedError(
      AppLocalizations l10n,
      String? message,
      ) {
    return switch (message) {
      'Failed to load foods. Please try again.' =>
      l10n.failedToLoadFoods,

      'Unable to search foods right now.' =>
      l10n.unableToSearchFoods,

      'Unable to filter by category.' =>
      l10n.unableToFilterFoods,

      'Unable to sort foods.' =>
      l10n.unableToSortFoods,

      _ => l10n.error,
    };
  }

  // --------------------------------------------------
  // Manual food entry button.
  // --------------------------------------------------

  Widget _buildManualFoodButton(
      AppLocalizations l10n,
      ) {
    return SizedBox(
      width: double.infinity,
      child: OutlinedButton.icon(
        key: const ValueKey(
          'search_manual_food_button',
        ),
        onPressed: _isOpeningManualFood
            ? null
            : _openManualFoodEntry,
        icon: const Icon(
          Icons.add_circle_outline_rounded,
          size: 21,
        ),
        label: Text(
          l10n.manualFoodAddAction,
          textAlign: TextAlign.center,
          style: const TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w700,
          ),
        ),
        style: OutlinedButton.styleFrom(
          foregroundColor: context.nutriPrimary,
          side: BorderSide(
            color: context.nutriPrimary,
          ),
          minimumSize: const Size(0, 48),
          padding: const EdgeInsets.symmetric(
            horizontal: 14,
            vertical: 12,
          ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
        ),
      ),
    );
  }

  // --------------------------------------------------
  // Header.
  // --------------------------------------------------

  Widget _buildHeader(
      BuildContext context,
      SearchFoodState state,
      AppLocalizations l10n,
      ) {
    return Column(
      crossAxisAlignment:
      CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            const AppBackButton(),

            const SizedBox(width: 12),

            Expanded(
              child: Text(
                l10n.searchFood,
                textAlign: TextAlign.start,
                style: TextStyle(
                  fontSize: 24,
                  fontWeight: FontWeight.w800,
                  color: context.nutriTextPrimary,
                ),
              ),
            ),

            const SizedBox(width: 8),

            Material(
              color: context.nutriIconTint,
              borderRadius:
              BorderRadius.circular(14),
              child: IconButton(
                tooltip: l10n.scanBarcode,
                onPressed: _openBarcodeLookup,
                icon: Icon(
                  Icons.qr_code_scanner_rounded,
                  size: 24,
                  color: Theme.of(context)
                      .colorScheme
                      .primary,
                ),
              ),
            ),
          ],
        ),

        const SizedBox(height: 14),

        FoodSearchBar(
          controller: _searchController,
          onChanged: _updateQuery,
          onClear: _clearSearch,
        ),

        const SizedBox(height: 12),

        _buildManualFoodButton(l10n),

        const SizedBox(height: 14),

        Text(
          l10n.popularCategories,
          textAlign: TextAlign.start,
          style: TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w800,
            color: context.nutriTextPrimary,
          ),
        ),

        const SizedBox(height: 14),

        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: state.categories.map((category) {
            return SelectableFilterChip(
              label: FoodLocalization.category(
                l10n,
                category,
              ),
              isSelected:
              state.selectedCategory == category,
              onTap: () => _toggleCategory(category),
            );
          }).toList(),
        ),

        const SizedBox(height: 14),

        _buildSortingFilters(
          state,
          l10n,
        ),

        const SizedBox(height: 14),
      ],
    );
  }

  // --------------------------------------------------
  // Sorting filters.
  // --------------------------------------------------

  Widget _buildSortingFilters(
      SearchFoodState state,
      AppLocalizations l10n,
      ) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          SelectableFilterChip(
            label: _isArabic
                ? 'الأكثر صلة'
                : 'Relevance',
            isSelected:
            state.sortBy == FoodSortBy.relevance,
            onTap: () => _selectSort(
              FoodSortBy.relevance,
            ),
          ),

          const SizedBox(width: 6),

          SelectableFilterChip(
            label: l10n.calories,
            isSelected:
            state.sortBy == FoodSortBy.calories,
            onTap: () => _selectSort(
              FoodSortBy.calories,
            ),
          ),

          const SizedBox(width: 6),

          SelectableFilterChip(
            label: l10n.protein,
            isSelected:
            state.sortBy == FoodSortBy.protein,
            onTap: () => _selectSort(
              FoodSortBy.protein,
            ),
          ),

          const SizedBox(width: 6),

          SelectableFilterChip(
            label: l10n.carbs,
            isSelected:
            state.sortBy == FoodSortBy.carbs,
            onTap: () => _selectSort(
              FoodSortBy.carbs,
            ),
          ),

          const SizedBox(width: 6),

          SelectableFilterChip(
            label: l10n.fat,
            isSelected:
            state.sortBy == FoodSortBy.fat,
            onTap: () => _selectSort(
              FoodSortBy.fat,
            ),
          ),
        ],
      ),
    );
  }

  // --------------------------------------------------
  // Loaded results counter and clear filters.
  // --------------------------------------------------

  Widget _buildResultsHeader(
      BuildContext context,
      SearchFoodState state,
      AppLocalizations l10n,
      ) {
    final locale =
    Localizations.localeOf(context).toString();

    final count = FoodLocalization.formatNutrient(
      state.results.length,
      locale,
    );

    final countLabel = _isArabic
        ? 'النتائج المحملة: $count'
        : 'Loaded results: $count';

    return Padding(
      padding: const EdgeInsets.only(
        bottom: 10,
      ),
      child: Row(
        children: [
          Expanded(
            child: Text(
              countLabel,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: context.nutriTextSecondary,
              ),
            ),
          ),

          if (_hasActiveFilters(state))
            TextButton.icon(
              key: const ValueKey(
                'search_clear_filters',
              ),
              onPressed: _clearFilters,
              icon: const Icon(
                Icons.filter_alt_off_outlined,
                size: 17,
              ),
              label: Text(
                l10n.clearFilters,
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
        ],
      ),
    );
  }

  // --------------------------------------------------
  // Main loading state.
  // --------------------------------------------------

  Widget _buildInitialLoading() {
    return const Padding(
      padding: EdgeInsets.symmetric(
        vertical: 12,
      ),
      child: NutriLoadingState(),
    );
  }

  // --------------------------------------------------
  // Main search error.
  // --------------------------------------------------

  Widget _buildInitialError(
      SearchFoodState state,
      AppLocalizations l10n,
      ) {
    return NutriErrorState(
      message: _localizedError(
        l10n,
        state.errorMessage,
      ),
      onRetry: _retrySearch,
    );
  }

  // --------------------------------------------------
  // True empty state.
  // --------------------------------------------------

  Widget _buildEmptyState(
      AppLocalizations l10n,
      ) {
    return Column(
      crossAxisAlignment:
      CrossAxisAlignment.stretch,
      children: [
        NutriEmptyState(
          emoji: '🔍',
          title: l10n.noFoodsFound,
          message: l10n.noFoodsFoundMessage,
          actionLabel: l10n.clearFilters,
          onAction: _clearFilters,
        ),

        const SizedBox(height: 12),

        OutlinedButton.icon(
          key: const ValueKey(
            'search_empty_manual_food_button',
          ),
          onPressed: _isOpeningManualFood
              ? null
              : _openManualFoodEntry,
          icon: const Icon(
            Icons.add_circle_outline_rounded,
          ),
          label: Text(
            l10n.manualFoodAddAction,
          ),
          style: OutlinedButton.styleFrom(
            minimumSize: const Size(0, 48),
            foregroundColor: context.nutriPrimary,
            side: BorderSide(
              color: context.nutriPrimary,
            ),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
            ),
          ),
        ),
      ],
    );
  }

  // --------------------------------------------------
  // Continuation state when no matching food
  // has been loaded yet.
  // --------------------------------------------------

  Widget _buildContinueSearching(
      BuildContext context,
      SearchFoodState state,
      AppLocalizations l10n,
      ) {
    return Container(
      key: const ValueKey(
        'search_continue_state',
      ),
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: context.nutriSurface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: context.nutriBorder,
        ),
      ),
      child: Column(
        children: [
          Icon(
            Icons.manage_search_rounded,
            size: 44,
            color: context.nutriPrimary,
          ),

          const SizedBox(height: 12),

          Text(
            _isArabic
                ? 'لم نجد نتائج مطابقة حتى الآن'
                : 'No matching foods yet',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 17,
              fontWeight: FontWeight.w700,
              color: context.nutriTextPrimary,
            ),
          ),

          const SizedBox(height: 8),

          Text(
            _isArabic
                ? 'لا تزال هناك صفحات إضافية يمكن البحث فيها.'
                : 'More pages are available to search.',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 13,
              height: 1.5,
              color: context.nutriTextSecondary,
            ),
          ),

          const SizedBox(height: 16),

          if (state.isLoadingMore)
            _buildLoadingMore(
              context,
            )
          else if (state.loadMoreError != null)
            _buildLoadMoreError(
              context,
              l10n,
            )
          else
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                key: const ValueKey(
                  'search_continue_button',
                ),
                onPressed: state.canLoadMore
                    ? _loadMoreFoods
                    : null,
                icon: const Icon(
                  Icons.search_rounded,
                ),
                label: Text(
                  _isArabic
                      ? 'متابعة البحث'
                      : 'Continue Searching',
                ),
              ),
            ),

          const SizedBox(height: 6),

          TextButton(
            onPressed: _clearFilters,
            child: Text(
              l10n.clearFilters,
            ),
          ),
        ],
      ),
    );
  }

  // --------------------------------------------------
  // Loading more indicator.
  // --------------------------------------------------

  Widget _buildLoadingMore(
      BuildContext context,
      ) {
    return Padding(
      key: const ValueKey(
        'search_loading_more',
      ),
      padding: const EdgeInsets.symmetric(
        vertical: 18,
      ),
      child: Row(
        mainAxisAlignment:
        MainAxisAlignment.center,
        children: [
          SizedBox(
            width: 20,
            height: 20,
            child: CircularProgressIndicator(
              strokeWidth: 2.3,
              color: context.nutriPrimary,
            ),
          ),

          const SizedBox(width: 12),

          Flexible(
            child: Text(
              _isArabic
                  ? 'جارٍ تحميل المزيد من الأطعمة...'
                  : 'Loading more foods...',
              style: TextStyle(
                fontSize: 13,
                color: context.nutriTextSecondary,
              ),
            ),
          ),
        ],
      ),
    );
  }

  // --------------------------------------------------
  // Load more error.
  // Existing results remain visible.
  // --------------------------------------------------

  Widget _buildLoadMoreError(
      BuildContext context,
      AppLocalizations l10n,
      ) {
    final errorColor =
        Theme.of(context).colorScheme.error;

    return Container(
      key: const ValueKey(
        'search_load_more_error',
      ),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: context.nutriSurface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: context.nutriBorder,
        ),
      ),
      child: Column(
        children: [
          Row(
            crossAxisAlignment:
            CrossAxisAlignment.start,
            children: [
              Icon(
                Icons.error_outline_rounded,
                color: errorColor,
                size: 22,
              ),

              const SizedBox(width: 10),

              Expanded(
                child: Text(
                  _isArabic
                      ? 'تعذر تحميل المزيد من الأطعمة. حاول مرة أخرى.'
                      : 'Unable to load more foods. Please try again.',
                  style: TextStyle(
                    fontSize: 13,
                    height: 1.4,
                    color: context.nutriTextSecondary,
                  ),
                ),
              ),
            ],
          ),

          const SizedBox(height: 10),

          SizedBox(
            width: double.infinity,
            child: OutlinedButton.icon(
              key: const ValueKey(
                'search_retry_load_more',
              ),
              onPressed: _retryLoadMore,
              icon: const Icon(
                Icons.refresh_rounded,
                size: 19,
              ),
              label: Text(
                l10n.retry,
              ),
            ),
          ),
        ],
      ),
    );
  }

  // --------------------------------------------------
  // Pagination footer for non-empty results.
  // --------------------------------------------------

  Widget _buildPaginationFooter(
      BuildContext context,
      SearchFoodState state,
      AppLocalizations l10n,
      ) {
    if (state.isLoadingMore) {
      return _buildLoadingMore(
        context,
      );
    }

    if (state.loadMoreError != null) {
      return _buildLoadMoreError(
        context,
        l10n,
      );
    }

    if (state.hasMore) {
      return Padding(
        padding: const EdgeInsets.symmetric(
          vertical: 8,
        ),
        child: SizedBox(
          width: double.infinity,
          child: OutlinedButton.icon(
            key: const ValueKey(
              'search_load_more_button',
            ),
            onPressed: state.canLoadMore
                ? _loadMoreFoods
                : null,
            icon: const Icon(
              Icons.expand_more_rounded,
            ),
            label: Text(
              _isArabic
                  ? 'تحميل المزيد'
                  : 'Load More',
            ),
          ),
        ),
      );
    }

    return Padding(
      key: const ValueKey(
        'search_end_of_results',
      ),
      padding: const EdgeInsets.symmetric(
        vertical: 16,
      ),
      child: Row(
        mainAxisAlignment:
        MainAxisAlignment.center,
        children: [
          Icon(
            Icons.check_circle_outline_rounded,
            size: 17,
            color: context.nutriTextSecondary,
          ),

          const SizedBox(width: 8),

          Flexible(
            child: Text(
              _isArabic
                  ? 'تم الوصول إلى نهاية النتائج'
                  : 'End of results',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 12,
                color: context.nutriTextSecondary,
              ),
            ),
          ),
        ],
      ),
    );
  }

  // --------------------------------------------------
  // Results slivers.
  // --------------------------------------------------

  List<Widget> _buildResultsSlivers(
      BuildContext context,
      SearchFoodState state,
      AppLocalizations l10n,
      ) {
    const horizontalPadding =
    EdgeInsets.symmetric(
      horizontal: 20,
    );

    // Initial loading.

    if (state.isLoading &&
        state.results.isEmpty) {
      return [
        SliverPadding(
          padding: horizontalPadding,
          sliver: SliverToBoxAdapter(
            child: _buildInitialLoading(),
          ),
        ),
      ];
    }

    // Initial search failure.

    if (state.errorMessage != null) {
      return [
        SliverPadding(
          padding: horizontalPadding,
          sliver: SliverToBoxAdapter(
            child: _buildInitialError(
              state,
              l10n,
            ),
          ),
        ),
      ];
    }

    // No results loaded yet.

    if (state.results.isEmpty) {
      // More pages may still contain matches.

      if (state.hasMore ||
          state.isLoadingMore ||
          state.loadMoreError != null) {
        return [
          SliverPadding(
            padding: horizontalPadding,
            sliver: SliverToBoxAdapter(
              child: _buildContinueSearching(
                context,
                state,
                l10n,
              ),
            ),
          ),
        ];
      }

      // Search finished without any matches.

      return [
        SliverPadding(
          padding: horizontalPadding,
          sliver: SliverToBoxAdapter(
            child: _buildEmptyState(
              l10n,
            ),
          ),
        ),
      ];
    }

    // Existing results remain visible while
    // loading or retrying an additional page.

    return [
      SliverPadding(
        padding: horizontalPadding,
        sliver: SliverToBoxAdapter(
          child: _buildResultsHeader(
            context,
            state,
            l10n,
          ),
        ),
      ),

      SliverPadding(
        padding: horizontalPadding,
        sliver: SliverList.separated(
          itemCount: state.results.length,
          separatorBuilder: (_, _) =>
          const SizedBox(height: 14),
          itemBuilder: (context, index) {
            final food = state.results[index];

            return FoodResultCard(
              key: ValueKey(food.id),
              food: food,
              activeSort: state.sortBy,
              onTap: () => _openFoodDetails(food),
            );
          },
        ),
      ),

      SliverPadding(
        padding: const EdgeInsets.fromLTRB(
          20,
          12,
          20,
          0,
        ),
        sliver: SliverToBoxAdapter(
          child: _buildPaginationFooter(
            context,
            state,
            l10n,
          ),
        ),
      ),
    ];
  }

  // --------------------------------------------------
  // Dispose controllers.
  // --------------------------------------------------

  @override
  void dispose() {
    _searchController.dispose();

    _scrollController.dispose();

    super.dispose();
  }

  // --------------------------------------------------
  // Main screen.
  // --------------------------------------------------

  @override
  Widget build(BuildContext context) {
    final l10n =
    AppLocalizations.of(context);

    final bottomInset =
        MediaQuery.paddingOf(context).bottom;
    final showBottomNavigation =
    BottomNavigationHandler.canNavigate(context);

    return Scaffold(
      backgroundColor: context.nutriBackground,
      body: SafeArea(
        bottom: false,
        child: Stack(
          children: [
            BlocBuilder<
                SearchFoodCubit,
                SearchFoodState>(
              builder: (context, state) {
                return NotificationListener<
                    ScrollNotification>(
                  onNotification:
                  _handleScrollNotification,
                  child: CustomScrollView(
                    controller: _scrollController,
                    keyboardDismissBehavior:
                    ScrollViewKeyboardDismissBehavior
                        .onDrag,
                    slivers: [
                      // Search header and filters.

                      SliverPadding(
                        padding:
                        const EdgeInsets.fromLTRB(
                          20,
                          12,
                          20,
                          0,
                        ),
                        sliver: SliverToBoxAdapter(
                          child: _buildHeader(
                            context,
                            state,
                            l10n,
                          ),
                        ),
                      ),

                      // Loading, errors, empty state,
                      // food results and pagination.

                      ..._buildResultsSlivers(
                        context,
                        state,
                        l10n,
                      ),

                      // Protect the last item and
                      // pagination controls from
                      // the floating bottom navigation.

                      SliverToBoxAdapter(
                        child: SizedBox(
                          height: showBottomNavigation
                              ? 108 + bottomInset
                              : 24 + bottomInset,
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),

            // Centralized bottom navigation.

            if (showBottomNavigation)
              Positioned(
                left: 20,
                right: 20,
                bottom: bottomInset + 16,
                child: NutriBottomNavBar(
                  activeTab: NutriNavTab.meals,
                  onTabSelected: (tab) =>
                      _handleNavTab(
                        context,
                        tab,
                      ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
