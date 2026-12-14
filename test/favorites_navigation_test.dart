import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:nutrivision/core/di/injection_container.dart';
import 'package:nutrivision/core/routes/app_routes.dart';

import 'package:nutrivision/features/favorites/domain/entities/favorite_item_entity.dart';
import 'package:nutrivision/features/favorites/domain/repositories/favorites_repository.dart';
import 'package:nutrivision/features/favorites/domain/usecases/get_favorites_usecase.dart';
import 'package:nutrivision/features/favorites/presentation/cubit/favorites_cubit.dart';
import 'package:nutrivision/features/favorites/presentation/screens/favorites_screen.dart';
import 'package:nutrivision/features/favorites/presentation/widgets/favorite_item_card.dart';
import 'package:nutrivision/features/favorites/presentation/widgets/favorites_tab_bar.dart';

import 'package:nutrivision/features/food_analysis/domain/entities/food_item_entity.dart';

import 'package:nutrivision/l10n/app_localizations.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

const _foodSnapshot = FoodItemEntity(
  id: 'food_test_chicken',
  name: 'Test Chicken Breast',
  preparation: 'Grilled',
  emoji: '🍗',
  category: 'Chicken',
  servingLabel: '100g serving',
  servingUnit: ServingUnit.grams,
  defaultServingGrams: 100,
  caloriesPer100g: 165,
  proteinPer100g: 31,
  carbsPer100g: 0,
  fatPer100g: 3.6,
);

const _food = FavoriteItemEntity(
  id: 'food_test_chicken',
  type: FavoriteType.food,
  title: 'Test Chicken Breast',
  subtitle: '165 kcal',
  emoji: '🍗',
  calories: 165,
  proteinGrams: 31,
  foodSnapshot: _foodSnapshot,
);

const _legacyFood = FavoriteItemEntity(
  id: 'food_legacy_test',
  type: FavoriteType.food,
  title: 'Legacy Food',
  subtitle: '200 kcal',
  emoji: '🍽️',
  calories: 200,
  proteinGrams: 10,
);

const _recipe = FavoriteItemEntity(
  id: 'recipe_test_salad',
  type: FavoriteType.recipe,
  title: 'Test Chicken Salad',
  subtitle: '350 kcal',
  emoji: '🥗',
  calories: 350,
  proteinGrams: 30,
);

const _meal = FavoriteItemEntity(
  id: 'meal_test_lunch',
  type: FavoriteType.meal,
  title: 'Test Lunch',
  subtitle: '500 kcal',
  emoji: '🍽️',
  calories: 500,
  proteinGrams: 40,
);

const _invalidFood = FavoriteItemEntity(
  id: '',
  type: FavoriteType.food,
  title: 'Unavailable Food',
  subtitle: '',
  emoji: '🍽️',
  calories: 0,
  proteinGrams: 0,
);

// ============================================================
// In-memory favorites repository.
// ============================================================

class _NavigationFavoritesRepository
    implements FavoritesRepository {
  final List<FavoriteItemEntity> items = [];

  final _controller =
  StreamController<List<FavoriteItemEntity>>
      .broadcast();

  int readCalls = 0;
  int removeCalls = 0;

  bool failRead = false;
  bool failRemove = false;

  Completer<void>? removeGate;

  void publish(
      List<FavoriteItemEntity> values,
      ) {
    final copy =
    List<FavoriteItemEntity>.of(values);

    items
      ..clear()
      ..addAll(copy);

    if (!_controller.isClosed) {
      _controller.add(
        List.unmodifiable(items),
      );
    }
  }

  @override
  Future<List<FavoriteItemEntity>>
  getFavorites() async {
    readCalls++;

    if (failRead) {
      throw StateError(
        'Simulated read failure.',
      );
    }

    return List.unmodifiable(items);
  }

  @override
  Stream<List<FavoriteItemEntity>>
  watchFavorites() {
    return _controller.stream;
  }

  @override
  Future<bool> isFavorite({
    required String id,
    required FavoriteType type,
  }) async {
    return items.any(
          (item) =>
      item.id == id &&
          item.type == type,
    );
  }

  @override
  Future<bool> toggleFavorite(
      FavoriteItemEntity item,
      ) async {
    final index = items.indexOf(item);

    if (index >= 0) {
      items.removeAt(index);
      publish(items);
      return false;
    }

    items.add(item);
    publish(items);

    return true;
  }

  @override
  Future<void> removeFavorite({
    required String id,
    required FavoriteType type,
  }) async {
    removeCalls++;

    final gate = removeGate;

    if (gate != null) {
      await gate.future;
    }

    if (failRemove) {
      throw StateError(
        'Simulated removal failure.',
      );
    }

    items.removeWhere(
          (item) =>
      item.id == id &&
          item.type == type,
    );

    publish(items);
  }

  Future<void> dispose() async {
    await _controller.close();
  }
}

