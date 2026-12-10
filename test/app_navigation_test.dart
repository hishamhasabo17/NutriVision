import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:nutrivision/core/routes/app_navigation.dart';
import 'package:nutrivision/core/routes/bottom_navigation_handler.dart';
import 'package:nutrivision/core/widgets/nutri_bottom_nav_bar.dart';

// ============================================================
// Test keys.
// ============================================================

const mainScreenKey = ValueKey('navigation_main_screen');

const secondaryScreenKey = ValueKey('navigation_secondary_screen');

const openSecondaryKey = ValueKey('navigation_open_secondary');

const openNestedKey = ValueKey('navigation_open_nested');

const incrementKey = ValueKey('navigation_increment');

// ============================================================
// Test main navigation screen.
// ============================================================

class TestMainNavigation extends StatefulWidget {
  const TestMainNavigation({super.key});

  @override
  State<TestMainNavigation> createState() =>
      TestMainNavigationState();
}

class TestMainNavigationState
    extends State<TestMainNavigation> {
  NutriNavTab activeTab = NutriNavTab.home;

  int selectionCalls = 0;

  int counter = 0;

  ModalRoute<dynamic>? _route;

  NavigatorState? _navigator;

  VoidCallback? _unregister;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();

    final route = ModalRoute.of(context);

    final navigator = Navigator.maybeOf(context);

    if (identical(route, _route) &&
        identical(navigator, _navigator)) {
      return;
    }

    _unregister?.call();

    _route = route;

    _navigator = navigator;

    if (route != null && navigator != null) {
      _unregister = AppNavigation.registerMainNavigation(
        navigator: navigator,
        route: route,
        onTabSelected: _selectTab,
      );
    }
  }

  void _selectTab(NutriNavTab tab) {
    if (!mounted) {
      return;
    }

    setState(() {
      activeTab = tab;

      selectionCalls++;
    });
  }

  @override
  void dispose() {
    _unregister?.call();

    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      key: mainScreenKey,
      body: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text('Active tab: ${activeTab.name}'),

          Text('Counter: $counter'),

          TextButton(
            key: incrementKey,
            onPressed: () {
              setState(() {
                counter++;
              });
            },
            child: const Text('Increment'),
          ),

          TextButton(
            key: openSecondaryKey,
            onPressed: () {
              Navigator.of(context).push<void>(
                MaterialPageRoute<void>(
                  builder: (_) =>
                  const TestSecondaryScreen(),
                ),
              );
            },
            child: const Text('Open secondary'),
          ),
        ],
      ),
    );
  }
}

// ============================================================
// Test secondary screen.
// ============================================================

class TestSecondaryScreen extends StatelessWidget {
  final bool canPop;

  final bool nested;

  const TestSecondaryScreen({
    super.key,
    this.canPop = true,
    this.nested = false,
  });

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: canPop,
      child: Scaffold(
        key: secondaryScreenKey,
        body: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(
              nested
                  ? 'Nested secondary screen'
                  : 'Secondary screen',
            ),

            for (final tab in NutriNavTab.values)
              TextButton(
                key: ValueKey('select_${tab.name}'),
                onPressed: () {
                  BottomNavigationHandler.onTabSelected(
                    context,
                    tab,
                  );
                },
                child: Text(tab.name),
              ),

            TextButton(
              key: openNestedKey,
              onPressed: () {
                Navigator.of(context).push<void>(
                  MaterialPageRoute<void>(
                    builder: (_) =>
                    const TestSecondaryScreen(
                      nested: true,
                    ),
                  ),
                );
              },
              child: const Text('Open nested screen'),
            ),
          ],
        ),
      ),
    );
  }
}

// ============================================================
// Test helpers.
// ============================================================

Future<GlobalKey<TestMainNavigationState>> pumpMain(
    WidgetTester tester,
    ) async {
  final key = GlobalKey<TestMainNavigationState>();

  await tester.pumpWidget(
    MaterialApp(
      home: TestMainNavigation(key: key),
    ),
  );

  await tester.pumpAndSettle();

  return key;
}

Future<void> openSecondary(
    WidgetTester tester,
    ) async {
  await tester.tap(
    find.byKey(openSecondaryKey),
  );

  await tester.pumpAndSettle();
}

