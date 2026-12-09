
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

import 'package:nutrivision/features/food_analysis/domain/entities/food_item_entity.dart';
import 'package:nutrivision/features/food_analysis/presentation/cubit/food_details_cubit.dart';
import 'package:nutrivision/features/food_analysis/presentation/screens/food_details_screen.dart';

import 'package:nutrivision/l10n/app_localizations.dart';

const liquidFood = FoodItemEntity(
  id: 'test_liquid_food',
  name: 'Test Protein Drink',
  preparation: '',
  emoji: '🥛',
  category: 'Dairy',
  servingLabel: '100 ml',
  servingUnit: ServingUnit.milliliters,
  defaultServingGrams: 100,
  detailServingGrams: 100,
  caloriesPer100g: 80,
  proteinPer100g: 10,
  carbsPer100g: 6,
  fatPer100g: 2,
  source: FoodSource.manual,
);

Widget buildTestApp({
  FoodItemEntity? food,
  Locale locale = const Locale('en'),
  ThemeMode themeMode = ThemeMode.light,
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
      home: FoodDetailsScreen(
        foodId: food?.id ?? 'food_chicken_breast',
        initialFood: food,
      ),
    ),
  );
}

void configureScreen(WidgetTester tester) {
  tester.view.physicalSize = const Size(440, 956);
  tester.view.devicePixelRatio = 1.0;

  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
}

FoodDetailsCubit detailsCubit(WidgetTester tester) {
  final context = tester.element(
    find.byType(BlocBuilder<
        FoodDetailsCubit,
        dynamic>).first,
  );

  return context.read<FoodDetailsCubit>();
}

Future<void> openServingSheet(
    WidgetTester tester, {
      FoodItemEntity? food,
      Locale locale = const Locale('en'),
      ThemeMode themeMode = ThemeMode.light,
    }) async {
  configureScreen(tester);

  await tester.pumpWidget(
    buildTestApp(
      food: food,
      locale: locale,
      themeMode: themeMode,
    ),
  );

  await tester.pumpAndSettle();

  final editButton = find.byIcon(Icons.edit_outlined);

  expect(editButton, findsOneWidget);

  await tester.ensureVisible(editButton);
  await tester.tap(editButton);
  await tester.pumpAndSettle();

  expect(find.byType(TextField), findsOneWidget);
  expect(find.byType(Slider), findsOneWidget);
}

Future<void> enterAmount(
    WidgetTester tester,
    String amount,
    ) async {
  await tester.enterText(
    find.byType(TextField),
    amount,
  );

  await tester.pumpAndSettle();
}

Future<void> applyAmount(
    WidgetTester tester,
    ) async {
  final context = tester.element(
    find.byType(TextField),
  );

  final l10n = AppLocalizations.of(context);

  final applyButton = find.text(
    l10n.applyServing,
  );

  await tester.ensureVisible(applyButton);
  await tester.tap(applyButton);
  await tester.pumpAndSettle();
}

