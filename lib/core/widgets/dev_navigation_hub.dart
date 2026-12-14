import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'package:nutrivision/core/routes/app_routes.dart';
import 'package:nutrivision/core/theme/app_theme_colors.dart';
import 'package:nutrivision/core/theme/theme_cubit.dart';

import 'package:nutrivision/core/widgets/food_emoji_badge.dart';
import 'package:nutrivision/core/widgets/nutri_card.dart';
import 'package:nutrivision/core/widgets/nutri_offline_screen.dart';

import 'package:nutrivision/features/ai/presentation/screens/ai_meal_plan_screen.dart';
import 'package:nutrivision/features/ai/presentation/screens/ai_recommendations_screen.dart';
import 'package:nutrivision/features/ai/presentation/screens/nutri_ai_screen.dart';

import 'package:nutrivision/features/auth/presentation/screens/forget_password_screen.dart';
import 'package:nutrivision/features/auth/presentation/screens/login_screen.dart';
import 'package:nutrivision/features/auth/presentation/screens/sign_up_screen.dart';

import 'package:nutrivision/features/food_analysis/presentation/screens/fatsecret_explorer_screen.dart';
import 'package:nutrivision/features/goals/presentation/screens/goals_screen.dart';

import 'package:nutrivision/features/home/presentation/screens/main_navigation_screen.dart';
import 'package:nutrivision/features/home/presentation/screens/home_screen.dart';

import 'package:nutrivision/features/language/presentation/screens/language.dart';
import 'package:nutrivision/features/meal_history/view/meal_history_screen.dart';

import 'package:nutrivision/features/onboarding/presentation/screens/onboarding_screen.dart';
import 'package:nutrivision/features/personalization/presentation/personalization_screen.dart';

import 'package:nutrivision/features/progress/view/progress_screen.dart';

import 'package:nutrivision/features/profile/presentation/screens/notifications_screen.dart';
import 'package:nutrivision/features/profile/presentation/screens/settings_screen.dart';

// ============================================================
// Developer destination model.
// ============================================================

class _DevDestination {
  final String section;

  final String emoji;

  final String title;

  final String subtitle;

  final Widget? screen;

  final String? route;

  const _DevDestination({
    required this.section,
    required this.emoji,
    required this.title,
    required this.subtitle,
    this.screen,
    this.route,
  });
}

// ============================================================
// Developer Navigation Hub.
// ============================================================

class DevNavigationHub extends StatelessWidget {
  const DevNavigationHub({super.key});

