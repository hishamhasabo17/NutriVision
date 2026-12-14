
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:nutrivision/core/di/injection_container.dart';
import 'package:nutrivision/core/localization/locale_cubit.dart';
import 'package:nutrivision/core/routes/app_routes.dart';
import 'package:nutrivision/core/services/prefs_service.dart';
import 'package:nutrivision/core/theme/theme_cubit.dart';

import 'package:nutrivision/features/auth/presentation/screens/login_screen.dart';
import 'package:nutrivision/features/favorites/presentation/screens/favorites_screen.dart';
import 'package:nutrivision/features/goals/presentation/screens/goals_screen.dart';
import 'package:nutrivision/features/home/presentation/screens/main_navigation_screen.dart';
import 'package:nutrivision/features/profile/presentation/screens/profile_screen.dart';
import 'package:nutrivision/features/profile/presentation/screens/settings_screen.dart';
import 'package:nutrivision/features/profile/presentation/screens/notifications_screen.dart';
import 'package:nutrivision/features/profile/data/profile_repository.dart';

import 'package:nutrivision/l10n/app_localizations.dart';

import 'package:shared_preferences/shared_preferences.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_auth_mocks/firebase_auth_mocks.dart';

// ============================================================
// Test diagnostics.
// ============================================================



// ============================================================
// Bounded widget settling.
// ============================================================


Future<void> _settle(
    WidgetTester tester,
    ) async {
  await tester.pumpAndSettle(
    const Duration(milliseconds: 100),
    EnginePhase.sendSemanticsUpdate,
    const Duration(seconds: 5),
  );
}


// ============================================================
// Widget test dependency cleanup.
//
// Dispose widget-owned resources and dependency registrations
// before leaving the FakeAsync environment.
//
// Never skip disposal or silently accept incomplete cleanup.
// ============================================================



Future<void> _disposeTestApp(
    WidgetTester tester,
    ) async {
  await tester.pumpWidget(
    const SizedBox.shrink(),
  );

  await tester.pumpAndSettle();

  await tester.runAsync(() async {
    await sl.reset();
  });

  expect(
    tester.takeException(),
    isNull,
  );
}



// ============================================================
// Build the test application.
// ============================================================