// ============================================================
// Test navigation destination.
// ============================================================

class _TestDestination extends StatelessWidget {
  final String routeName;

  const _TestDestination({
    required this.routeName,
  });

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(),

      body: Center(
        child: Text(
          routeName,

          key: const ValueKey(
            'test_destination',
          ),
        ),
      ),
    );
  }
}

// ============================================================
// Navigation observer.
// ============================================================

class _RecordingNavigatorObserver
    extends NavigatorObserver {
  final List<Route<dynamic>> pushedRoutes = [];

  @override
  void didPush(
      Route<dynamic> route,
      Route<dynamic>? previousRoute,
      ) {
    pushedRoutes.add(route);

    super.didPush(
      route,
      previousRoute,
    );
  }
}

// ============================================================
// Main tests.
// ============================================================

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late _NavigationFavoritesRepository repository;

  late _RecordingNavigatorObserver observer;

  late List<RouteSettings> requestedRoutes;

  setUp(() async {
    await sl.reset();

    repository =
        _NavigationFavoritesRepository();

    observer =
        _RecordingNavigatorObserver();

    requestedRoutes = [];

    sl.registerFactoryParam<
        FavoritesCubit,
        FavoriteType,
        void>(
          (initialTab, _) => FavoritesCubit(
        getFavoritesUseCase:
        GetFavoritesUseCase(repository),

        favoritesRepository: repository,

        initialTab: initialTab,
      ),
    );
  });

  tearDown(() async {
    final gate = repository.removeGate;

    if (gate != null &&
        !gate.isCompleted) {
      gate.complete();
    }

    await repository.dispose();

    await sl.reset();
  });

  // ==========================================================
  // Widget helpers.
  // ==========================================================

  Future<void> openFavorites(
      WidgetTester tester, {
        FavoriteType initialTab =
            FavoriteType.food,

        Locale locale = const Locale('en'),

        Brightness brightness =
            Brightness.light,
      }) async {
    await tester.pumpWidget(
      MaterialApp(
        locale: locale,

        localizationsDelegates:
        AppLocalizations.localizationsDelegates,

        supportedLocales:
        AppLocalizations.supportedLocales,

        theme: ThemeData(
          brightness: brightness,
        ),

        navigatorObservers: [
          observer,
        ],

        onGenerateRoute: (settings) {
          requestedRoutes.add(settings);

          return MaterialPageRoute<void>(
            settings: settings,

            builder: (_) => _TestDestination(
              routeName:
              settings.name ?? 'unknown',
            ),
          );
        },

        home: Builder(
          builder: (context) {
            return Scaffold(
              body: Center(
                child: ElevatedButton(
                  onPressed: () {
                    Navigator.of(context)
                        .push<void>(
                      MaterialPageRoute<void>(
                        builder: (_) =>
                            FavoritesScreen(
                              initialTab: initialTab,
                            ),
                      ),
                    );
                  },

                  child: const Text(
                    'Open Favorites',
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );

    await tester.pumpAndSettle();

    await tester.tap(
      find.text('Open Favorites'),
    );

    await tester.pumpAndSettle();
  }

  Finder cardFor(
      FavoriteItemEntity item,
      ) {
    return find.byKey(
      ValueKey(
        '${item.type.name}:${item.id}',
      ),
    );
  }

  Future<void> tapCard(
      WidgetTester tester,
      FavoriteItemEntity item,
      ) async {
    final finder = cardFor(item);

    await tester.ensureVisible(finder);

    await tester.pumpAndSettle();

    await tester.tap(
      find.descendant(
        of: finder,
        matching: find.text(item.title),
      ).first,
    );

    await tester.pumpAndSettle();
  }

  Future<void> goBack(
      WidgetTester tester,
      ) async {
    await tester.pageBack();

    await tester.pumpAndSettle();
  }

  FavoritesTabBar currentTabBar(
      WidgetTester tester,
      ) {
    return tester.widget<FavoritesTabBar>(
      find.byType(FavoritesTabBar),
    );
  }

  AppLocalizations localizations(
      WidgetTester tester,
      ) {
    return AppLocalizations.of(
      tester.element(
        find.byType(FavoritesScreen),
      ),
    );
  }

  // ==========================================================
  // Food navigation.
  // ==========================================================

  group('Favorite food navigation', () {
    testWidgets(
      'opens food details using actual food ID',
          (tester) async {
        repository.items.add(_food);

        await openFavorites(tester);

        await tapCard(tester, _food);

        expect(
          requestedRoutes.single.name,
          AppRoutes.foodDetails,
        );

        final args =
        requestedRoutes.single.arguments
        as FoodDetailsArgs;

        expect(args.foodId, _food.id);

        expect(
          find.byType(_TestDestination),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      'passes the stored food snapshot',
          (tester) async {
        repository.items.add(_food);

        await openFavorites(tester);

        await tapCard(tester, _food);

        final args =
        requestedRoutes.single.arguments
        as FoodDetailsArgs;

        expect(
          args.initialFood,
          same(_foodSnapshot),
        );

        expect(
          args.initialFood?.id,
          _food.id,
        );
      },
    );

    testWidgets(
      'legacy favorite opens without a snapshot',
          (tester) async {
        repository.items.add(_legacyFood);

        await openFavorites(tester);

        await tapCard(
          tester,
          _legacyFood,
        );

        final args =
        requestedRoutes.single.arguments
        as FoodDetailsArgs;

        expect(args.foodId, _legacyFood.id);

        expect(args.initialFood, isNull);
      },
    );

    testWidgets(
      'does not assign an unrelated target meal',
          (tester) async {
        repository.items.add(_food);

        await openFavorites(tester);

        await tapCard(tester, _food);

        final args =
        requestedRoutes.single.arguments
        as FoodDetailsArgs;

        expect(args.targetMealId, isNull);
      },
    );
  });

  // ==========================================================
  // Recipe navigation.
  // ==========================================================

  group('Favorite recipe navigation', () {
    testWidgets(
      'opens recipe details using actual recipe ID',
          (tester) async {
        repository.items.add(_recipe);

        await openFavorites(
          tester,
          initialTab: FavoriteType.recipe,
        );

        await tapCard(
          tester,
          _recipe,
        );

        expect(
          requestedRoutes.single.name,
          AppRoutes.recipeDetails,
        );

        final args =
        requestedRoutes.single.arguments
        as RecipeDetailsArgs;

        expect(
          args.recipeId,
          _recipe.id,
        );
      },
    );

    testWidgets(
      'does not open the default recipe',
          (tester) async {
        repository.items.add(_recipe);

        await openFavorites(
          tester,
          initialTab: FavoriteType.recipe,
        );

        await tapCard(tester, _recipe);

        final args =
        requestedRoutes.single.arguments
        as RecipeDetailsArgs;

        expect(
          args.recipeId,
          isNot(
            const RecipeDetailsArgs().recipeId,
          ),
        );
      },
    );
  });

  // ==========================================================
  // Meal navigation.
  // ==========================================================

  group('Favorite meal navigation', () {
    testWidgets(
      'opens meal details using actual meal ID',
          (tester) async {
        repository.items.add(_meal);

        await openFavorites(
          tester,
          initialTab: FavoriteType.meal,
        );

        await tapCard(tester, _meal);

        expect(
          requestedRoutes.single.name,
          AppRoutes.mealDetails,
        );

        final args =
        requestedRoutes.single.arguments
        as MealDetailsArgs;

        expect(args.mealId, _meal.id);
      },
    );

    testWidgets(
      'does not open the default meal',
          (tester) async {
        repository.items.add(_meal);

        await openFavorites(
          tester,
          initialTab: FavoriteType.meal,
        );

        await tapCard(tester, _meal);

        final args =
        requestedRoutes.single.arguments
        as MealDetailsArgs;

        expect(
          args.mealId,
          isNot(
            const MealDetailsArgs().mealId,
          ),
        );
      },
    );
  });

  // ==========================================================
  // Tab and back navigation.
  // ==========================================================

  group('Favorites tab and back navigation', () {
    for (final type in FavoriteType.values) {
      testWidgets(
        'preserves ${type.name} tab after returning',
            (tester) async {
          repository.items.addAll([
            _food,
            _recipe,
            _meal,
          ]);

          final item = repository.items
              .firstWhere(
                (item) => item.type == type,
          );

          await openFavorites(
            tester,
            initialTab: type,
          );

          await tapCard(
            tester,
            item,
          );

          await goBack(tester);

          expect(
            find.byType(FavoritesScreen),
            findsOneWidget,
          );

          expect(
            currentTabBar(tester).selectedTab,
            type,
          );

          expect(
            cardFor(item),
            findsOneWidget,
          );
        },
      );
    }

    testWidgets(
      'returning from details does not reload favorites',
          (tester) async {
        repository.items.add(_food);

        await openFavorites(tester);

        final reads = repository.readCalls;

        await tapCard(tester, _food);

        await goBack(tester);

        expect(
          repository.readCalls,
          reads,
        );
      },
    );

    testWidgets(
      'allows navigation again after returning',
          (tester) async {
        repository.items.add(_food);

        await openFavorites(tester);

        await tapCard(tester, _food);

        await goBack(tester);

        await tapCard(tester, _food);

        expect(
          requestedRoutes.length,
          2,
        );

        expect(
          requestedRoutes.last.name,
          AppRoutes.foodDetails,
        );
      },
    );

    testWidgets(
      'back returns to the previous screen',
          (tester) async {
        await openFavorites(tester);

        await goBack(tester);

        expect(
          find.text('Open Favorites'),
          findsOneWidget,
        );
      },
    );
  });

  // ==========================================================
  // Empty state navigation.
  // ==========================================================

  group('Favorites empty states', () {
    testWidgets(
      'empty food tab opens food search',
          (tester) async {
        await openFavorites(tester);

        final l10n = localizations(tester);

        await tester.tap(
          find.text(l10n.searchFood),
        );

        await tester.pumpAndSettle();

        expect(
          requestedRoutes.single.name,
          AppRoutes.searchFood,
        );

        expect(
          requestedRoutes.single.arguments,
          isNull,
        );
      },
    );

    testWidgets(
      'empty recipe tab renders browse action',
          (tester) async {
        await openFavorites(
          tester,
          initialTab: FavoriteType.recipe,
        );

        final l10n = localizations(tester);

        expect(
          find.text(l10n.noSavedRecipes),
          findsOneWidget,
        );

        expect(
          find.text(l10n.browseRecipe),
          findsOneWidget,
        );

        expect(requestedRoutes, isEmpty);
      },
    );

    testWidgets(
      'empty meal tab renders presentation meal action',
          (tester) async {
        await openFavorites(
          tester,
          initialTab: FavoriteType.meal,
        );

        final l10n = localizations(tester);

        expect(
          find.text(l10n.noFavoriteMeals),
          findsOneWidget,
        );

        expect(
          find.text(l10n.viewMeal),
          findsOneWidget,
        );

        expect(requestedRoutes, isEmpty);
      },
    );

    testWidgets(
      'returning from search preserves favorites',
          (tester) async {
        await openFavorites(tester);

        final l10n = localizations(tester);

        await tester.tap(
          find.text(l10n.searchFood),
        );

        await tester.pumpAndSettle();

        await goBack(tester);

        expect(
          find.byType(FavoritesScreen),
          findsOneWidget,
        );

        expect(
          currentTabBar(tester).selectedTab,
          FavoriteType.food,
        );
      },
    );
  });

  // ==========================================================
  // Navigation protection.
  // ==========================================================

  group('Favorites navigation protection', () {
    testWidgets(
      'blank ID cannot open details',
          (tester) async {
        repository.items.add(_invalidFood);

        await openFavorites(tester);

        await tapCard(
          tester,
          _invalidFood,
        );

        expect(
          requestedRoutes,
          isEmpty,
        );

        expect(
          find.text(
            'This item is unavailable.',
          ),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      'repeated card taps open only one route',
          (tester) async {
        repository.items.add(_food);

        await openFavorites(tester);

        final card =
        tester.widget<FavoriteItemCard>(
          cardFor(_food),
        );

        card.onTap();
        card.onTap();
        card.onTap();

        await tester.pumpAndSettle();

        expect(
          requestedRoutes.length,
          1,
        );

        expect(
          requestedRoutes.single.name,
          AppRoutes.foodDetails,
        );
      },
    );

    testWidgets(
      'covered favorites screen cannot navigate again',
          (tester) async {
        repository.items.add(_food);

        await openFavorites(tester);

        final card =
        tester.widget<FavoriteItemCard>(
          cardFor(_food),
        );

        await tapCard(tester, _food);

        card.onTap();

        await tester.pumpAndSettle();

        expect(
          requestedRoutes.length,
          1,
        );
      },
    );

    testWidgets(
      'disposed favorites callback cannot navigate',
          (tester) async {
        repository.items.add(_food);

        await openFavorites(tester);

        final card =
        tester.widget<FavoriteItemCard>(
          cardFor(_food),
        );

        await goBack(tester);

        card.onTap();

        await tester.pumpAndSettle();

        expect(
          requestedRoutes,
          isEmpty,
        );

        expect(
          tester.takeException(),
          isNull,
        );
      },
    );
  });

  // ==========================================================
  // Favorite removal.
  // ==========================================================

  group('Favorite card removal', () {
    testWidgets(
      'remove action does not open details',
          (tester) async {
        repository.items.add(_food);

        await openFavorites(tester);

        final l10n = localizations(tester);

        await tester.tap(
          find.byTooltip(
            l10n.removeFromFavorites,
          ),
        );

        await tester.pumpAndSettle();

        expect(repository.removeCalls, 1);

        expect(
          requestedRoutes,
          isEmpty,
        );

        expect(
          cardFor(_food),
          findsNothing,
        );
      },
    );

    testWidgets(
      'duplicate remove callbacks send one request',
          (tester) async {
        repository.items.add(_food);

        await openFavorites(tester);

        final gate = Completer<void>();

        repository.removeGate = gate;

        final card =
        tester.widget<FavoriteItemCard>(
          cardFor(_food),
        );

        card.onRemove();
        card.onRemove();
        card.onRemove();

        await tester.pump();

        expect(repository.removeCalls, 1);

        gate.complete();

        await tester.pumpAndSettle();

        expect(
          cardFor(_food),
          findsNothing,
        );
      },
    );

    testWidgets(
      'pending removal blocks card navigation',
          (tester) async {
        repository.items.add(_food);

        await openFavorites(tester);

        final gate = Completer<void>();

        repository.removeGate = gate;

        final card =
        tester.widget<FavoriteItemCard>(
          cardFor(_food),
        );

        card.onRemove();

        await tester.pump();

        card.onTap();

        await tester.pump();

        expect(
          requestedRoutes,
          isEmpty,
        );

        gate.complete();

        await tester.pumpAndSettle();
      },
    );



    testWidgets(
      'failed removal keeps favorite visible',
          (tester) async {
        repository.items.add(_food);

        repository.failRemove = true;

        await openFavorites(tester);

        final l10n = localizations(tester);

        final cubit = BlocProvider.of<FavoritesCubit>(
          tester.element(cardFor(_food)),
        );

        await tester.tap(
          find.byTooltip(
            l10n.removeFromFavorites,
          ),
        );

        await tester.pump();

        // Wait for asynchronous reconciliation without
        // relying exclusively on scheduled UI frames.

        for (var attempt = 0; attempt < 100; attempt++) {
          if (!cubit.state.isLoading &&
              cubit.hasConfirmedFavorites &&
              !cubit.isRemoving(_food) &&
              cubit.state.errorMessage ==
                  'Failed to remove favorite.') {
            break;
          }

          await tester.pump(
            const Duration(milliseconds: 10),
          );
        }

        expect(
          repository.removeCalls,
          1,
        );

        expect(
          repository.items,
          contains(_food),
          reason: 'Repository must retain the favorite.',
        );

        expect(
          cubit.state.isLoading,
          isFalse,
          reason: 'Reconciliation must finish loading.',
        );

        expect(
          cubit.hasConfirmedFavorites,
          isTrue,
        );

        expect(
          cubit.isRemoving(_food),
          isFalse,
        );

        expect(
          cubit.state.allFavorites,
          contains(_food),
        );

        expect(
          cubit.state.errorMessage,
          'Failed to remove favorite.',
        );

        await tester.pump();
        await tester.pump(
          const Duration(milliseconds: 300),
        );

        expect(
          cardFor(_food),
          findsOneWidget,
        );

        expect(
          find.text(
            l10n.failedToRemoveFavorite,
          ),
          findsOneWidget,
        );

        expect(
          tester.takeException(),
          isNull,
        );
      },
    );


  });

  // ==========================================================
  // Live synchronization.
  // ==========================================================

  group('Favorites live navigation updates', () {
    testWidgets(
      'external removal updates screen after returning',
          (tester) async {
        repository.items.add(_food);

        await openFavorites(tester);

        await tapCard(tester, _food);

        repository.publish([]);

        await tester.pumpAndSettle();

        await goBack(tester);

        expect(
          cardFor(_food),
          findsNothing,
        );
      },
    );

    testWidgets(
      'external addition appears in selected tab',
          (tester) async {
        await openFavorites(tester);

        repository.publish([_food]);

        await tester.pumpAndSettle();

        expect(
          cardFor(_food),
          findsOneWidget,
        );
      },
    );
  });

  // ==========================================================
  // Localization and appearance.
  // ==========================================================

  group('Favorites navigation appearance', () {
    testWidgets(
      'Arabic screen preserves actual meal ID',
          (tester) async {
        repository.items.add(_meal);

        await openFavorites(
          tester,
          initialTab: FavoriteType.meal,
          locale: const Locale('ar'),
        );

        await tapCard(tester, _meal);

        final args =
        requestedRoutes.single.arguments
        as MealDetailsArgs;

        expect(args.mealId, _meal.id);

        expect(
          tester.takeException(),
          isNull,
        );
      },
    );

    testWidgets(
      'dark mode preserves recipe navigation',
          (tester) async {
        repository.items.add(_recipe);

        await openFavorites(
          tester,
          initialTab: FavoriteType.recipe,
          brightness: Brightness.dark,
        );

        await tapCard(tester, _recipe);

        final args =
        requestedRoutes.single.arguments
        as RecipeDetailsArgs;

        expect(args.recipeId, _recipe.id);

        expect(
          tester.takeException(),
          isNull,
        );
      },
    );
  });
}
