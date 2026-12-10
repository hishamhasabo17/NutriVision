
import 'dart:async';

import 'package:flutter/material.dart';

import 'package:nutrivision/core/routes/app_navigation.dart';
import 'package:nutrivision/core/services/push_notifications.dart';
import 'package:nutrivision/core/widgets/nutri_bottom_nav_bar.dart';

import 'package:nutrivision/features/ai/presentation/screens/nutri_ai_screen.dart';
import 'package:nutrivision/features/meal_history/view/meal_history_screen.dart';
import 'package:nutrivision/features/progress/view/progress_screen.dart';
import 'package:nutrivision/features/home/presentation/screens/home_screen.dart';
import 'package:nutrivision/features/profile/presentation/screens/notifications_screen.dart';
import 'package:nutrivision/features/profile/presentation/screens/profile_screen.dart';

class MainNavigationScreen extends StatefulWidget {
  final NutriNavTab initialTab;

  const MainNavigationScreen({
    super.key,
    this.initialTab = NutriNavTab.home,
  });

  @override
  State<MainNavigationScreen> createState() =>
      _MainNavigationScreenState();
}

class _MainNavigationScreenState
    extends State<MainNavigationScreen> {
  late NutriNavTab _activeTab;

  ModalRoute<dynamic>? _registeredRoute;

  NavigatorState? _registeredNavigator;

  VoidCallback? _unregisterNavigation;

  // ==========================================================
  // Lifecycle
  // ==========================================================

  @override
  void initState() {
    super.initState();

    _activeTab = widget.initialTab;

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        PushNotifications.instance.attachOpenHandler(
          _openNotification,
        );
      }
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();

    final route = ModalRoute.of(context);

    final navigator = Navigator.maybeOf(context);

    if (identical(route, _registeredRoute) &&
        identical(navigator, _registeredNavigator)) {
      return;
    }

    _unregisterNavigation?.call();

    _unregisterNavigation = null;

    _registeredRoute = route;

    _registeredNavigator = navigator;

    if (route != null && navigator != null) {
      _unregisterNavigation =
          AppNavigation.registerMainNavigation(
            navigator: navigator,
            route: route,
            onTabSelected: _onTabSelected,
          );
    }
  }

  @override
  void dispose() {
    _unregisterNavigation?.call();

    _unregisterNavigation = null;

    _registeredRoute = null;

    _registeredNavigator = null;

    PushNotifications.instance.detachOpenHandler(
      _openNotification,
    );

    super.dispose();
  }

  // ==========================================================
  // Push notification navigation
  // ==========================================================

  void _openNotification(
      PushNotification notification,
      ) {
    if (!mounted) {
      return;
    }

    unawaited(
      Navigator.of(context).push<void>(
        MaterialPageRoute<void>(
          builder: (_) => NotificationsScreen(
            openedNotification: notification,
          ),
        ),
      ),
    );
  }

  // ==========================================================
  // Main tab screens
  // ==========================================================

  late final List<Widget> _screens = [
    HomeScreen(
      onSeeAllMeals: () =>
          _onTabSelected(NutriNavTab.meals),
    ),

    const MealHistoryScreen(),

    const NutriAiScreen(),

    const ProgressScreen(),
  ];

  // ==========================================================
  // Tab selection
  // ==========================================================

  void _onTabSelected(NutriNavTab tab) {
    if (!mounted || _activeTab == tab) {
      return;
    }

    FocusManager.instance.primaryFocus?.unfocus();

    setState(() {
      _activeTab = tab;
    });
  }

  // ==========================================================
  // UI
  // ==========================================================

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: IndexedStack(
        index: _activeTab.index,

        children: [
          ..._screens,

          ProfileScreen(
            isActive:
            _activeTab == NutriNavTab.profile,
          ),
        ],
      ),

      bottomNavigationBar: SafeArea(
        top: false,

        child: Padding(
          padding: const EdgeInsets.fromLTRB(
            16,
            8,
            16,
            10,
          ),

          child: NutriBottomNavBar(
            activeTab: _activeTab,

            onTabSelected: _onTabSelected,
          ),
        ),
      ),
    );
  }
}
