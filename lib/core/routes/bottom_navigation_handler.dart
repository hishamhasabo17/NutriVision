import 'package:flutter/material.dart';

import 'package:nutrivision/core/routes/app_navigation.dart';
import 'package:nutrivision/core/widgets/nutri_bottom_nav_bar.dart';

class BottomNavigationHandler {
  BottomNavigationHandler._();

  static bool canNavigate(BuildContext context) {
    return AppNavigation.hasMainNavigation(context);
  }

  static bool onTabSelected(
      BuildContext context,
      NutriNavTab tab,
      ) {
    if (!context.mounted) {
      return false;
    }

    return AppNavigation.selectMainTab(
      context,
      tab,
    );
  }
}
