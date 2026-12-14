
import 'dart:async';

import 'package:firebase_app_check/firebase_app_check.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart' show kDebugMode;
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'package:nutrivision/core/di/injection_container.dart';
import 'package:nutrivision/core/localization/locale_cubit.dart';
import 'package:nutrivision/core/routes/app_routes.dart';
import 'package:nutrivision/core/services/account_preferences_sync.dart';
import 'package:nutrivision/core/services/fcm_token_sync.dart';
import 'package:nutrivision/core/services/push_notifications.dart';
import 'package:nutrivision/core/theme/dark_theme.dart';
import 'package:nutrivision/core/theme/light_theme.dart';
import 'package:nutrivision/core/theme/theme_cubit.dart';
import 'package:nutrivision/features/splash/presentation/screens/splash_screen.dart';
import 'package:nutrivision/firebase_options.dart';
import 'package:nutrivision/l10n/app_localizations.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Initialize Firebase.

  await Firebase.initializeApp(
    options: DefaultFirebaseOptions.currentPlatform,
  );

  // Activate App Check in both debug and release builds.

  await FirebaseAppCheck.instance.activate(
    providerAndroid: kDebugMode
        ? const AndroidDebugProvider()
        : const AndroidPlayIntegrityProvider(),
    providerApple: kDebugMode
        ? const AppleDebugProvider()
        : const AppleDeviceCheckProvider(),
  );

  // Initialize dependency injection.

  await initServiceLocator();

  // Initialize Firebase Cloud Messaging.

  FirebaseMessaging.onBackgroundMessage(
    firebaseMessagingBackgroundHandler,
  );

  unawaited(
    PushNotifications.instance.initialize(),
  );

  FcmTokenSync.instance.start();

  runApp(const NutriVisionApp());
}

class NutriVisionApp extends StatelessWidget {
  const NutriVisionApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MultiBlocProvider(
      providers: [
        BlocProvider<ThemeCubit>(
          create: (_) => ThemeCubit()..loadTheme(),
        ),
        BlocProvider<LocaleCubit>(
          create: (_) => LocaleCubit(),
        ),
      ],
      child: AccountPreferencesSync(
        child: BlocBuilder<ThemeCubit, ThemeMode>(
          builder: (context, themeMode) {
            return BlocBuilder<LocaleCubit, Locale>(
              builder: (context, locale) {
                return MaterialApp(
                  title: 'NutriVision',
                  debugShowCheckedModeBanner: false,

                  locale: locale,

                  localizationsDelegates:
                  AppLocalizations.localizationsDelegates,

                  supportedLocales:
                  AppLocalizations.supportedLocales,

                  theme: LightTheme.forLocale(locale),

                  darkTheme: DarkTheme.forLocale(locale),

                  themeMode: themeMode,

                  home: const SplashScreen(),

                  onGenerateRoute:
                  AppRoutes.onGenerateRoute,
                );
              },
            );
          },
        ),
      ),
    );
  }
}
