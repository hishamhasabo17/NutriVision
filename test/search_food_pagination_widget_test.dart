
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:nutrivision/core/di/injection_container.dart';
import 'package:nutrivision/core/routes/app_routes.dart';
import 'package:nutrivision/core/theme/dark_theme.dart';
import 'package:nutrivision/core/theme/light_theme.dart';

import 'package:nutrivision/features/food_analysis/domain/entities/food_item_entity.dart';
import 'package:nutrivision/features/food_analysis/domain/entities/food_search_page.dart';
import 'package:nutrivision/features/food_analysis/domain/usecases/search_foods_usecase.dart';

import 'package:nutrivision/features/food_analysis/presentation/cubit/search_food_cubit.dart';
import 'package:nutrivision/features/food_analysis/presentation/screens/search_food_screen.dart';
import 'package:nutrivision/features/food_analysis/presentation/widgets/food_result_card.dart';

import 'package:nutrivision/l10n/app_localizations.dart';

import 'search_food_pagination_cubit_test.dart'
    show
    TestPaginatedFoodRepository,
    TestSearchCursor,
    makeFood;

const _loadMoreKey = ValueKey(
  'search_load_more_button',
);

const _loadingMoreKey = ValueKey(
  'search_loading_more',
);

const _retryMoreKey = ValueKey(
  'search_retry_load_more',
);

const _loadMoreErrorKey = ValueKey(
  'search_load_more_error',
);

const _continueKey = ValueKey(
  'search_continue_button',
);

const _continueStateKey = ValueKey(
  'search_continue_state',
);

const _clearFiltersKey = ValueKey(
  'search_clear_filters',
);

