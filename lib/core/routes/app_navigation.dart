
import 'package:flutter/material.dart';

import 'package:nutrivision/core/widgets/nutri_bottom_nav_bar.dart';

// ============================================================
// Main navigation registration
// ============================================================

class _MainNavigationRegistration {
  final ModalRoute<dynamic> route;

  final ValueChanged<NutriNavTab> onTabSelected;

  const _MainNavigationRegistration({
    required this.route,
    required this.onTabSelected,
  });
}

// ============================================================
// Centralized application navigation
// ============================================================

class AppNavigation {
  AppNavigation._();

  static final Map<
      NavigatorState,
      List<_MainNavigationRegistration>
  > _registrations = {};

  // ----------------------------------------------------------
  // Register the existing main navigation route.
  //
  // Returns a callback that unregisters this exact instance.
  // ----------------------------------------------------------

  static VoidCallback registerMainNavigation({
    required NavigatorState navigator,
    required ModalRoute<dynamic> route,
    required ValueChanged<NutriNavTab> onTabSelected,
  }) {
    final registration = _MainNavigationRegistration(
      route: route,
      onTabSelected: onTabSelected,
    );

    final entries = _registrations.putIfAbsent(
      navigator,
          () => [],
    );

    entries.add(registration);

    return () {
      final currentEntries = _registrations[navigator];

      if (currentEntries == null) {
        return;
      }

      currentEntries.remove(registration);

      if (currentEntries.isEmpty) {
        _registrations.remove(navigator);
      }
    };
  }

  // ----------------------------------------------------------
  // Find the latest active main navigation route.
  // ----------------------------------------------------------

  static _MainNavigationRegistration?
  _findMainNavigation(
      NavigatorState navigator,
      ) {
    final entries = _registrations[navigator];

    if (entries == null) {
      return null;
    }

    for (final entry in entries.reversed) {
      if (entry.route.isActive &&
          entry.route.navigator == navigator) {
        return entry;
      }
    }

    return null;
  }

  // ----------------------------------------------------------
  // Check whether the current navigator contains an active
  // main navigation screen.
  // ----------------------------------------------------------

  static bool hasMainNavigation(
      BuildContext context,
      ) {
    if (!context.mounted) {
      return false;
    }

    final navigator = Navigator.maybeOf(context);

    if (navigator == null || !navigator.mounted) {
      return false;
    }

    return _findMainNavigation(navigator) != null;
  }

  // ----------------------------------------------------------
  // Navigate to an existing main tab.
  //
  // Never creates another MainNavigationScreen.
  // Never clears the stack if no main route exists.
  // ----------------------------------------------------------

  static bool selectMainTab(
      BuildContext context,
      NutriNavTab tab,
      ) {
    if (!context.mounted) {
      return false;
    }

    final navigator = Navigator.maybeOf(context);

    if (navigator == null || !navigator.mounted) {
      return false;
    }

    final sourceRoute = ModalRoute.of(context);

    if (sourceRoute == null || !sourceRoute.isCurrent) {
      return false;
    }

    final registration = _findMainNavigation(
      navigator,
    );

    if (registration == null) {
      return false;
    }

    final targetRoute = registration.route;

    if (!targetRoute.isActive) {
      return false;
    }

    FocusManager.instance.primaryFocus?.unfocus();

    if (!targetRoute.isCurrent) {
      if (sourceRoute.popDisposition !=
          RoutePopDisposition.pop) {
        return false;
      }

      navigator.popUntil(
            (route) => identical(route, targetRoute),
      );
    }

    if (!navigator.mounted ||
        !targetRoute.isActive ||
        !targetRoute.isCurrent) {
      return false;
    }

    registration.onTabSelected(tab);

    return true;
  }

  // ----------------------------------------------------------
  // Convenience navigation methods.
  // ----------------------------------------------------------

  static bool goHome(BuildContext context) {
    return selectMainTab(
      context,
      NutriNavTab.home,
    );
  }

  static bool goMeals(BuildContext context) {
    return selectMainTab(
      context,
      NutriNavTab.meals,
    );
  }

  static bool goAi(BuildContext context) {
    return selectMainTab(
      context,
      NutriNavTab.ai,
    );
  }

  static bool goProgress(BuildContext context) {
    return selectMainTab(
      context,
      NutriNavTab.progress,
    );
  }

  static bool goProfile(BuildContext context) {
    return selectMainTab(
      context,
      NutriNavTab.profile,
    );
  }
}