  @override
  Widget build(BuildContext context) {
    if (!kDebugMode) {
      return const ToolsHub();
    }

    final destinations = <_DevDestination>[
      // ------------------------------------------------------
      // Main App.
      // ------------------------------------------------------

      _DevDestination(
        section: 'Main App',
        emoji: '🏠',
        title: 'Main Navigation',
        subtitle: 'Home, Meals, NutriAI, Progress and Profile',
        screen: const MainNavigationScreen(),
      ),

      _DevDestination(
        section: 'Main App',
        emoji: '⚙️',
        title: 'Settings',
        subtitle: 'Account and app preferences',
        screen: const SettingsScreen(),
      ),

      _DevDestination(
        section: 'Main App',
        emoji: '🔔',
        title: 'Notifications',
        subtitle: 'Goal and NutriAI updates',
        screen: const NotificationsScreen(),
      ),

      _DevDestination(
        section: 'Main App',
        emoji: '🍽️',
        title: 'No Meals State',
        subtitle: 'Preview the empty meal presentation',
        screen: const HomeScreen(
          initialMeals: [],
        ),
      ),

      _DevDestination(
        section: 'Main App',
        emoji: '📡',
        title: 'Offline State',
        subtitle: 'Preview the connection error presentation',
        screen: const NutriOfflineScreen(),
      ),

      _DevDestination(
        section: 'Main App',
        emoji: '🥗',
        title: 'Meal History',
        subtitle: 'Browse your tracked meals',
        screen: const MealHistoryScreen(),
      ),

      _DevDestination(
        section: 'Main App',
        emoji: '🎯',
        title: 'Goals',
        subtitle: 'Daily calories, protein, water and weight goals',
        screen: const GoalsScreen(),
      ),

      _DevDestination(
        section: 'Main App',
        emoji: '📈',
        title: 'Progress',
        subtitle: 'Track your nutrition progress',
        screen: const ProgressScreen(),
      ),

      // ------------------------------------------------------
      // Artificial Intelligence.
      // ------------------------------------------------------

      _DevDestination(
        section: 'AI',
        emoji: '✨',
        title: 'NutriAI',
        subtitle: 'Nutrition assistant chat',
        screen: const NutriAiScreen(),
      ),

      _DevDestination(
        section: 'AI',
        emoji: '⏳',
        title: 'NutriAI Loading State',
        subtitle: 'Preview the meal plan skeleton',
        screen: const NutriAiScreen(
          isLoading: true,
        ),
      ),

      _DevDestination(
        section: 'AI',
        emoji: '🤖',
        title: 'AI Recommendations',
        subtitle: 'Explore suggested meals',
        screen: const AiRecommendationsScreen(),
      ),

      _DevDestination(
        section: 'AI',
        emoji: '📋',
        title: 'AI Meal Plan',
        subtitle: 'View your generated meal plan',
        screen: const AiMealPlanScreen(),
      ),

      // ------------------------------------------------------
      // Food and Meal Tracking.
      // ------------------------------------------------------

      _DevDestination(
        section: 'Food',
        emoji: '🔍',
        title: 'Search Food',
        subtitle: 'Search foods and explore categories',
        route: AppRoutes.searchFood,
      ),

      _DevDestination(
        section: 'Food',
        emoji: '🍗',
        title: 'Food Details',
        subtitle: 'Macros, serving size and favorites',
        route: AppRoutes.foodDetails,
      ),

      _DevDestination(
        section: 'Food',
        emoji: '🥘',
        title: 'Meal Details',
        subtitle: 'Meal items and nutrition totals',
        route: AppRoutes.mealDetails,
      ),

      // Use the current food search and meal tracking
      // system instead of the legacy AddMealScreen.

      _DevDestination(
        section: 'Food',
        emoji: '➕',
        title: 'Add Meal',
        subtitle: 'Search, scan or manually add real food',
        route: AppRoutes.searchFood,
      ),

      // ------------------------------------------------------
      // Recipes and Favorites.
      // ------------------------------------------------------

      _DevDestination(
        section: 'Recipes & Favorites',
        emoji: '🍽️',
        title: 'Recipe Details',
        subtitle: 'View recipe details',
        route: AppRoutes.recipeDetails,
      ),

      _DevDestination(
        section: 'Recipes & Favorites',
        emoji: '♥',
        title: 'Favorites',
        subtitle: 'Saved foods, recipes and meals',
        route: AppRoutes.favorites,
      ),

      // ------------------------------------------------------
      // Authentication.
      // ------------------------------------------------------

      _DevDestination(
        section: 'Authentication',
        emoji: '🔐',
        title: 'Login',
        subtitle: 'Sign in screen',
        screen: const LoginScreen(),
      ),

      _DevDestination(
        section: 'Authentication',
        emoji: '📝',
        title: 'Sign Up',
        subtitle: 'Create a new account',
        screen: const SignUpScreen(),
      ),

      _DevDestination(
        section: 'Authentication',
        emoji: '🔑',
        title: 'Forgot Password',
        subtitle: 'Password recovery screen',
        screen: const ForgotPasswordScreen(),
      ),

      // ------------------------------------------------------
      // Onboarding.
      // ------------------------------------------------------

      _DevDestination(
        section: 'Onboarding',
        emoji: '🌍',
        title: 'Language Selection',
        subtitle: 'Choose your preferred language',
        screen: const LanguageScreen(),
      ),

      _DevDestination(
        section: 'Onboarding',
        emoji: '👋',
        title: 'Onboarding',
        subtitle: 'Start the three introductory pages',
        screen: const OnboardingScreen(),
      ),

      _DevDestination(
        section: 'Onboarding',
        emoji: '⚙️',
        title: 'Personalization',
        subtitle: 'Set up your personal nutrition profile',
        screen: const PersonalizationScreen(),
      ),
    ];

    // --------------------------------------------------------
    // Section ordering.
    // --------------------------------------------------------

    final sections = <String>[
      'Main App',
      'AI',
      'Food',
      'Recipes & Favorites',
      'Authentication',
      'Onboarding',
    ];

    // --------------------------------------------------------
    // Developer Hub UI.
    // --------------------------------------------------------

    return Scaffold(
      backgroundColor: context.nutriBackground,

      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(
            20,
            16,
            20,
            24,
          ),

          children: [
            // ------------------------------------------------
            // Header and theme toggle.
            // ------------------------------------------------

            Row(
              mainAxisAlignment:
              MainAxisAlignment.spaceBetween,

              children: [
                Text(
                  'NutriVision',

                  style: TextStyle(
                    fontSize: 28,
                    fontWeight: FontWeight.w800,
                    color: context.nutriTextPrimary,
                  ),
                ),

                IconButton(
                  onPressed: () => context
                      .read<ThemeCubit>()
                      .toggleTheme(),

                  tooltip: 'Toggle Light/Dark theme',

                  icon: Icon(
                    context.isDarkMode
                        ? Icons.light_mode_rounded
                        : Icons.dark_mode_rounded,

                    color: context.nutriPrimary,
                  ),
                ),
              ],
            ),

            const SizedBox(height: 4),

            Text(
              'Implemented Screens',

              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w500,
                color: context.nutriTextSecondary,
              ),
            ),

            const SizedBox(height: 20),

            // ------------------------------------------------
            // Navigation sections.
            // ------------------------------------------------

            for (final section in sections) ...[
              Text(
                section,

                style: TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w800,
                  color: context.nutriTextPrimary,
                ),
              ),

              const SizedBox(height: 12),

              ...destinations
                  .where(
                    (destination) =>
                destination.section == section,
              )
                  .map(
                    (destination) => Padding(
                  padding: const EdgeInsets.only(
                    bottom: 12,
                  ),

                  child: NutriCard(
                    padding: const EdgeInsets.all(12),

                    onTap: () {
                      final screen = destination.screen;

                      if (screen != null) {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => screen,
                          ),
                        );
                      } else {
                        Navigator.pushNamed(
                          context,
                          destination.route!,
                        );
                      }
                    },

                    child: Row(
                      children: [
                        FoodEmojiBadge(
                          emoji: destination.emoji,
                        ),

                        const SizedBox(width: 12),

                        Expanded(
                          child: Column(
                            crossAxisAlignment:
                            CrossAxisAlignment.start,

                            children: [
                              Text(
                                destination.title,

                                style: TextStyle(
                                  fontSize: 15,
                                  fontWeight: FontWeight.w700,

                                  color:
                                  context.nutriTextPrimary,
                                ),
                              ),

                              const SizedBox(height: 2),

                              Text(
                                destination.subtitle,

                                style: TextStyle(
                                  fontSize: 12,

                                  color: context
                                      .nutriTextSecondary,
                                ),
                              ),
                            ],
                          ),
                        ),

                        Icon(
                          Icons.chevron_right_rounded,

                          color:
                          context.nutriTextSecondary,
                        ),
                      ],
                    ),
                  ),
                ),
              ),

