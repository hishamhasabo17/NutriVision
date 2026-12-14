
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:nutrivision/core/di/injection_container.dart';
import 'package:nutrivision/core/routes/app_routes.dart';

import 'package:nutrivision/features/food_analysis/domain/entities/food_item_entity.dart';
import 'package:nutrivision/features/food_analysis/domain/usecases/save_manual_food_usecase.dart';

import 'package:nutrivision/features/food_analysis/presentation/cubit/manual_food_cubit.dart';
import 'package:nutrivision/features/food_analysis/presentation/screens/manual_food_entry_screen.dart';
import 'package:nutrivision/features/food_analysis/presentation/screens/barcode_lookup_screen.dart';
import 'package:nutrivision/features/food_analysis/presentation/screens/food_details_screen.dart';
import 'package:nutrivision/features/food_analysis/presentation/screens/search_food_screen.dart';

import 'package:nutrivision/l10n/app_localizations.dart';

import 'manual_food_cubit_test.dart'
    show FakeManualFoodRepository;

// --------------------------------------------------
// Test keys.
// --------------------------------------------------

const openManualFoodKey = ValueKey(
  'test_open_manual_food',
);

const detailsScreenKey = ValueKey(
  'test_food_details_screen',
);

const closeDetailsKey = ValueKey(
  'test_close_food_details',
);

// --------------------------------------------------
// Test harness.
// --------------------------------------------------

class ManualFoodNavigationHarness extends StatefulWidget {
  final String? targetMealId;
  final Locale locale;

  const ManualFoodNavigationHarness({
    super.key,
    this.targetMealId,
    this.locale = const Locale('en'),
  });

  @override
  State<ManualFoodNavigationHarness> createState() =>
      ManualFoodNavigationHarnessState();
}

