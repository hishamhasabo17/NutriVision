import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nutrivision/core/di/injection_container.dart';
import 'package:nutrivision/core/routes/app_routes.dart';
import 'package:nutrivision/core/services/prefs_service.dart';
import 'package:nutrivision/core/theme/dark_theme.dart';
import 'package:nutrivision/core/theme/light_theme.dart';
import 'package:nutrivision/core/theme/theme_cubit.dart';
import 'package:nutrivision/features/favorites/domain/entities/favorite_item_entity.dart';
import 'package:nutrivision/features/favorites/presentation/screens/favorites_screen.dart';
import 'package:nutrivision/features/favorites/presentation/widgets/favorites_tab_bar.dart';
import 'package:nutrivision/features/food_analysis/presentation/screens/food_details_screen.dart';
import 'package:nutrivision/features/food_analysis/presentation/screens/search_food_screen.dart';
import 'package:nutrivision/features/goals/presentation/screens/goals_screen.dart';
import 'package:nutrivision/features/meal_history/view/meal_history_screen.dart';
import 'package:nutrivision/features/meal_tracking/presentation/screens/meal_details_screen.dart';
import 'package:nutrivision/features/progress/view/progress_screen.dart';
import 'package:nutrivision/features/recommendations/presentation/screens/recipe_details_screen.dart';
import 'package:nutrivision/l10n/app_localizations.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_auth_mocks/firebase_auth_mocks.dart';
Widget _buildTestApp({
  required Widget home,
  ThemeMode themeMode = ThemeMode.light,
  Locale locale = const Locale('en'),
}) {
  return BlocProvider<ThemeCubit>(
    create: (_) => ThemeCubit(),
    child: MaterialApp(
      theme: LightTheme.theme,
      darkTheme: DarkTheme.theme,
      themeMode: themeMode,
      locale: locale,
      localizationsDelegates:
      AppLocalizations.localizationsDelegates,
      supportedLocales:
      AppLocalizations.supportedLocales,
      onGenerateRoute: AppRoutes.onGenerateRoute,
      home: home,
    ),
  );
}

void _configureScreen(WidgetTester tester) {
  tester.view.physicalSize = const Size(440, 956);
  tester.view.devicePixelRatio = 1.0;

  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
}