              const SizedBox(height: 12),
            ],
          ],
        ),
      ),
    );
  }
}


// ============================================================
// User-facing Tools Hub (debug, profile and release).
// ============================================================

class ToolsHub extends StatelessWidget {
  const ToolsHub({super.key});

  @override
  Widget build(BuildContext context) {
    final arabic = Localizations.localeOf(context).languageCode == 'ar';

    String tr(String en, String ar) => arabic ? ar : en;

    void openScreen(Widget screen) {
      Navigator.of(context).push<void>(
        MaterialPageRoute<void>(builder: (_) => screen),
      );
    }

    void openRoute(String route) {
      Navigator.of(context).pushNamed(route);
    }

    Widget tool({
      required IconData icon,
      required String title,
      required String subtitle,
      required VoidCallback onTap,
    }) {
      return Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: NutriCard(
          padding: const EdgeInsets.all(12),
          onTap: onTap,
          child: Row(
            children: [
              Container(
                width: 46,
                height: 46,
                decoration: BoxDecoration(
                  color: context.nutriPrimary.withValues(alpha: 0.10),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Icon(icon, color: context.nutriPrimary),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: TextStyle(
                        color: context.nutriTextPrimary,
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      subtitle,
                      style: TextStyle(
                        color: context.nutriTextSecondary,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),
              Icon(
                arabic ? Icons.chevron_left_rounded
                    : Icons.chevron_right_rounded,
                color: context.nutriTextSecondary,
              ),
            ],
          ),
        ),
      );
    }

    Widget section(String title) => Padding(
      padding: const EdgeInsets.only(top: 8, bottom: 12),
      child: Text(
        title,
        style: TextStyle(
          fontSize: 17,
          fontWeight: FontWeight.w800,
          color: context.nutriTextPrimary,
        ),
      ),
    );

    return Scaffold(
      backgroundColor: context.nutriBackground,
      appBar: AppBar(
        title: Text(tr('Tools', 'الأدوات')),
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
          children: [
            Text(
              tr('Quick access to your nutrition tools.',
                  'وصول سريع إلى أدوات التغذية الخاصة بك.'),
              style: TextStyle(
                fontSize: 14,
                color: context.nutriTextSecondary,
              ),
            ),
            const SizedBox(height: 16),
            section(tr('Food & nutrition', 'الطعام والتغذية')),
            tool(
              icon: Icons.search_rounded,
              title: tr('Search & add food', 'البحث وإضافة الطعام'),
              subtitle: tr('Search, scan or manually add food',
                  'ابحث أو امسح أو أضف الطعام يدويًا'),
              onTap: () => openRoute(AppRoutes.searchFood),
            ),
            tool(
              icon: Icons.favorite_border_rounded,
              title: tr('Favorites', 'المفضلة'),
              subtitle: tr('Open your saved items', 'افتح العناصر المحفوظة'),
              onTap: () => openRoute(AppRoutes.favorites),
            ),
            tool(
              icon: Icons.history_rounded,
              title: tr('Meal history', 'سجل الوجبات'),
              subtitle: tr('Review your recorded meals',
                  'راجع وجباتك المسجلة'),
              onTap: () => openScreen(const MealHistoryScreen()),
            ),
            section(tr('Health & progress', 'الصحة والتقدم')),
            tool(
              icon: Icons.flag_outlined,
              title: tr('Goals', 'الأهداف'),
              subtitle: tr('Manage your nutrition and wellness targets',
                  'أدر أهداف التغذية والصحة'),
              onTap: () => openScreen(const GoalsScreen()),
            ),
            tool(
              icon: Icons.show_chart_rounded,
              title: tr('Progress', 'التقدم'),
              subtitle: tr('Review your nutrition progress',
                  'تابع تقدمك الغذائي'),
              onTap: () => openScreen(const ProgressScreen()),
            ),
            section(tr('Preferences', 'التفضيلات')),
            tool(
              icon: Icons.notifications_none_rounded,
              title: tr('Notifications', 'الإشعارات'),
              subtitle: tr('View your updates', 'اطلع على تحديثاتك'),
              onTap: () => openScreen(const NotificationsScreen()),
            ),
            tool(
              icon: Icons.settings_outlined,
              title: tr('Settings', 'الإعدادات'),
              subtitle: tr('Account and app preferences',
                  'تفضيلات الحساب والتطبيق'),
              onTap: () => openScreen(const SettingsScreen()),
            ),
            tool(
              icon: context.isDarkMode
                  ? Icons.light_mode_rounded
                  : Icons.dark_mode_rounded,
              title: tr('Appearance', 'المظهر'),
              subtitle: tr('Switch between light and dark mode',
                  'بدّل بين الوضع الفاتح والداكن'),
              onTap: () => context.read<ThemeCubit>().toggleTheme(),
            ),
            if (kDebugMode) ...[
              section(tr('Development', 'التطوير')),
              tool(
                icon: Icons.restaurant_menu_rounded,
                title: tr('FatSecret food explorer', 'استكشاف أطعمة FatSecret'),
                subtitle: tr('Live provider search (preview)',
                    'بحث مباشر في المصدر (معاينة)'),
                onTap: () => openScreen(const FatSecretExplorerScreen()),
              ),
              tool(
                icon: Icons.developer_mode_rounded,
                title: tr('Developer tools', 'أدوات المطور'),
                subtitle: tr('Internal screen previews (debug only)',
                    'معاينة الشاشات الداخلية (وضع التطوير فقط)'),
                onTap: () => openScreen(const DevNavigationHub()),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