class ManualFoodNavigationHarnessState
    extends State<ManualFoodNavigationHarness> {
  bool? navigationResult;

  int successfulRefreshes = 0;

  FoodDetailsArgs? receivedDetailsArgs;

  Future<void> _openManualFood(
      BuildContext context,
      ) async {
    final result = await Navigator.pushNamed<bool>(
      context,
      AppRoutes.manualFoodEntry,
      arguments: ManualFoodEntryArgs(
        targetMealId: widget.targetMealId,
      ),
    );

    if (!mounted) {
      return;
    }

    setState(() {
      navigationResult = result;

      if (result == true) {
        successfulRefreshes++;
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      locale: widget.locale,

      localizationsDelegates:
      AppLocalizations.localizationsDelegates,

      supportedLocales:
      AppLocalizations.supportedLocales,

      onGenerateRoute: (settings) {
        if (settings.name == AppRoutes.foodDetails) {
          receivedDetailsArgs =
          settings.arguments as FoodDetailsArgs;

          return MaterialPageRoute<void>(
            settings: settings,
            builder: (context) {
              return Scaffold(
                key: detailsScreenKey,
                body: Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        receivedDetailsArgs!.foodId,
                      ),
                      TextButton(
                        key: closeDetailsKey,
                        onPressed: () {
                          Navigator.of(context).pop();
                        },
                        child: const Text('Close details'),
                      ),
                    ],
                  ),
                ),
              );
            },
          );
        }

        return AppRoutes.onGenerateRoute(
          settings,
        );
      },

      home: Scaffold(
        body: Builder(
          builder: (context) {
            return Center(
              child: FilledButton(
                key: openManualFoodKey,
                onPressed: () =>
                    _openManualFood(context),
                child: const Text(
                  'Open manual food',
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

// --------------------------------------------------
// Widget test helpers.
// --------------------------------------------------

Future<void> configureScreen(
    WidgetTester tester,
    ) async {
  tester.view.physicalSize =
  const Size(800, 1800);

  tester.view.devicePixelRatio = 1;

  addTearDown(
    tester.view.resetPhysicalSize,
  );

  addTearDown(
    tester.view.resetDevicePixelRatio,
  );
}

Future<void> openManualFoodScreen(
    WidgetTester tester, {
      String? targetMealId,
      Locale locale = const Locale('en'),
      GlobalKey<ManualFoodNavigationHarnessState>? key,
    }) async {
  await configureScreen(tester);

  await tester.pumpWidget(
    ManualFoodNavigationHarness(
      key: key,
      targetMealId: targetMealId,
      locale: locale,
    ),
  );

  await tester.pumpAndSettle();

  await tester.tap(
    find.byKey(openManualFoodKey),
  );

  await tester.pumpAndSettle();

  expect(
    find.byType(ManualFoodEntryScreen),
    findsOneWidget,
  );
}

Future<void> enterField(
    WidgetTester tester,
    String fieldKey,
    String value,
    ) async {
  final field = find.byKey(
    ValueKey(fieldKey),
  );

  await tester.ensureVisible(field);

  await tester.enterText(
    field,
    value,
  );

  await tester.pump();
}

Future<void> fillValidFood(
    WidgetTester tester, {
      String name = 'Homemade sandwich',
      String serving = '150',
      String calories = '350',
      String protein = '25',
      String carbs = '40',
      String fat = '10',
      String? fiber,
      String? sugar,
    }) async {
  await enterField(
    tester,
    'manual_food_name',
    name,
  );

  await enterField(
    tester,
    'manual_food_serving',
    serving,
  );

  await enterField(
    tester,
    'manual_food_calories',
    calories,
  );

  await enterField(
    tester,
    'manual_food_protein',
    protein,
  );

  await enterField(
    tester,
    'manual_food_carbs',
    carbs,
  );

  await enterField(
    tester,
    'manual_food_fat',
    fat,
  );

  if (fiber != null) {
    await enterField(
      tester,
      'manual_food_fiber',
      fiber,
    );
  }

  if (sugar != null) {
    await enterField(
      tester,
      'manual_food_sugar',
      sugar,
    );
  }

  FocusManager.instance.primaryFocus?.unfocus();

  await tester.pumpAndSettle();
}

Future<void> tapSave(
    WidgetTester tester,
    ) async {
  final button = find.byKey(
    const ValueKey('manual_food_save'),
  );

  await tester.ensureVisible(button);

  await tester.pumpAndSettle();

  await tester.tap(button);

  await tester.pumpAndSettle();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late FakeManualFoodRepository repository;

  setUp(() async {
    await sl.reset();

    repository = FakeManualFoodRepository();

    sl.registerFactory<ManualFoodCubit>(
          () => ManualFoodCubit(
        saveManualFoodUseCase:
        SaveManualFoodUseCase(repository),
      ),
    );
  });

  tearDown(() async {
    await sl.reset();
  });

  // --------------------------------------------------
  // Route registration.
  // --------------------------------------------------

  group('Manual Food Route Registration', () {
    test('defines manual food route name', () {
      expect(
        AppRoutes.manualFoodEntry,
        '/manual-food-entry',
      );
    });

    test('manual food arguments support no meal', () {
      const args = ManualFoodEntryArgs();

      expect(args.targetMealId, isNull);
    });

    test('manual food arguments preserve target meal', () {
      const args = ManualFoodEntryArgs(
        targetMealId: 'meal_lunch',
      );

      expect(
        args.targetMealId,
        'meal_lunch',
      );
    });

    test('creates a boolean-result manual food route', () {
      final route = AppRoutes.onGenerateRoute(
        const RouteSettings(
          name: AppRoutes.manualFoodEntry,
        ),
      );

      expect(
        route,
        isA<MaterialPageRoute<bool>>(),
      );

      expect(
        route.settings.name,
        AppRoutes.manualFoodEntry,
      );
    });

    test('preserves route arguments', () {
      const args = ManualFoodEntryArgs(
        targetMealId: 'meal_dinner',
      );

      final route = AppRoutes.onGenerateRoute(
        const RouteSettings(
          name: AppRoutes.manualFoodEntry,
          arguments: args,
        ),
      );

      expect(
        route.settings.arguments,
        same(args),
      );
    });
  });

  // --------------------------------------------------
  // Existing route compatibility.
  // --------------------------------------------------

  group('Existing Food Routes Compatibility', () {
    testWidgets(
      'preserves search food route',
          (tester) async {
        await tester.pumpWidget(
          const MaterialApp(
            home: Scaffold(),
          ),
        );

        final context = tester.element(
          find.byType(Scaffold),
        );

        final route = AppRoutes.onGenerateRoute(
          const RouteSettings(
            name: AppRoutes.searchFood,
            arguments: SearchFoodArgs(
              targetMealId: 'meal_test',
            ),
          ),
        ) as MaterialPageRoute<void>;

        final screen =
        route.builder(context) as SearchFoodScreen;

        expect(
          screen.targetMealId,
          'meal_test',
        );
      },
    );

    testWidgets(
      'preserves barcode lookup route',
          (tester) async {
        await tester.pumpWidget(
          const MaterialApp(
            home: Scaffold(),
          ),
        );

        final context = tester.element(
          find.byType(Scaffold),
        );

        final route = AppRoutes.onGenerateRoute(
          const RouteSettings(
            name: AppRoutes.barcodeLookup,
            arguments: BarcodeLookupArgs(
              targetMealId: 'meal_test',
            ),
          ),
        ) as MaterialPageRoute<void>;

        final screen =
        route.builder(context) as BarcodeLookupScreen;

        expect(
          screen.targetMealId,
          'meal_test',
        );
      },
    );

    testWidgets(
      'preserves food details route',
          (tester) async {
        await tester.pumpWidget(
          const MaterialApp(
            home: Scaffold(),
          ),
        );

        final context = tester.element(
          find.byType(Scaffold),
        );

        final route = AppRoutes.onGenerateRoute(
          const RouteSettings(
            name: AppRoutes.foodDetails,
            arguments: FoodDetailsArgs(
              foodId: 'manual_test_food',
              targetMealId: 'meal_test',
            ),
          ),
        ) as MaterialPageRoute<void>;

        final screen =
        route.builder(context) as FoodDetailsScreen;

        expect(
          screen.foodId,
          'manual_test_food',
        );

        expect(
          screen.targetMealId,
          'meal_test',
        );
      },
    );
  });

  // --------------------------------------------------
  // Manual food form rendering.
  // --------------------------------------------------

  group('Manual Food Form Rendering', () {
    testWidgets(
      'opens manual food entry screen',
          (tester) async {
        await openManualFoodScreen(
          tester,
        );

        expect(
          find.byType(ManualFoodEntryScreen),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      'preserves target meal on manual entry screen',
          (tester) async {
        await openManualFoodScreen(
          tester,
          targetMealId: 'meal_lunch',
        );

        final screen =
        tester.widget<ManualFoodEntryScreen>(
          find.byType(ManualFoodEntryScreen),
        );

        expect(
          screen.targetMealId,
          'meal_lunch',
        );
      },
    );

    testWidgets(
      'renders all manual food input fields',
          (tester) async {
        await openManualFoodScreen(
          tester,
        );

        const fields = [
          'manual_food_name',
          'manual_food_serving',
          'manual_food_unit',
          'manual_food_calories',
          'manual_food_protein',
          'manual_food_carbs',
          'manual_food_fat',
          'manual_food_fiber',
          'manual_food_sugar',
          'manual_food_save',
        ];

        for (final field in fields) {
          expect(
            find.byKey(ValueKey(field)),
            findsOneWidget,
          );
        }
      },
    );

    testWidgets(
      'supports Arabic screen localization',
          (tester) async {
        await openManualFoodScreen(
          tester,
          locale: const Locale('ar'),
        );

        final context = tester.element(
          find.byType(ManualFoodEntryScreen),
        );

        expect(
          Localizations.localeOf(context).languageCode,
          'ar',
        );

        expect(
          Directionality.of(context),
          TextDirection.rtl,
        );
      },
    );
  });

  // --------------------------------------------------
  // Manual food form validation.
  // --------------------------------------------------

  group('Manual Food Form Validation', () {
    testWidgets(
      'does not save an empty form',
          (tester) async {
        await openManualFoodScreen(tester);

        await tapSave(tester);

        expect(repository.createCalls, 0);

        expect(
          find.byType(ManualFoodEntryScreen),
          findsOneWidget,
        );

        expect(
          find.byKey(detailsScreenKey),
          findsNothing,
        );
      },
    );

    testWidgets(
      'rejects serving below minimum',
          (tester) async {
        await openManualFoodScreen(tester);

        await fillValidFood(
          tester,
          serving: '5',
        );

        await tapSave(tester);

        expect(repository.createCalls, 0);

        expect(
          find.byType(ManualFoodEntryScreen),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      'rejects serving above maximum',
          (tester) async {
        await openManualFoodScreen(tester);

        await fillValidFood(
          tester,
          serving: '1501',
        );

        await tapSave(tester);

        expect(repository.createCalls, 0);

        expect(
          find.byKey(detailsScreenKey),
          findsNothing,
        );
      },
    );

    testWidgets(
      'rejects unsupported serving precision',
          (tester) async {
        await openManualFoodScreen(tester);

        await fillValidFood(
          tester,
          serving: '125.755',
        );

        await tapSave(tester);

        expect(repository.createCalls, 0);
      },
    );

    testWidgets(
      'rejects negative nutrition',
          (tester) async {
        await openManualFoodScreen(tester);

        await fillValidFood(
          tester,
          calories: '-100',
        );

        await tapSave(tester);

        expect(repository.createCalls, 0);

        expect(
          find.byType(ManualFoodEntryScreen),
          findsOneWidget,
        );
      },
    );
  });

  // --------------------------------------------------
  // Successful save and navigation.
  // --------------------------------------------------

  group('Manual Food Successful Navigation', () {
    testWidgets(
      'opens food details after successful save',
          (tester) async {
        await openManualFoodScreen(tester);

        await fillValidFood(tester);

        await tapSave(tester);

        expect(repository.createCalls, 1);

        expect(repository.savedFoods, hasLength(1));

        expect(
          find.byKey(detailsScreenKey),
          findsOneWidget,
        );

        expect(
          find.byType(ManualFoodEntryScreen),
          findsNothing,
        );
      },
    );

    testWidgets(
      'passes created food snapshot to details',
          (tester) async {
        final key = GlobalKey<
            ManualFoodNavigationHarnessState>();

        await openManualFoodScreen(
          tester,
          key: key,
        );

        await fillValidFood(tester);

        await tapSave(tester);

        final args =
            key.currentState!.receivedDetailsArgs;

        expect(args, isNotNull);

        expect(
          args!.foodId,
          repository.savedFoods.single.id,
        );

        expect(
          args.initialFood,
          isNotNull,
        );

        expect(
          args.initialFood!.source,
          FoodSource.manual,
        );

        expect(
          args.initialFood!.exactCaloriesForGrams(150),
          closeTo(350, 0.000001),
        );
      },
    );

    testWidgets(
      'preserves target meal after successful save',
          (tester) async {
        final key = GlobalKey<
            ManualFoodNavigationHarnessState>();

        await openManualFoodScreen(
          tester,
          key: key,
          targetMealId: 'meal_target_123',
        );

        await fillValidFood(tester);

        await tapSave(tester);

        expect(
          key.currentState!
              .receivedDetailsArgs!
              .targetMealId,
          'meal_target_123',
        );
      },
    );

    testWidgets(
      'returns true after successful save',
          (tester) async {
        final key = GlobalKey<
            ManualFoodNavigationHarnessState>();

        await openManualFoodScreen(
          tester,
          key: key,
        );

        await fillValidFood(tester);

        await tapSave(tester);

        expect(
          key.currentState!.navigationResult,
          isTrue,
        );

        expect(
          key.currentState!.successfulRefreshes,
          1,
        );
      },
    );

    testWidgets(
      'returns directly to previous screen from details',
          (tester) async {
        await openManualFoodScreen(tester);

        await fillValidFood(tester);

        await tapSave(tester);

        await tester.tap(
          find.byKey(closeDetailsKey),
        );

        await tester.pumpAndSettle();

        expect(
          find.byKey(openManualFoodKey),
          findsOneWidget,
        );

        expect(
          find.byType(ManualFoodEntryScreen),
          findsNothing,
        );
      },
    );

    testWidgets(
      'preserves optional blank nutrients',
          (tester) async {
        await openManualFoodScreen(tester);

        await fillValidFood(tester);

        await tapSave(tester);

        final food = repository.savedFoods.single;

        expect(food.hasFiberData, isFalse);

        expect(food.hasSugarData, isFalse);
      },
    );

    testWidgets(
      'preserves explicitly entered zero nutrients',
          (tester) async {
        await openManualFoodScreen(tester);

        await fillValidFood(
          tester,
          fiber: '0',
          sugar: '0',
        );

        await tapSave(tester);

        final food = repository.savedFoods.single;

        expect(food.hasFiberData, isTrue);

        expect(food.hasSugarData, isTrue);

        expect(food.fiberPer100g, 0);

        expect(food.sugarPer100g, 0);
      },
    );

    testWidgets(
      'accepts Arabic names and Arabic numeric input',
          (tester) async {
        await openManualFoodScreen(
          tester,
          locale: const Locale('ar'),
        );

        await fillValidFood(
          tester,
          name: 'وجبة منزلية',
          serving: '١٥٠',
          calories: '٣٥٠',
          protein: '٢٥',
          carbs: '٤٠',
          fat: '١٠',
        );

        await tapSave(tester);

        expect(repository.savedFoods, hasLength(1));

        final food = repository.savedFoods.single;

        expect(food.name, 'وجبة منزلية');

        expect(food.defaultServingAmount, 150);

        expect(
          food.exactCaloriesForGrams(150),
          closeTo(350, 0.000001),
        );
      },
    );
  });

  // --------------------------------------------------
  // Cancellation and failure.
  // --------------------------------------------------

  group('Manual Food Cancellation and Failure', () {
    testWidgets(
      'returns without refresh when user cancels',
          (tester) async {
        final key = GlobalKey<
            ManualFoodNavigationHarnessState>();

        await openManualFoodScreen(
          tester,
          key: key,
        );

        final context = tester.element(
          find.byType(ManualFoodEntryScreen),
        );

        Navigator.of(context).pop();

        await tester.pumpAndSettle();

        expect(
          key.currentState!.navigationResult,
          isNull,
        );

        expect(
          key.currentState!.successfulRefreshes,
          0,
        );

        expect(repository.createCalls, 0);

        expect(
          find.byKey(openManualFoodKey),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      'remains on form when save fails',
          (tester) async {
        repository.shouldFail = true;

        await openManualFoodScreen(tester);

        await fillValidFood(tester);

        await tapSave(tester);

        expect(repository.createCalls, 1);

        expect(repository.savedFoods, isEmpty);

        expect(
          find.byType(ManualFoodEntryScreen),
          findsOneWidget,
        );

        expect(
          find.byKey(detailsScreenKey),
          findsNothing,
        );
      },
    );

    testWidgets(
      'does not return success result after save failure',
          (tester) async {
        repository.shouldFail = true;

        final key = GlobalKey<
            ManualFoodNavigationHarnessState>();

        await openManualFoodScreen(
          tester,
          key: key,
        );

        await fillValidFood(tester);

        await tapSave(tester);

        expect(
          key.currentState!.successfulRefreshes,
          0,
        );

        expect(
          key.currentState!.receivedDetailsArgs,
          isNull,
        );
      },
    );

    testWidgets(
      'allows successful save after previous failure',
          (tester) async {
        repository.shouldFail = true;

        await openManualFoodScreen(tester);

        await fillValidFood(tester);

        await tapSave(tester);

        expect(repository.savedFoods, isEmpty);

        repository.shouldFail = false;

        await tapSave(tester);

        expect(repository.createCalls, 2);

        expect(
          repository.savedFoods,
          hasLength(1),
        );

        expect(
          find.byKey(detailsScreenKey),
          findsOneWidget,
        );
      },
    );
  });
}