String inputValue(WidgetTester tester) {
  return tester
      .widget<TextField>(find.byType(TextField))
      .controller!
      .text;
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
          uid: 'serving_size_test_user',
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

  group('Serving Size Widget Tests', () {
    testWidgets(
      'opens sheet with current serving amount',
          (tester) async {
        await openServingSheet(tester);

        expect(inputValue(tester), '200');

        expect(
          tester.widget<Slider>(
            find.byType(Slider),
          ).value,
          200,
        );

        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'quick preset updates input and slider',
          (tester) async {
        await openServingSheet(tester);

        await tester.tap(
          find.widgetWithText(ChoiceChip, '100 g'),
        );

        await tester.pumpAndSettle();

        expect(inputValue(tester), '100');

        expect(
          tester.widget<Slider>(
            find.byType(Slider),
          ).value,
          100,
        );

        final chip = tester.widget<ChoiceChip>(
          find.widgetWithText(ChoiceChip, '100 g'),
        );

        expect(chip.selected, isTrue);
      },
    );

    testWidgets(
      'accepts decimal serving amount',
          (tester) async {
        await openServingSheet(tester);

        await enterAmount(tester, '75.5');

        expect(
          tester.widget<Slider>(
            find.byType(Slider),
          ).value,
          closeTo(75.5, 0.001),
        );

        await applyAmount(tester);

        expect(find.byType(TextField), findsNothing);

        expect(
          find.text('75.5 g'),
          findsOneWidget,
        );

        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'accepts minimum serving amount',
          (tester) async {
        await openServingSheet(tester);

        await enterAmount(tester, '10');
        await applyAmount(tester);

        expect(
          find.text('10 g'),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      'accepts maximum serving amount',
          (tester) async {
        await openServingSheet(tester);

        await enterAmount(tester, '1500');
        await applyAmount(tester);

        expect(
          find.text('1,500 g'),
          findsOneWidget,
        );
      },
    );

    for (final invalid in [
      '',
      '0',
      '-50',
      '1501',
      '75.555',
      'abc',
      'NaN',
    ]) {
      testWidgets(
        'rejects invalid serving input: "$invalid"',
            (tester) async {
          await openServingSheet(tester);

          await enterAmount(tester, invalid);

          final field = tester.widget<TextField>(
            find.byType(TextField),
          );

          expect(
            field.decoration?.errorText,
            isNotNull,
          );

          final context = tester.element(
            find.byType(TextField),
          );

          final l10n = AppLocalizations.of(context);

          final applyButton = find.text(
            l10n.applyServing,
          );

          await tester.ensureVisible(applyButton);
          await tester.tap(applyButton);
          await tester.pumpAndSettle();

          // Invalid input must not close the sheet.
          expect(
            find.byType(TextField),
            findsOneWidget,
          );

          expect(tester.takeException(), isNull);
        },
      );
    }

    testWidgets(
      'accepts Arabic digits and decimal separator',
          (tester) async {
        await openServingSheet(tester);

        await enterAmount(tester, '٧٥٫٥');

        expect(
          tester.widget<Slider>(
            find.byType(Slider),
          ).value,
          closeTo(75.5, 0.001),
        );

        await applyAmount(tester);

        expect(
          find.text('75.5 g'),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      'accepts comma decimal separator',
          (tester) async {
        await openServingSheet(tester);

        await enterAmount(tester, '75,5');

        await applyAmount(tester);

        expect(
          find.text('75.5 g'),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      'cancel preserves original serving amount',
          (tester) async {
        await openServingSheet(tester);

        await enterAmount(tester, '75.5');

        final context = tester.element(
          find.byType(TextField),
        );

        Navigator.of(context).pop();

        await tester.pumpAndSettle();

        expect(
          find.text('200 g'),
          findsOneWidget,
        );

        expect(
          find.text('330'),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      'valid preset recovers from invalid input',
          (tester) async {
        await openServingSheet(tester);

        await enterAmount(tester, '1501');

        expect(
          tester.widget<TextField>(
            find.byType(TextField),
          ).decoration?.errorText,
          isNotNull,
        );

        await tester.tap(
          find.widgetWithText(ChoiceChip, '100 g'),
        );

        await tester.pumpAndSettle();

        expect(inputValue(tester), '100');

        expect(
          tester.widget<TextField>(
            find.byType(TextField),
          ).decoration?.errorText,
          isNull,
        );

        await applyAmount(tester);

        expect(
          find.text('165'),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      'liquid food uses milliliter presets',
          (tester) async {
        await openServingSheet(
          tester,
          food: liquidFood,
        );

        expect(
          find.widgetWithText(
            ChoiceChip,
            '330 ml',
          ),
          findsOneWidget,
        );

        await tester.tap(
          find.widgetWithText(
            ChoiceChip,
            '330 ml',
          ),
        );

        await tester.pumpAndSettle();

        expect(inputValue(tester), '330');

        await applyAmount(tester);

        expect(
          find.text('264'),
          findsOneWidget,
        );

        expect(
          find.text('330 ml'),
          findsWidgets,
        );
      },
    );

    testWidgets(
      'recalculates nutrition after serving change',
          (tester) async {
        await openServingSheet(tester);

        await enterAmount(tester, '100');
        await applyAmount(tester);

        expect(find.text('165'), findsOneWidget);
        expect(find.text('31 g'), findsOneWidget);
      },
    );

    testWidgets(
      'serving editor works in dark theme',
          (tester) async {
        await openServingSheet(
          tester,
          themeMode: ThemeMode.dark,
        );

        final context = tester.element(
          find.byType(TextField),
        );

        expect(
          Theme.of(context).brightness,
          Brightness.dark,
        );

        await enterAmount(tester, '75.5');
        await applyAmount(tester);

        expect(
          find.text('75.5 g'),
          findsOneWidget,
        );

        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'serving editor supports Arabic RTL layout',
          (tester) async {
        await openServingSheet(
          tester,
          locale: const Locale('ar'),
        );

        final context = tester.element(
          find.byType(TextField),
        );

        expect(
          Directionality.of(context),
          TextDirection.rtl,
        );

        await enterAmount(tester, '٧٥٫٥');

        expect(
          tester.widget<Slider>(
            find.byType(Slider),
          ).value,
          closeTo(75.5, 0.001),
        );

        await applyAmount(tester);

        expect(find.byType(TextField), findsNothing);
        expect(tester.takeException(), isNull);
      },
    );
  });
}