// Wait for the search debounce and UI updates.
Future<void> _waitForSearch(
    WidgetTester tester,
    ) async {
  await tester.pump(
    const Duration(milliseconds: 500),
  );

  await tester.pumpAndSettle();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();


  setUp(() async {
    await sl.reset();

    SharedPreferences.setMockInitialValues({});

    await PrefsService.init();

    await initServiceLocator(
      useMockFoodData: true,
    );

    await sl.unregister<FirebaseAuth>();

    sl.registerSingleton<FirebaseAuth>(
      MockFirebaseAuth(
        signedIn: true,
        mockUser: MockUser(
          uid: 'integration_test_user',
          email: 'test@example.com',
        ),
      ),
    );

    await sl.unregister<FirebaseFirestore>();

    sl.registerSingleton<FirebaseFirestore>(
      FakeFirebaseFirestore(),
    );
  });


  tearDown(() async {
    await sl.reset();
  });

  testWidgets(
    'Goals, meal history and progress use dark theme colors',
    (tester) async {
      _configureScreen(tester);

      await tester.pumpWidget(
        _buildTestApp(
          home: const GoalsScreen(),
          themeMode: ThemeMode.dark,
        ),
      );
      await tester.pumpAndSettle();

      final goalsContext = tester.element(find.byType(GoalsScreen));
      final goalsLocalization = AppLocalizations.of(goalsContext);
      expect(
        tester.widget<Text>(
          find.text(goalsLocalization.dailyCalories),
        ).style?.color,
        DarkTheme.secondaryText,
      );
      expect(
        tester.widget<Scaffold>(find.byType(Scaffold).first).backgroundColor,
        DarkTheme.background,
      );

      await tester.pumpWidget(
        _buildTestApp(
          home: const MealHistoryScreen(),
          themeMode: ThemeMode.dark,
        ),
      );
      await tester.pumpAndSettle();

      final historyContext =
          tester.element(find.byType(MealHistoryScreen));
      final historyLocalization = AppLocalizations.of(historyContext);
      expect(
        tester.widget<Text>(
          find.text(historyLocalization.dailyTotal),
        ).style?.color,
        DarkTheme.secondaryText,
      );
      expect(
        tester.widget<Scaffold>(find.byType(Scaffold).first).backgroundColor,
        DarkTheme.background,
      );

      await tester.pumpWidget(
        _buildTestApp(
          home: const ProgressScreen(),
          themeMode: ThemeMode.dark,
        ),
      );
      await tester.pumpAndSettle();

      final progressContext =
          tester.element(find.byType(ProgressScreen));
      final progressLocalization = AppLocalizations.of(progressContext);
      expect(
        tester.widget<Text>(
          find.text(progressLocalization.yourProgress),
        ).style?.color,
        DarkTheme.primaryText,
      );
      expect(
        tester.widget<Scaffold>(find.byType(Scaffold).first).backgroundColor,
        DarkTheme.background,
      );
      expect(tester.takeException(), isNull);
    },
  );

  // TEST 1
  testWidgets(
    'Search Food filters, shows empty state, and opens Food Details',
        (tester) async {
      _configureScreen(tester);

      await tester.pumpWidget(
        _buildTestApp(
          home: const SearchFoodScreen(),
        ),
      );

      await tester.pumpAndSettle();

      expect(
        find.text('Search Food'),
        findsOneWidget,
      );

      expect(
        find.text('Popular Categories'),
        findsOneWidget,
      );

      expect(
        find.text('Chicken Breast'),
        findsOneWidget,
      );

      expect(
        find.text('Boiled Egg'),
        findsOneWidget,
      );

      expect(
        find.text('Tuna in Water'),
        findsOneWidget,
      );

      // Category filtering.
      await tester.tap(find.text('Eggs'));
      await tester.pumpAndSettle();

      expect(
        find.text('Boiled Egg'),
        findsOneWidget,
      );

      expect(
        find.text('Chicken Breast'),
        findsNothing,
      );

      // Empty search results.
      await tester.enterText(
        find.byType(TextField),
        'NonexistentFood123',
      );

      // Wait for the 450ms search debounce.
      await _waitForSearch(tester);

      expect(
        find.text('No foods found'),
        findsOneWidget,
      );

      // Clear filters.
      await tester.ensureVisible(
        find.text('Clear filters'),
      );

      await tester.tap(
        find.text('Clear filters'),
      );

      await tester.pumpAndSettle();

      expect(
        find.text('Chicken Breast'),
        findsOneWidget,
      );

      // Open food details.
      await tester.tap(
        find.text('Chicken Breast'),
      );

      await tester.pumpAndSettle();

      expect(
        find.byType(FoodDetailsScreen),
        findsOneWidget,
      );

      expect(find.text('330'), findsOneWidget);
      expect(find.text('62 g'), findsOneWidget);

      expect(tester.takeException(), isNull);
    },
  );

  // TEST 2
  testWidgets(
    'Food Details recalculates serving, adds to meal, and syncs favorites',
        (tester) async {
      _configureScreen(tester);

      await tester.pumpWidget(
        _buildTestApp(
          home: const FoodDetailsScreen(
            foodId: 'food_chicken_breast',
          ),
        ),
      );

      await tester.pumpAndSettle();

      expect(
        find.text('Chicken Breast'),
        findsOneWidget,
      );

      expect(find.text('330'), findsOneWidget);
      expect(find.text('200 g'), findsOneWidget);

      // Change serving size.
      await tester.ensureVisible(
        find.text('Serving Size'),
      );

      await tester.tap(
        find.text('Serving Size'),
      );

      await tester.pumpAndSettle();

      await tester.tap(find.text('100 g'));
      await tester.pumpAndSettle();

      await tester.tap(
        find.text('Apply Serving'),
      );

      await tester.pumpAndSettle();

      expect(find.text('165'), findsOneWidget);
      expect(find.text('31 g'), findsOneWidget);

      // Toggle favorite.
      expect(
        find.text('Added to Favorites'),
        findsOneWidget,
      );

      await tester.ensureVisible(
        find.text('Added to Favorites'),
      );

      await tester.tap(
        find.text('Added to Favorites'),
      );

      await tester.pumpAndSettle();

      expect(
        find.text('Add to Favorites'),
        findsOneWidget,
      );

      // Add food to meal.
      await tester.ensureVisible(
        find.text('Add to Meal'),
      );

      await tester.tap(
        find.text('Add to Meal'),
      );

      await tester.pumpAndSettle();

      expect(
        find.byType(MealDetailsScreen),
        findsOneWidget,
      );

      expect(
        find.text('Grilled Chicken Bowl'),
        findsOneWidget,
      );

      expect(tester.takeException(), isNull);
    },
  );

  // TEST 3
  testWidgets(
    'Meal Details keeps live totals consistent when removing items',
        (tester) async {
      _configureScreen(tester);

      await tester.pumpWidget(
        _buildTestApp(
          home: const MealDetailsScreen(),
        ),
      );

      await tester.pumpAndSettle();

      expect(
        find.text('Grilled Chicken Bowl'),
        findsOneWidget,
      );

      expect(find.text('570'), findsOneWidget);

      expect(
        find.text('Chicken Breast'),
        findsOneWidget,
      );

      expect(
        find.text('White Rice'),
        findsOneWidget,
      );

      expect(
        find.text('Salad'),
        findsOneWidget,
      );

      final removeButtons = find.byTooltip(
        'Remove food',
      );

      await tester.ensureVisible(
        removeButtons.first,
      );

      await tester.tap(removeButtons.first);
      await tester.pumpAndSettle();

      expect(
        find.text('Chicken Breast'),
        findsNothing,
      );

      expect(find.text('240'), findsOneWidget);

      await tester.ensureVisible(
        find.text('+ Add Food'),
      );

      await tester.tap(
        find.text('+ Add Food'),
      );

      await tester.pumpAndSettle();

      expect(
        find.byType(SearchFoodScreen),
        findsOneWidget,
      );

      expect(tester.takeException(), isNull);
    },
  );

  // TEST 4
  testWidgets(
    'Recipe Details syncs Save Recipe with Favorites screen',
        (tester) async {
      _configureScreen(tester);

      await tester.pumpWidget(
        _buildTestApp(
          home: const RecipeDetailsScreen(),
        ),
      );

      await tester.pumpAndSettle();

      expect(
        find.text('Lemon Herb Chicken Bowl'),
        findsOneWidget,
      );

      expect(
        find.text('✦ AI Generated'),
        findsOneWidget,
      );

      expect(find.text('★ 4.8'), findsOneWidget);
      expect(find.text('480'), findsOneWidget);
      expect(find.text('52 g'), findsOneWidget);
      expect(find.text('20 min'), findsOneWidget);
      expect(find.text('Easy'), findsOneWidget);

      await tester.ensureVisible(
        find.text('Save Recipe'),
      );

      await tester.tap(
        find.text('Save Recipe'),
      );

      await tester.pumpAndSettle();

      expect(find.text('Saved'), findsOneWidget);

      await tester.tap(find.text('Favorites'));
      await tester.pumpAndSettle();

      expect(
        find.byType(FavoritesScreen),
        findsOneWidget,
      );

      expect(
        find.text('Lemon Herb Chicken Bowl'),
        findsOneWidget,
      );

      expect(tester.takeException(), isNull);
    },
  );

  // TEST 5
  testWidgets(
    'Favorites switches tabs, removes items, and renders in dark theme',
        (tester) async {
      _configureScreen(tester);

      await tester.pumpWidget(
        _buildTestApp(
          home: const FavoritesScreen(),
          themeMode: ThemeMode.dark,
        ),
      );

      await tester.pumpAndSettle();

      expect(
        find.text('Favorites'),
        findsOneWidget,
      );

      expect(
        find.text('Chicken Breast'),
        findsOneWidget,
      );

      final favoritesContext = tester.element(
        find.byType(FavoritesScreen),
      );

      expect(
        Theme.of(favoritesContext).brightness,
        Brightness.dark,
      );

      Finder findTab(String label) {
        return find.descendant(
          of: find.byType(FavoritesTabBar),
          matching: find.text(label),
        );
      }

      // Recipes tab.
      await tester.tap(findTab('Recipes'));
      await tester.pumpAndSettle();

      expect(
        find.text('No saved recipes yet'),
        findsOneWidget,
      );

      // Meals tab.
      await tester.tap(findTab('Meals'));
      await tester.pumpAndSettle();

      expect(
        find.text('Grilled Chicken Bowl'),
        findsOneWidget,
      );

      // Foods tab.
      await tester.tap(findTab('Foods'));
      await tester.pumpAndSettle();

      // Remove favorite.
      final removeButtons = find.byTooltip(
        'Remove from Favorites',
      );

      await tester.ensureVisible(
        removeButtons.first,
      );

      await tester.tap(removeButtons.first);
      await tester.pumpAndSettle();

      expect(
        find.text('Chicken Breast'),
        findsNothing,
      );

      expect(tester.takeException(), isNull);
    },
  );

  // TEST 6
  testWidgets(
    'Favorites opens Food Details directly on tap',
        (tester) async {
      _configureScreen(tester);

      await tester.pumpWidget(
        _buildTestApp(
          home: const FavoritesScreen(
            initialTab: FavoriteType.food,
          ),
        ),
      );

      await tester.pumpAndSettle();

      await tester.tap(
        find.text('Chicken Breast'),
      );

      await tester.pumpAndSettle();

      expect(
        find.byType(FoodDetailsScreen),
        findsOneWidget,
      );

      expect(tester.takeException(), isNull);
    },
  );

  // TEST 7 - Arabic localization.
  testWidgets(
    'Arabic Food Search renders RTL and preserves category filtering',
        (tester) async {
      _configureScreen(tester);

      await tester.pumpWidget(
        _buildTestApp(
          home: const SearchFoodScreen(),
          locale: const Locale('ar'),
        ),
      );

      await tester.pumpAndSettle();

      final context = tester.element(
        find.byType(SearchFoodScreen),
      );

      final l10n = AppLocalizations.of(context);

      expect(
        Localizations.localeOf(context).languageCode,
        'ar',
      );

      expect(
        Directionality.of(context),
        TextDirection.rtl,
      );

      expect(
        find.text(l10n.searchFood),
        findsOneWidget,
      );

      expect(
        find.text(l10n.popularCategories),
        findsOneWidget,
      );

      expect(
        find.text('صدر الدجاج'),
        findsOneWidget,
      );

      expect(
        find.text('بيض مسلوق'),
        findsOneWidget,
      );

      expect(
        find.text('Chicken Breast'),
        findsNothing,
      );

      // Arabic category label must still
      // filter using the original category.
      await tester.tap(
        find.text(l10n.categoryEggs),
      );

      await tester.pumpAndSettle();

      expect(
        find.text('بيض مسلوق'),
        findsOneWidget,
      );

      expect(
        find.text('صدر الدجاج'),
        findsNothing,
      );

      await tester.tap(
        find.text('بيض مسلوق'),
      );

      await tester.pumpAndSettle();

      expect(
        find.byType(FoodDetailsScreen),
        findsOneWidget,
      );

      expect(
        find.text('بيض مسلوق'),
        findsOneWidget,
      );

      expect(
        find.text(l10n.servingSize),
        findsOneWidget,
      );

      expect(tester.takeException(), isNull);
    },
  );
}
