
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_auth_mocks/firebase_auth_mocks.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:nutrivision/core/di/injection_container.dart';
import 'package:nutrivision/core/routes/app_routes.dart';
import 'package:nutrivision/core/services/prefs_service.dart';
import 'package:nutrivision/core/theme/dark_theme.dart';
import 'package:nutrivision/core/theme/light_theme.dart';
import 'package:nutrivision/core/theme/theme_cubit.dart';
import 'package:nutrivision/core/widgets/food_image_widget.dart';

import 'package:nutrivision/features/home/presentation/screens/home_screen.dart';
import 'package:nutrivision/features/home/presentation/widgets/home_widgets.dart';
import 'package:nutrivision/features/meal_tracking/models/meal.dart';
import 'package:nutrivision/features/food_analysis/presentation/screens/search_food_screen.dart';

import 'package:nutrivision/l10n/app_localizations.dart';

const testMeal = Meal(
  id: 'test-home-meal',
  type: 'Lunch',
  icon: '🍎',
  name: 'Lunch',
  time: '12:02 PM',
  kcal: 506,
  protein: 26,
  carbs: 93,
  fat: 2,
  assetPath: 'assets/images/foods/apple.webp',
  foodEmoji: '🍎',
  foodNames: [
    'Apple',
    'Tuna in Water',
    'Banana',
  ],
  itemCount: 3,
);

void configureScreen(WidgetTester tester) {
  tester.view.physicalSize =
  const Size(440, 956);

  tester.view.devicePixelRatio = 1;

  addTearDown(
    tester.view.resetPhysicalSize,
  );

  addTearDown(
    tester.view.resetDevicePixelRatio,
  );
}