const _endResultsKey = ValueKey(
  'search_end_of_results',
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late TestPaginatedFoodRepository repository;

  late SearchFoodCubit cubit;

  late RouteSettings? lastRoute;

  final banana = makeFood(
    id: 'usda_101',
    name: 'Bananas, raw',
  );

  final driedBanana = makeFood(
    id: 'usda_102',
    name: 'Bananas, dried',
    calories: 336,
  );

  final chicken = makeFood(
    id: 'usda_103',
    name: 'Chicken breast',
    category: 'Meat',
    calories: 165,
    protein: 31,
  );

  final manyFoods = List<FoodItemEntity>.generate(
    18,
        (index) => makeFood(
      id: 'usda_scroll_$index',
      name: 'Banana item ${index + 1}',
    ),
  );

  const secondPage = TestSearchCursor(2);

  const thirdPage = TestSearchCursor(3);

  setUp(() async {
    await sl.reset();

    repository =
        TestPaginatedFoodRepository();

    lastRoute = null;

    cubit = SearchFoodCubit(
      searchFoodsUseCase:
      SearchFoodsUseCase(repository),
      foodRepository: repository,
      debounceDuration: Duration.zero,
    );

    sl.registerFactory<SearchFoodCubit>(
          () => cubit,
    );
  });

  tearDown(() async {
    if (!cubit.isClosed) {
      await cubit.close();
    }

    await sl.reset();
  });

  Future<void> mountScreen(
      WidgetTester tester, {
        Locale locale = const Locale('en'),
        ThemeMode themeMode = ThemeMode.light,
        String? targetMealId,
      }) async {
    tester.view.physicalSize =
    const Size(440, 956);

    tester.view.devicePixelRatio = 1.0;

    addTearDown(
      tester.view.resetPhysicalSize,
    );

    addTearDown(
      tester.view.resetDevicePixelRatio,
    );

    await tester.pumpWidget(
      MaterialApp(
        theme: LightTheme.theme,
        darkTheme: DarkTheme.theme,
        themeMode: themeMode,

        locale: locale,

        localizationsDelegates:
        AppLocalizations.localizationsDelegates,

        supportedLocales:
        AppLocalizations.supportedLocales,

        home: SearchFoodScreen(
          targetMealId: targetMealId,
        ),

        // Capture route arguments without starting
        // unrelated screens or Firebase services.
        onGenerateRoute: (settings) {
          lastRoute = settings;

          return MaterialPageRoute<void>(
            settings: settings,
            builder: (_) => const Scaffold(
              body: Center(
                child: Text(
                  'Test destination',
                ),
              ),
            ),
          );
        },
      ),
    );

    await tester.pumpAndSettle();
  }

  Finder verticalScrollView() {
    return find.byType(CustomScrollView);
  }

  ScrollController scrollController(
      WidgetTester tester,
      ) {
    return tester
        .widget<CustomScrollView>(
      verticalScrollView(),
    )
        .controller!;
  }

  Future<void> tapVisible(
      WidgetTester tester,
      Finder finder,
      ) async {
    expect(finder, findsOneWidget);

    await tester.ensureVisible(finder);

    await tester.pump();

    await tester.tap(finder);

    // Avoid pumpAndSettle here because loading
    // indicators may remain active.
    await tester.pump();
  }

  void configureTwoPages() {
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
  }

  List<int> requestedPages() {
    return repository.requests
        .map((request) => request.page)
        .toList();
  }

  List<String> resultIds() {
    return cubit.state.results
        .map((food) => food.id)
        .toList();
  }

  group('Search Food pagination UI', () {
    // ------------------------------------------------
    // TEST 1
    // ------------------------------------------------

    testWidgets(
      'shows first page, result counter and Load More',
          (tester) async {
        configureTwoPages();

        await mountScreen(tester);

        expect(
          find.text('Loaded results: 1'),
          findsOneWidget,
        );

        expect(
          find.byKey(
            ValueKey(banana.id),
          ),
          findsOneWidget,
        );

        expect(
          find.byKey(_loadMoreKey),
          findsOneWidget,
        );

        expect(
          requestedPages(),
          [1],
        );

        expect(
          tester.takeException(),
          isNull,
        );
      },
    );

    // ------------------------------------------------
    // TEST 2
    // ------------------------------------------------

    testWidgets(
      'Load More button loads next page',
          (tester) async {
        configureTwoPages();

        await mountScreen(tester);

        await tapVisible(
          tester,
          find.byKey(_loadMoreKey),
        );

        await tester.pumpAndSettle();

        expect(
          requestedPages(),
          [1, 2],
        );

        expect(
          resultIds(),
          [
            banana.id,
            driedBanana.id,
          ],
        );

        expect(
          find.text('Loaded results: 2'),
          findsOneWidget,
        );

        expect(
          find.byKey(_loadMoreKey),
          findsNothing,
        );
      },
    );

    // ------------------------------------------------
    // TEST 3
    // ------------------------------------------------

    testWidgets(
      'loading next page preserves current food cards',
          (tester) async {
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

        await mountScreen(tester);

        await tapVisible(
          tester,
          find.byKey(_loadMoreKey),
        );

        await tester.pump(
          const Duration(milliseconds: 100),
        );

        expect(
          cubit.state.isLoadingMore,
          isTrue,
        );

        expect(
          find.byKey(
            ValueKey(banana.id),
          ),
          findsOneWidget,
        );

        expect(
          find.byKey(_loadingMoreKey),
          findsOneWidget,
        );

        expect(
          find.text('Loading more foods...'),
          findsOneWidget,
        );

        expect(
          find.byKey(_loadMoreKey),
          findsNothing,
        );

        pending.complete(
          FoodSearchPage(
            results: [
              banana,
              driedBanana,
            ],
          ),
        );

        await tester.pumpAndSettle();

        expect(
          cubit.state.isLoadingMore,
          isFalse,
        );

        expect(
          find.byKey(_loadingMoreKey),
          findsNothing,
        );
      },
    );

    // ------------------------------------------------
    // TEST 4
    // ------------------------------------------------

    testWidgets(
      'failed pagination preserves existing results',
          (tester) async {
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

        await mountScreen(tester);

        await tapVisible(
          tester,
          find.byKey(_loadMoreKey),
        );

        await tester.pumpAndSettle();

        expect(
          cubit.state.loadMoreError,
          isNotNull,
        );

        expect(
          cubit.state.errorMessage,
          isNull,
        );

        expect(
          find.byKey(
            ValueKey(banana.id),
          ),
          findsOneWidget,
        );

        expect(
          find.byKey(_loadMoreErrorKey),
          findsOneWidget,
        );

        expect(
          find.byKey(_retryMoreKey),
          findsOneWidget,
        );

        expect(
          resultIds(),
          [banana.id],
        );
      },
    );

    // ------------------------------------------------
    // TEST 5
    // ------------------------------------------------

    testWidgets(
      'Retry requests the same failed page',
          (tester) async {
        var pageTwoAttempts = 0;

        repository.onSearch = (request) {
          if (request.page == 1) {
            return FoodSearchPage(
              results: [banana],
              nextCursor: secondPage,
            );
          }

          pageTwoAttempts++;

          if (pageTwoAttempts == 1) {
            throw StateError(
              'Temporary network failure.',
            );
          }

          return FoodSearchPage(
            results: [
              banana,
              driedBanana,
            ],
          );
        };

        await mountScreen(tester);

        await tapVisible(
          tester,
          find.byKey(_loadMoreKey),
        );

        await tester.pumpAndSettle();

        expect(
          find.byKey(_retryMoreKey),
          findsOneWidget,
        );

        await tapVisible(
          tester,
          find.byKey(_retryMoreKey),
        );

        await tester.pumpAndSettle();

        expect(
          requestedPages(),
          [1, 2, 2],
        );

        expect(
          cubit.state.loadMoreError,
          isNull,
        );

        expect(
          cubit.state.results.length,
          2,
        );

        expect(
          find.byKey(_loadMoreErrorKey),
          findsNothing,
        );
      },
    );

    // ------------------------------------------------
    // TEST 6
    // ------------------------------------------------

    testWidgets(
      'final page displays End of results',
          (tester) async {
        repository.onSearch = (request) {
          return FoodSearchPage(
            results: [banana],
          );
        };

        await mountScreen(tester);

        expect(
          find.byKey(_endResultsKey),
          findsOneWidget,
        );

        expect(
          find.text('End of results'),
          findsOneWidget,
        );

        expect(
          find.byKey(_loadMoreKey),
          findsNothing,
        );

        expect(
          cubit.state.hasMore,
          isFalse,
        );
      },
    );

    // ------------------------------------------------
    // TEST 7
    // ------------------------------------------------

    testWidgets(
      'duplicate-only page preserves Load More',
          (tester) async {
        repository.onSearch = (request) {
          if (request.page == 1) {
            return FoodSearchPage(
              results: [banana],
              nextCursor: secondPage,
            );
          }

          if (request.page == 2) {
            return FoodSearchPage(
              results: [banana],
              nextCursor: thirdPage,
            );
          }

          return FoodSearchPage(
            results: [
              banana,
              driedBanana,
            ],
          );
        };

        await mountScreen(tester);

        await tapVisible(
          tester,
          find.byKey(_loadMoreKey),
        );

        await tester.pumpAndSettle();

        expect(
          resultIds(),
          [banana.id],
        );

        expect(
          cubit.state.hasMore,
          isTrue,
        );

        expect(
          find.byKey(_loadMoreKey),
          findsOneWidget,
        );

        await tapVisible(
          tester,
          find.byKey(_loadMoreKey),
        );

        await tester.pumpAndSettle();

        expect(
          requestedPages(),
          [1, 2, 3],
        );

        expect(
          cubit.state.results.length,
          2,
        );

        expect(
          cubit.state.hasMore,
          isFalse,
        );
      },
    );
  });

  group('Automatic scrolling pagination', () {
    // ------------------------------------------------
    // TEST 8
    // ------------------------------------------------

    testWidgets(
      'scrolling near bottom automatically loads more',
          (tester) async {
        repository.onSearch = (request) {
          if (request.page == 1) {
            return FoodSearchPage(
              results: manyFoods,
              nextCursor: secondPage,
            );
          }

          return FoodSearchPage(
            results: [
              ...manyFoods,
              driedBanana,
            ],
          );
        };

        await mountScreen(tester);

        final controller =
        scrollController(tester);

        expect(
          controller.position.maxScrollExtent,
          greaterThan(350),
        );

        // Programmatically scroll to the pagination
        // threshold and dispatch scroll notifications.
        controller.jumpTo(
          controller.position.maxScrollExtent,
        );

        await tester.pumpAndSettle();

        expect(
          requestedPages(),
          [1, 2],
        );

        expect(
          cubit.state.results.length,
          manyFoods.length + 1,
        );

        expect(
          cubit.state.hasMore,
          isFalse,
        );
      },
    );

    // ------------------------------------------------
    // TEST 9
    // ------------------------------------------------

    testWidgets(
      'repeated scroll events do not duplicate requests',
          (tester) async {
        final pending =
        Completer<FoodSearchPage>();

        repository.onSearch = (request) {
          if (request.page == 1) {
            return FoodSearchPage(
              results: manyFoods,
              nextCursor: secondPage,
            );
          }

          return pending.future;
        };

        await mountScreen(tester);

        final controller =
        scrollController(tester);

        controller.jumpTo(
          controller.position.maxScrollExtent,
        );

        await tester.pump();

        expect(
          cubit.state.isLoadingMore,
          isTrue,
        );

        for (var index = 0;
        index < 3;
        index++) {
          final maxExtent =
              controller.position.maxScrollExtent;

          controller.jumpTo(
            (maxExtent - 100)
                .clamp(0.0, maxExtent)
                .toDouble(),
          );

          await tester.pump();

          controller.jumpTo(maxExtent);

          await tester.pump();
        }

        expect(
          requestedPages(),
          [1, 2],
        );

        pending.complete(
          FoodSearchPage(
            results: [
              ...manyFoods,
              driedBanana,
            ],
          ),
        );

        await tester.pumpAndSettle();

        expect(
          cubit.state.isLoadingMore,
          isFalse,
        );
      },
    );

    // ------------------------------------------------
    // TEST 10
    // ------------------------------------------------

    testWidgets(
      'scrolling does not automatically retry failed page',
          (tester) async {
        repository.onSearch = (request) {
          if (request.page == 1) {
            return FoodSearchPage(
              results: manyFoods,
              nextCursor: secondPage,
            );
          }

          throw StateError(
            'Network unavailable.',
          );
        };

        await mountScreen(tester);

        final controller =
        scrollController(tester);

        controller.jumpTo(
          controller.position.maxScrollExtent,
        );

        await tester.pumpAndSettle();

        expect(
          cubit.state.loadMoreError,
          isNotNull,
        );

        final maxExtent =
            controller.position.maxScrollExtent;

        controller.jumpTo(
          (maxExtent - 100)
              .clamp(0.0, maxExtent)
              .toDouble(),
        );

        await tester.pump();

        controller.jumpTo(maxExtent);

        await tester.pumpAndSettle();

        expect(
          requestedPages(),
          [1, 2],
        );

        expect(
          cubit.state.loadMoreError,
          isNotNull,
        );
      },
    );
  });

  group('Empty pages and Continue Searching', () {
    // ------------------------------------------------
    // TEST 11
    // ------------------------------------------------

    testWidgets(
      'empty partial search displays Continue Searching',
          (tester) async {
        repository.onSearch = (request) {
          return FoodSearchPage(
            results: const [],
            nextCursor: TestSearchCursor(
              request.page + 1,
            ),
          );
        };

        await mountScreen(tester);

        expect(
          requestedPages(),
          [1, 2, 3],
        );

        expect(
          find.byKey(_continueStateKey),
          findsOneWidget,
        );

        expect(
          find.byKey(_continueKey),
          findsOneWidget,
        );

        expect(
          find.text('No matching foods yet'),
          findsOneWidget,
        );

        final context = tester.element(
          find.byType(SearchFoodScreen),
        );

        final l10n =
        AppLocalizations.of(context);

        expect(
          find.text(l10n.noFoodsFound),
          findsNothing,
        );

        expect(
          cubit.state.hasMore,
          isTrue,
        );

        expect(
          cubit.state.isEmpty,
          isFalse,
        );
      },
    );

    // ------------------------------------------------
    // TEST 12
    // ------------------------------------------------

    testWidgets(
      'Continue Searching loads results from later page',
          (tester) async {
        repository.onSearch = (request) {
          if (request.page <= 3) {
            return FoodSearchPage(
              results: const [],
              nextCursor: TestSearchCursor(
                request.page + 1,
              ),
            );
          }

          return FoodSearchPage(
            results: [banana],
          );
        };

        await mountScreen(tester);

        await tapVisible(
          tester,
          find.byKey(_continueKey),
        );

        await tester.pumpAndSettle();

        expect(
          requestedPages(),
          [1, 2, 3, 4],
        );

        expect(
          find.byKey(
            ValueKey(banana.id),
          ),
          findsOneWidget,
        );

        expect(
          find.byKey(_continueStateKey),
          findsNothing,
        );

        expect(
          cubit.state.hasMore,
          isFalse,
        );
      },
    );

    // ------------------------------------------------
    // TEST 13
    // ------------------------------------------------

    testWidgets(
      'exhausted search displays true empty state',
          (tester) async {
        repository.onSearch = (request) {
          return FoodSearchPage(
            results: const [],
          );
        };

        await mountScreen(tester);

        final context = tester.element(
          find.byType(SearchFoodScreen),
        );

        final l10n =
        AppLocalizations.of(context);

        expect(
          find.text(l10n.noFoodsFound),
          findsOneWidget,
        );

        expect(
          find.byKey(_continueKey),
          findsNothing,
        );

        expect(
          find.byKey(_loadMoreKey),
          findsNothing,
        );

        expect(
          cubit.state.isEmpty,
          isTrue,
        );
      },
    );

    // ------------------------------------------------
    // TEST 14
    // ------------------------------------------------

    testWidgets(
      'empty continuation failure can be retried',
          (tester) async {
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
              'Temporary network failure.',
            );
          }

          return FoodSearchPage(
            results: [banana],
          );
        };

        await mountScreen(tester);

        expect(
          find.byKey(_continueStateKey),
          findsOneWidget,
        );

        expect(
          find.byKey(_retryMoreKey),
          findsOneWidget,
        );

        expect(
          cubit.state.results,
          isEmpty,
        );

        await tapVisible(
          tester,
          find.byKey(_retryMoreKey),
        );

        await tester.pumpAndSettle();

        expect(
          requestedPages(),
          [1, 2, 2],
        );

        expect(
          resultIds(),
          [banana.id],
        );

        expect(
          find.byKey(_continueStateKey),
          findsNothing,
        );
      },
    );
  });

  group('Search and filter reset behavior', () {
    // ------------------------------------------------
    // TEST 15
    // ------------------------------------------------

    testWidgets(
      'changing query starts a new first-page search',
          (tester) async {
        repository.onSearch = (request) {
          if (request.query == 'chicken') {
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

          return FoodSearchPage(
            results: [
              banana,
              driedBanana,
            ],
          );
        };

        await mountScreen(tester);

        await tapVisible(
          tester,
          find.byKey(_loadMoreKey),
        );

        await tester.pumpAndSettle();

        final searchField =
            find.byType(TextField).first;

        await tester.ensureVisible(
          searchField,
        );

        await tester.enterText(
          searchField,
          'chicken',
        );

        await tester.pumpAndSettle();

        expect(
          cubit.state.query,
          'chicken',
        );

        expect(
          repository.requests.last.cursor,
          isNull,
        );

        expect(
          resultIds(),
          [chicken.id],
        );

        expect(
          cubit.state.hasMore,
          isFalse,
        );
      },
    );

    // ------------------------------------------------
    // TEST 16
    // ------------------------------------------------

    testWidgets(
      'category chip resets pagination',
          (tester) async {
        repository.onSearch = (request) {
          if (request.category == 'Meat') {
            return FoodSearchPage(
              results: [chicken],
            );
          }

          return FoodSearchPage(
            results: [banana],
            nextCursor: secondPage,
          );
        };

        await mountScreen(tester);

        await tapVisible(
          tester,
          find.text('Meat').first,
        );

        await tester.pumpAndSettle();

        expect(
          cubit.state.selectedCategory,
          'Meat',
        );

        expect(
          repository.requests.last.cursor,
          isNull,
        );

        expect(
          repository.requests.last.category,
          'Meat',
        );

        expect(
          resultIds(),
          [chicken.id],
        );

        expect(
          cubit.state.hasMore,
          isFalse,
        );
      },
    );

    // ------------------------------------------------
    // TEST 17
    // ------------------------------------------------

    testWidgets(
      'sorting chip requests a fresh sorted search',
          (tester) async {
        repository.onSearch = (request) {
          if (request.sortBy ==
              FoodSortBy.calories) {
            return FoodSearchPage(
              results: [
                driedBanana,
                banana,
              ],
            );
          }

          return FoodSearchPage(
            results: [
              banana,
              driedBanana,
            ],
            nextCursor: secondPage,
          );
        };

        await mountScreen(tester);

        final context = tester.element(
          find.byType(SearchFoodScreen),
        );

        final l10n =
        AppLocalizations.of(context);

        await tapVisible(
          tester,
          find.text(l10n.calories).first,
        );

        await tester.pumpAndSettle();

        expect(
          cubit.state.sortBy,
          FoodSortBy.calories,
        );

        expect(
          repository.requests.last.cursor,
          isNull,
        );

        expect(
          resultIds(),
          [
            driedBanana.id,
            banana.id,
          ],
        );
      },
    );

    // ------------------------------------------------
    // TEST 18
    // ------------------------------------------------

    testWidgets(
      'Clear Filters resets text, category and sort',
          (tester) async {
        repository.onSearch = (request) {
          return FoodSearchPage(
            results: [banana],
            nextCursor: secondPage,
          );
        };

        await mountScreen(tester);

        final searchField =
            find.byType(TextField).first;

        await tester.enterText(
          searchField,
          'banana',
        );

        await tester.pumpAndSettle();

        await cubit.toggleCategory(
          'Fruits',
        );

        await cubit.selectSort(
          FoodSortBy.protein,
        );

        await tester.pumpAndSettle();

        expect(
          find.byKey(_clearFiltersKey),
          findsOneWidget,
        );

        await tapVisible(
          tester,
          find.byKey(_clearFiltersKey),
        );

        await tester.pumpAndSettle();

        expect(
          cubit.state.query,
          '',
        );

        expect(
          cubit.state.selectedCategory,
          isNull,
        );

        expect(
          cubit.state.sortBy,
          FoodSortBy.relevance,
        );

        final field =
        tester.widget<TextField>(
          searchField,
        );

        expect(
          field.controller?.text,
          '',
        );

        expect(
          repository.requests.last.cursor,
          isNull,
        );

        expect(
          find.byKey(_clearFiltersKey),
          findsNothing,
        );
      },
    );
  });

  group('Pagination navigation', () {
    // ------------------------------------------------
    // TEST 19
    // ------------------------------------------------

    testWidgets(
      'additional food card opens correct Food Details',
          (tester) async {
        configureTwoPages();

        await mountScreen(
          tester,
          targetMealId: 'meal_123',
        );

        await tapVisible(
          tester,
          find.byKey(_loadMoreKey),
        );

        await tester.pumpAndSettle();

        final secondFoodCard = find.byKey(
          ValueKey(driedBanana.id),
        );

        await tapVisible(
          tester,
          secondFoodCard,
        );

        await tester.pumpAndSettle();

        expect(
          lastRoute?.name,
          AppRoutes.foodDetails,
        );

        expect(
          lastRoute?.arguments,
          isA<FoodDetailsArgs>(),
        );

        final args =
        lastRoute!.arguments
        as FoodDetailsArgs;

        expect(
          args.foodId,
          driedBanana.id,
        );

        expect(
          args.initialFood,
          same(driedBanana),
        );

        expect(
          args.targetMealId,
          'meal_123',
        );

        expect(
          find.text('Test destination'),
          findsOneWidget,
        );
      },
    );

    // ------------------------------------------------
    // TEST 20
    // ------------------------------------------------

    testWidgets(
      'barcode button preserves target meal ID',
          (tester) async {
        configureTwoPages();

        await mountScreen(
          tester,
          targetMealId: 'meal_456',
        );

        final context = tester.element(
          find.byType(SearchFoodScreen),
        );

        final l10n =
        AppLocalizations.of(context);

        await tapVisible(
          tester,
          find.byTooltip(l10n.scanBarcode),
        );

        await tester.pumpAndSettle();

        expect(
          lastRoute?.name,
          AppRoutes.barcodeLookup,
        );

        expect(
          lastRoute?.arguments,
          isA<BarcodeLookupArgs>(),
        );

        final args =
        lastRoute!.arguments
        as BarcodeLookupArgs;

        expect(
          args.targetMealId,
          'meal_456',
        );
      },
    );

    // ------------------------------------------------
    // TEST 21
    // ------------------------------------------------

    testWidgets(
      'returning from Food Details preserves pagination',
          (tester) async {
        configureTwoPages();

        await mountScreen(tester);

        await tapVisible(
          tester,
          find.byKey(_loadMoreKey),
        );

        await tester.pumpAndSettle();

        await tapVisible(
          tester,
          find.byKey(
            ValueKey(driedBanana.id),
          ),
        );

        await tester.pumpAndSettle();

        expect(
          find.text('Test destination'),
          findsOneWidget,
        );

        final destinationContext =
        tester.element(
          find.text('Test destination'),
        );

        Navigator.of(
          destinationContext,
        ).pop();

        await tester.pumpAndSettle();

        expect(
          find.byType(SearchFoodScreen),
          findsOneWidget,
        );

        expect(
          cubit.state.results.length,
          2,
        );

        expect(
          requestedPages(),
          [1, 2],
        );

        expect(
          cubit.state.hasMore,
          isFalse,
        );
      },
    );
  });

  group('Pagination localization and themes', () {
    // ------------------------------------------------
    // TEST 22
    // ------------------------------------------------

    testWidgets(
      'Arabic screen displays localized Load More and RTL',
          (tester) async {
        configureTwoPages();

        await mountScreen(
          tester,
          locale: const Locale('ar'),
        );

        expect(
          find.text('تحميل المزيد'),
          findsOneWidget,
        );

        final context = tester.element(
          find.byType(SearchFoodScreen),
        );

        expect(
          Directionality.of(context),
          TextDirection.rtl,
        );

        await tapVisible(
          tester,
          find.byKey(_loadMoreKey),
        );

        await tester.pumpAndSettle();

        expect(
          cubit.state.results.length,
          2,
        );

        expect(
          tester.takeException(),
          isNull,
        );
      },
    );

    // ------------------------------------------------
    // TEST 23
    // ------------------------------------------------

    testWidgets(
      'Arabic empty partial search is localized',
          (tester) async {
        repository.onSearch = (request) {
          return FoodSearchPage(
            results: const [],
            nextCursor: TestSearchCursor(
              request.page + 1,
            ),
          );
        };

        await mountScreen(
          tester,
          locale: const Locale('ar'),
        );

        expect(
          find.text('متابعة البحث'),
          findsOneWidget,
        );

        expect(
          find.text(
            'لم نجد نتائج مطابقة حتى الآن',
          ),
          findsOneWidget,
        );

        expect(
          cubit.state.hasMore,
          isTrue,
        );

        expect(
          tester.takeException(),
          isNull,
        );
      },
    );

    // ------------------------------------------------
    // TEST 24
    // ------------------------------------------------

    testWidgets(
      'pagination works in dark mode',
          (tester) async {
        configureTwoPages();

        await mountScreen(
          tester,
          themeMode: ThemeMode.dark,
        );

        final context = tester.element(
          find.byType(SearchFoodScreen),
        );

        expect(
          Theme.of(context).brightness,
          Brightness.dark,
        );

        expect(
          find.byKey(_loadMoreKey),
          findsOneWidget,
        );

        await tapVisible(
          tester,
          find.byKey(_loadMoreKey),
        );

        await tester.pumpAndSettle();

        expect(
          cubit.state.results.length,
          2,
        );

        expect(
          tester.takeException(),
          isNull,
        );
      },
    );

    // ------------------------------------------------
    // TEST 25
    // ------------------------------------------------

    testWidgets(
      'Arabic dark mode renders pagination retry state',
          (tester) async {
        repository.onSearch = (request) {
          if (request.page == 1) {
            return FoodSearchPage(
              results: [banana],
              nextCursor: secondPage,
            );
          }

          throw StateError(
            'Simulated connection failure.',
          );
        };

        await mountScreen(
          tester,
          locale: const Locale('ar'),
          themeMode: ThemeMode.dark,
        );

        await tapVisible(
          tester,
          find.byKey(_loadMoreKey),
        );

        await tester.pumpAndSettle();

        expect(
          find.byKey(_loadMoreErrorKey),
          findsOneWidget,
        );

        expect(
          find.byKey(_retryMoreKey),
          findsOneWidget,
        );

        expect(
          find.text(
            'تعذر تحميل المزيد من الأطعمة. حاول مرة أخرى.',
          ),
          findsOneWidget,
        );

        expect(
          cubit.state.results.length,
          1,
        );

        expect(
          find.byType(FoodResultCard),
          findsOneWidget,
        );

        expect(
          tester.takeException(),
          isNull,
        );
      },
    );
  });
}