Widget _buildTestApp() {
  return MultiBlocProvider(
    providers: [
      BlocProvider<ThemeCubit>(
        create: (_) => ThemeCubit(),
      ),
      BlocProvider<LocaleCubit>(
        create: (_) => LocaleCubit(),
      ),
    ],
    child: BlocBuilder<LocaleCubit, Locale>(
      builder: (context, locale) {
        return MaterialApp(
          locale: locale,
          localizationsDelegates:
          AppLocalizations.localizationsDelegates,
          supportedLocales:
          AppLocalizations.supportedLocales,
          onGenerateRoute:
          AppRoutes.onGenerateRoute,
          home: const MainNavigationScreen(),
        );
      },
    ),
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  // ==========================================================
  // Test setup.
  // ==========================================================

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
        signedIn: false,
      ),
    );


    await sl.unregister<FirebaseFirestore>();

    sl.registerSingleton<FirebaseFirestore>(
      FakeFirebaseFirestore(),
    );


    await sl.unregister<ProfileRepository>();

    sl.registerSingleton<ProfileRepository>(
      ProfileRepository.guest(),
    );


  });

  // ==========================================================
  // Final test cleanup.
  //
  // The widget tests dispose their dependencies internally.
  // This remains as a fallback cleanup for registrations
  // that were not already disposed.
  // ==========================================================

  tearDown(() async {

    await sl.reset();

  });

  // ==========================================================
  // Guest profile navigation and settings.
  // ==========================================================

  testWidgets(
    'Profile tab shows guest state and opens available pages',
        (tester) async {

      tester.view.physicalSize =
      const Size(393, 852);

      tester.view.devicePixelRatio = 1;

      addTearDown(
        tester.view.resetPhysicalSize,
      );

      addTearDown(
        tester.view.resetDevicePixelRatio,
      );

      try {
        // ====================================================
        // Mount the application.
        // ====================================================


        await tester.pumpWidget(
          _buildTestApp(),
        );


        await _settle(tester);

        // ====================================================
        // Open Profile.
        // ====================================================


        await tester.tap(
          find.text('Profile'),
        );

        await _settle(tester);

        expect(
          find.byType(ProfileScreen),
          findsOneWidget,
        );

        expect(
          find.text('Sign in to see your profile'),
          findsOneWidget,
        );

        expect(
          find.text('Edit Profile'),
          findsNothing,
        );

        expect(
          find.text('Notifications'),
          findsNothing,
        );

        expect(
          find.text('Ahmed'),
          findsNothing,
        );

        expect(
          find.text('1,980'),
          findsNothing,
        );

        expect(
          find.text('Settings'),
          findsOneWidget,
        );

        expect(
          tester.takeException(),
          isNull,
        );


        // ====================================================
        // Open Login.
        // ====================================================


        await tester.tap(
          find.text('Sign In'),
        );

        await _settle(tester);

        expect(
          find.byType(LoginScreen),
          findsOneWidget,
        );


        // Return to Profile.


        Navigator.pop(
          tester.element(
            find.byType(LoginScreen),
          ),
        );

        await _settle(tester);

        expect(
          find.text('Sign in to see your profile'),
          findsOneWidget,
        );

        // ====================================================
        // Open nutrition goals.
        // ====================================================


        await tester.ensureVisible(
          find.text('Goals'),
        );


        await tester.tap(
          find.text('Goals'),
        );

        await _settle(tester);

        expect(
          find.byType(GoalsScreen),
          findsOneWidget,
        );


        // Return to Profile.


        Navigator.pop(
          tester.element(
            find.byType(GoalsScreen),
          ),
        );

        await _settle(tester);

        // ====================================================
        // Open Favorites.
        // ====================================================


        await tester.ensureVisible(
          find.text('Favorites'),
        );


        await tester.tap(
          find.text('Favorites'),
        );

        await _settle(tester);

        expect(
          find.byType(FavoritesScreen),
          findsOneWidget,
        );


        // Return to Profile.


        Navigator.pop(
          tester.element(
            find.byType(FavoritesScreen),
          ),
        );

        await _settle(tester);

        // ====================================================
        // Open Settings.
        // ====================================================


        await tester.ensureVisible(
          find.text('Settings'),
        );


        await tester.tap(
          find.text('Settings'),
        );

        await _settle(tester);

        expect(
          find.byType(SettingsScreen),
          findsOneWidget,
        );

        expect(
          find.text('Edit Profile'),
          findsNothing,
        );

        expect(
          find.text('Notifications'),
          findsNothing,
        );


        // ====================================================
        // Change application language to Arabic.
        // ====================================================


        await tester.ensureVisible(
          find.text('Language'),
        );

        await tester.tap(
          find.text('Language'),
        );

        await _settle(tester);


        await tester.tap(
          find.text('العربية').last,
        );

        await _settle(tester);

        expect(
          PrefsService.language,
          'ar',
        );

        final arabicContext = tester.element(
          find.byType(SettingsScreen),
        );

        final arabicL10n =
        AppLocalizations.of(arabicContext);

        expect(
          Localizations.localeOf(
            arabicContext,
          ).languageCode,
          'ar',
        );

        expect(
          Directionality.of(arabicContext),
          TextDirection.rtl,
        );

        expect(
          find.text(arabicL10n.settings),
          findsOneWidget,
        );

        expect(
          tester.takeException(),
          isNull,
        );


        // ====================================================
        // Return to English.
        // ====================================================


        await tester.ensureVisible(
          find.text(arabicL10n.language),
        );

        await tester.tap(
          find.text(arabicL10n.language),
        );

        await _settle(tester);

        final englishOption =
        find.text('English');

        final localizedEnglishOption =
        find.text(arabicL10n.english);


        if (englishOption.evaluate().isNotEmpty) {
          await tester.tap(
            englishOption.last,
          );
        } else {
          await tester.tap(
            localizedEnglishOption.last,
          );
        }

        await _settle(tester);

        expect(
          PrefsService.language,
          'en',
        );

        final englishContext = tester.element(
          find.byType(SettingsScreen),
        );

        expect(
          Localizations.localeOf(
            englishContext,
          ).languageCode,
          'en',
        );

        expect(
          Directionality.of(englishContext),
          TextDirection.ltr,
        );


        // ====================================================
        // Dark mode preference.
        // ====================================================


        await tester.ensureVisible(
          find.text('Dark Mode'),
        );

        await tester.tap(
          find.text('Dark Mode'),
        );

        await _settle(tester);


        await tester.tap(
          find.text('On').last,
        );

        await _settle(tester);

        expect(
          PrefsService.themeMode,
          'dark',
        );


        // ====================================================
        // Measurement units.
        // ====================================================


        await tester.ensureVisible(
          find.text('Units'),
        );

        await tester.tap(
          find.text('Units'),
        );

        await _settle(tester);


        await tester.tap(
          find.text('lb · in'),
        );

        await _settle(tester);

        expect(
          PrefsService.units,
          'imperial',
        );

        expect(
          tester.takeException(),
          isNull,
        );


      } finally {
        // ====================================================
        // Dispose dependencies before leaving FakeAsync.
        //
        // Cleanup must also execute if an assertion fails.
        // ====================================================

        await _disposeTestApp(tester);
      }

    },
  );

  // ==========================================================
  // Guest notifications.
  // ==========================================================

  testWidgets(
    'Notifications prompts for sign-in without a session',
        (tester) async {

      try {
        await tester.pumpWidget(
          const MaterialApp(
            localizationsDelegates:
            AppLocalizations.localizationsDelegates,
            supportedLocales:
            AppLocalizations.supportedLocales,
            home: NotificationsScreen(),
          ),
        );

        await _settle(tester);

        expect(
          find.byType(NotificationsScreen),
          findsOneWidget,
        );

        final l10n = AppLocalizations.of(
          tester.element(
            find.byType(NotificationsScreen),
          ),
        );

        expect(
          find.text(l10n.signInToSeeProfile),
          findsOneWidget,
        );

        expect(
          find.text(l10n.notificationStreak),
          findsNothing,
        );

        expect(
          tester.takeException(),
          isNull,
        );

      } finally {
        await _disposeTestApp(tester);
      }

    },
  );
}