Widget buildTestApp({
  required Widget home,
  Locale locale = const Locale('en'),
  ThemeMode themeMode = ThemeMode.light,
  RouteFactory? routeFactory,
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
      onGenerateRoute:
      routeFactory ?? AppRoutes.onGenerateRoute,
      home: home,
    ),
  );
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
          uid: 'home_interaction_user',
          email: 'home@example.com',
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

  group('Home meal presentation', () {
    testWidgets(
      'home displays food name and additional items',
          (tester) async {
        configureScreen(tester);

        await tester.pumpWidget(
          buildTestApp(
            home: const HomeScreen(
              initialMeals: [testMeal],
            ),
          ),
        );

        await tester.pumpAndSettle();

        final mealTile = find.byType(MealTile);

        await tester.ensureVisible(mealTile);

        expect(
          find.descendant(
            of: mealTile,
            matching: find.text('Apple'),
          ),
          findsOneWidget,
        );

        expect(
          find.text('+2 more foods'),
          findsOneWidget,
        );

        expect(
          find.text('3 items • 12:02 PM'),
          findsOneWidget,
        );

        expect(
          tester.takeException(),
          isNull,
        );
      },
    );

    testWidgets(
      'home meal uses supplied food image',
          (tester) async {
        configureScreen(tester);

        await tester.pumpWidget(
          buildTestApp(
            home: const HomeScreen(
              initialMeals: [testMeal],
            ),
          ),
        );

        await tester.pumpAndSettle();

        final mealTile = find.byType(MealTile);

        await tester.ensureVisible(mealTile);

        final imageFinder = find.descendant(
          of: mealTile,
          matching: find.byType(FoodImageWidget),
        );

        expect(imageFinder, findsOneWidget);

        final image =
        tester.widget<FoodImageWidget>(
          imageFinder,
        );

        expect(
          image.assetPath,
          'assets/images/foods/apple.webp',
        );

        expect(image.emoji, '🍎');

        expect(
          tester.takeException(),
          isNull,
        );
      },
    );

    testWidgets(
      'meal nutrition values remain visible',
          (tester) async {
        configureScreen(tester);

        await tester.pumpWidget(
          buildTestApp(
            home: const HomeScreen(
              initialMeals: [testMeal],
            ),
          ),
        );

        await tester.pumpAndSettle();

        final mealTile = find.byType(MealTile);

        await tester.ensureVisible(mealTile);

        expect(
          find.descendant(
            of: mealTile,
            matching: find.text('506 kcal'),
          ),
          findsOneWidget,
        );

        expect(
          find.descendant(
            of: mealTile,
            matching: find.text('26 g Protein'),
          ),
          findsOneWidget,
        );

        expect(
          tester.takeException(),
          isNull,
        );
      },
    );

    testWidgets(
      'meal tile opens details route with correct meal id',
          (tester) async {
        configureScreen(tester);

        RouteSettings? capturedRoute;

        await tester.pumpWidget(
          buildTestApp(
            home: const HomeScreen(
              initialMeals: [testMeal],
            ),
            routeFactory: (settings) {
              if (settings.name ==
                  AppRoutes.mealDetails) {
                capturedRoute = settings;

                return MaterialPageRoute<void>(
                  settings: settings,
                  builder: (_) => const Scaffold(
                    body: Center(
                      child: Text(
                        'Test Meal Details',
                      ),
                    ),
                  ),
                );
              }

              return AppRoutes.onGenerateRoute(
                settings,
              );
            },
          ),
        );

        await tester.pumpAndSettle();

        final mealTile = find.byType(MealTile);

        await tester.ensureVisible(mealTile);

        await tester.tap(mealTile);
        await tester.pumpAndSettle();

        expect(
          capturedRoute?.name,
          AppRoutes.mealDetails,
        );

        final args =
        capturedRoute?.arguments
        as MealDetailsArgs;

        expect(args.mealId, 'test-home-meal');

        expect(
          find.text('Test Meal Details'),
          findsOneWidget,
        );

        expect(
          tester.takeException(),
          isNull,
        );
      },
    );
  });

  group('Home actions', () {
    testWidgets(
      'Add Food remains available after logging meals',
          (tester) async {
        configureScreen(tester);

        await tester.pumpWidget(
          buildTestApp(
            home: const HomeScreen(
              initialMeals: [testMeal],
            ),
          ),
        );

        await tester.pumpAndSettle();

        final button = find.text('Add Food');

        await tester.ensureVisible(button);

        expect(button, findsOneWidget);
        expect(
          find.byType(MealTile),
          findsOneWidget,
        );

        expect(
          tester.takeException(),
          isNull,
        );
      },
    );

    testWidgets(
      'Add Food opens actual Search Food screen',
          (tester) async {
        configureScreen(tester);

        await tester.pumpWidget(
          buildTestApp(
            home: const HomeScreen(
              initialMeals: [testMeal],
            ),
          ),
        );

        await tester.pumpAndSettle();

        final button = find.text('Add Food');

        await tester.ensureVisible(button);
        await tester.tap(button);
        await tester.pumpAndSettle();

        expect(
          find.byType(SearchFoodScreen),
          findsOneWidget,
        );

        expect(
          find.text('Search Food'),
          findsOneWidget,
        );

        expect(
          tester.takeException(),
          isNull,
        );
      },
    );

    testWidgets(
      'See all invokes its navigation callback',
          (tester) async {
        configureScreen(tester);

        int tapCount = 0;

        await tester.pumpWidget(
          buildTestApp(
            home: HomeScreen(
              initialMeals: const [testMeal],
              onSeeAllMeals: () {
                tapCount++;
              },
            ),
          ),
        );

        await tester.pumpAndSettle();

        final button = find.text('See all');

        await tester.ensureVisible(button);
        await tester.tap(button);
        await tester.pump();

        expect(tapCount, 1);

        expect(
          tester.takeException(),
          isNull,
        );
      },
    );
  });

  group('Home localization and theme', () {
    testWidgets(
      'Arabic home supports RTL and localized actions',
          (tester) async {
        configureScreen(tester);

        await tester.pumpWidget(
          buildTestApp(
            locale: const Locale('ar'),
            home: const HomeScreen(
              initialMeals: [testMeal],
            ),
          ),
        );

        await tester.pumpAndSettle();

        final button = find.text('إضافة طعام');

        await tester.ensureVisible(button);

        expect(button, findsOneWidget);

        final homeContext = tester.element(
          find.byType(HomeScreen),
        );

        expect(
          Directionality.of(homeContext),
          TextDirection.rtl,
        );

        expect(
          find.text('وجبات اليوم'),
          findsOneWidget,
        );

        expect(
          tester.takeException(),
          isNull,
        );
      },
    );

    testWidgets(
      'food presentation works in dark mode',
          (tester) async {
        configureScreen(tester);

        await tester.pumpWidget(
          buildTestApp(
            themeMode: ThemeMode.dark,
            home: const HomeScreen(
              initialMeals: [testMeal],
            ),
          ),
        );

        await tester.pumpAndSettle();

        final mealTile = find.byType(MealTile);

        await tester.ensureVisible(mealTile);

        final tileContext =
        tester.element(mealTile);

        expect(
          Theme.of(tileContext).brightness,
          Brightness.dark,
        );

        expect(
          find.text('Apple'),
          findsOneWidget,
        );

        expect(
          find.text('+2 more foods'),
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