Future<void> selectTab(
    WidgetTester tester,
    NutriNavTab tab,
    ) async {
  await tester.tap(
    find.byKey(
      ValueKey('select_${tab.name}'),
    ),
  );

  await tester.pumpAndSettle();
}

void main() {
  // ----------------------------------------------------------
  // Main navigation registration.
  // ----------------------------------------------------------

  group('App Navigation Registration', () {
    testWidgets(
      'detects registered main navigation',
          (tester) async {
        final key = await pumpMain(tester);

        expect(
          AppNavigation.hasMainNavigation(
            key.currentContext!,
          ),
          isTrue,
        );
      },
    );

    testWidgets(
      'detects main navigation from secondary screen',
          (tester) async {
        await pumpMain(tester);

        await openSecondary(tester);

        final context = tester.element(
          find.byKey(secondaryScreenKey),
        );

        expect(
          BottomNavigationHandler.canNavigate(
            context,
          ),
          isTrue,
        );
      },
    );

    testWidgets(
      'returns false without registered main navigation',
          (tester) async {
        await tester.pumpWidget(
          const MaterialApp(
            home: TestSecondaryScreen(),
          ),
        );

        await tester.pumpAndSettle();

        final context = tester.element(
          find.byKey(secondaryScreenKey),
        );

        expect(
          AppNavigation.hasMainNavigation(context),
          isFalse,
        );
      },
    );

    testWidgets(
      'does not navigate without registered main route',
          (tester) async {
        await tester.pumpWidget(
          const MaterialApp(
            home: TestSecondaryScreen(),
          ),
        );

        await tester.pumpAndSettle();

        final context = tester.element(
          find.byKey(secondaryScreenKey),
        );

        expect(
          BottomNavigationHandler.onTabSelected(
            context,
            NutriNavTab.profile,
          ),
          isFalse,
        );

        await tester.pumpAndSettle();

        expect(
          find.byKey(secondaryScreenKey),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      'removes registration after main screen disposal',
          (tester) async {
        await pumpMain(tester);

        await tester.pumpWidget(
          const MaterialApp(
            home: TestSecondaryScreen(),
          ),
        );

        await tester.pumpAndSettle();

        final context = tester.element(
          find.byKey(secondaryScreenKey),
        );

        expect(
          AppNavigation.hasMainNavigation(context),
          isFalse,
        );
      },
    );
  });

  // ----------------------------------------------------------
  // All five main destinations.
  // ----------------------------------------------------------

  group('App Navigation Tab Destinations', () {
    for (final tab in NutriNavTab.values) {
      testWidgets(
        'opens ${tab.name} using existing main route',
            (tester) async {
          final key = await pumpMain(tester);

          final originalState = key.currentState;

          await openSecondary(tester);

          await selectTab(tester, tab);

          expect(
            key.currentState,
            same(originalState),
          );

          expect(
            key.currentState!.activeTab,
            tab,
          );

          expect(
            find.byKey(mainScreenKey),
            findsOneWidget,
          );

          expect(
            find.byKey(secondaryScreenKey),
            findsNothing,
          );
        },
      );
    }
  });

  // ----------------------------------------------------------
  // Existing main screen state preservation.
  // ----------------------------------------------------------

  group('App Navigation State Preservation', () {
    testWidgets(
      'preserves existing main screen state',
          (tester) async {
        final key = await pumpMain(tester);

        await tester.tap(
          find.byKey(incrementKey),
        );

        await tester.pumpAndSettle();

        expect(key.currentState!.counter, 1);

        await openSecondary(tester);

        await selectTab(
          tester,
          NutriNavTab.progress,
        );

        expect(
          key.currentState!.counter,
          1,
        );

        expect(
          find.text('Counter: 1'),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      'does not recreate main route on repeated navigation',
          (tester) async {
        final key = await pumpMain(tester);

        final originalState = key.currentState;

        for (final tab in NutriNavTab.values) {
          await openSecondary(tester);

          await selectTab(tester, tab);

          expect(
            key.currentState,
            same(originalState),
          );
        }

        expect(
          key.currentState!.selectionCalls,
          NutriNavTab.values.length,
        );
      },
    );

    testWidgets(
      'selects a tab directly from main route',
          (tester) async {
        final key = await pumpMain(tester);

        final handled = AppNavigation.selectMainTab(
          key.currentContext!,
          NutriNavTab.ai,
        );

        await tester.pumpAndSettle();

        expect(handled, isTrue);

        expect(
          key.currentState!.activeTab,
          NutriNavTab.ai,
        );
      },
    );
  });

  // ----------------------------------------------------------
  // Navigation stack cleanup.
  // ----------------------------------------------------------

  group('App Navigation Stack', () {
    testWidgets(
      'returns from nested secondary screens',
          (tester) async {
        final key = await pumpMain(tester);

        await openSecondary(tester);

        await tester.tap(
          find.byKey(openNestedKey),
        );

        await tester.pumpAndSettle();

        expect(
          find.text('Nested secondary screen'),
          findsOneWidget,
        );

        await selectTab(
          tester,
          NutriNavTab.meals,
        );

        expect(
          key.currentState!.activeTab,
          NutriNavTab.meals,
        );

        expect(
          find.byKey(
            secondaryScreenKey,
            skipOffstage: false,
          ),
          findsNothing,
        );
      },
    );

    testWidgets(
      'does not leave additional routes above main',
          (tester) async {
        final key = await pumpMain(tester);

        await openSecondary(tester);

        await selectTab(
          tester,
          NutriNavTab.profile,
        );

        expect(
          Navigator.of(
            key.currentContext!,
          ).canPop(),
          isFalse,
        );
      },
    );

    testWidgets(
      'rejects navigation from non-current route',
          (tester) async {
        final key = await pumpMain(tester);

        await openSecondary(tester);

        final handled = AppNavigation.selectMainTab(
          key.currentContext!,
          NutriNavTab.progress,
        );

        expect(handled, isFalse);

        expect(
          key.currentState!.activeTab,
          NutriNavTab.home,
        );
      },
    );
  });

  // ----------------------------------------------------------
  // Protected route handling.
  // ----------------------------------------------------------

  group('App Navigation Route Protection', () {
    testWidgets(
      'does not pop a protected current route',
          (tester) async {
        final key = await pumpMain(tester);

        Navigator.of(
          key.currentContext!,
        ).push<void>(
          MaterialPageRoute<void>(
            builder: (_) =>
            const TestSecondaryScreen(
              canPop: false,
            ),
          ),
        );

        await tester.pumpAndSettle();

        final context = tester.element(
          find.byKey(secondaryScreenKey),
        );

        final handled =
        BottomNavigationHandler.onTabSelected(
          context,
          NutriNavTab.home,
        );

        expect(handled, isFalse);

        await tester.pumpAndSettle();

        expect(
          find.byKey(secondaryScreenKey),
          findsOneWidget,
        );

        expect(
          key.currentState!.selectionCalls,
          0,
        );
      },
    );

    testWidgets(
      'rejects navigation using disposed context',
          (tester) async {
        await pumpMain(tester);

        await openSecondary(tester);

        final context = tester.element(
          find.byKey(secondaryScreenKey),
        );

        await selectTab(
          tester,
          NutriNavTab.home,
        );

        expect(context.mounted, isFalse);

        expect(
          AppNavigation.selectMainTab(
            context,
            NutriNavTab.profile,
          ),
          isFalse,
        );
      },
    );
  });

  // ----------------------------------------------------------
  // Convenience navigation methods.
  // ----------------------------------------------------------

  group('App Navigation Convenience Methods', () {
    final methods = <
        NutriNavTab,
        bool Function(BuildContext)>{
      NutriNavTab.home: AppNavigation.goHome,
      NutriNavTab.meals: AppNavigation.goMeals,
      NutriNavTab.ai: AppNavigation.goAi,
      NutriNavTab.progress: AppNavigation.goProgress,
      NutriNavTab.profile: AppNavigation.goProfile,
    };

    for (final entry in methods.entries) {
      testWidgets(
        'convenience method opens ${entry.key.name}',
            (tester) async {
          final key = await pumpMain(tester);

          await openSecondary(tester);

          final context = tester.element(
            find.byKey(secondaryScreenKey),
          );

          expect(
            entry.value(context),
            isTrue,
          );

          await tester.pumpAndSettle();

          expect(
            key.currentState!.activeTab,
            entry.key,
          );

          expect(
            find.byKey(secondaryScreenKey),
            findsNothing,
          );
        },
      );
    }
  });
}
