import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'package:nutrivision/core/constants/app_colors.dart';
import 'package:nutrivision/core/di/injection_container.dart';
import 'package:nutrivision/core/routes/app_routes.dart';
import 'package:nutrivision/core/theme/app_theme_colors.dart';

import 'package:nutrivision/features/goals/domain/entities/user_goals_entity.dart';
import 'package:nutrivision/features/home/presentation/cubit/home_cubit.dart';
import 'package:nutrivision/features/home/presentation/cubit/home_state.dart';
import 'package:nutrivision/features/meal_tracking/domain/entities/meal_entity.dart';
import 'package:nutrivision/features/profile/data/profile_repository.dart';

import 'package:nutrivision/l10n/app_localizations.dart';

import '../../../../core/widgets/dev_navigation_hub.dart';
import '../../../meal_tracking/models/meal.dart';
import '../widgets/home_widgets.dart';
import '../widgets/no_meals_state.dart';
import '../widgets/home_goals_status.dart';
import 'package:nutrivision/core/routes/app_navigation.dart';
import 'package:nutrivision/features/meal_history/view/meal_history_screen.dart';

// Enable Firestore-backed Home.
const bool kUseLiveHome = true;

Color _muted(BuildContext context) =>
    context.nutriTextSecondary;

// Demo goals retained for existing widget tests.
const int kGoalKcal = 2200;
const double kGoalP = 140;
const double kGoalC = 250;
const double kGoalF = 70;
const double kGoalWater = 2.5;

// ============================================================
// Home Screen
// ============================================================

class HomeScreen extends StatelessWidget {
  final VoidCallback? onSeeAllMeals;
  final List<Meal>? initialMeals;

  const HomeScreen({
    super.key,
    this.onSeeAllMeals,
    this.initialMeals,
  });

  @override
  Widget build(BuildContext context) {
    final canUseLiveHome =
        kUseLiveHome &&
            Firebase.apps.isNotEmpty &&
            sl.isRegistered<HomeCubit>();

    if (initialMeals != null || !canUseLiveHome) {
      return _StaticHome(
        onSeeAllMeals: onSeeAllMeals,
        initialMeals: initialMeals,
      );
    }

    return BlocProvider<HomeCubit>(
      create: (_) => sl<HomeCubit>()..start(),
      child: _LiveHome(
        onSeeAllMeals: onSeeAllMeals,
      ),
    );
  }
}

// ============================================================
// Static Home
// ============================================================

class _StaticHome extends StatefulWidget {
  final VoidCallback? onSeeAllMeals;
  final List<Meal>? initialMeals;

  const _StaticHome({
    this.onSeeAllMeals,
    this.initialMeals,
  });

  @override
  State<_StaticHome> createState() =>
      _StaticHomeState();
}

class _StaticHomeState extends State<_StaticHome> {
  late final List<Meal> meals =
      widget.initialMeals ??
          [
            Meal(
              type: 'Breakfast',
              icon: '🥣',
              name: 'Protein Oatmeal',
              time: '8:15',
              kcal: 420,
              protein: 32,
              carbs: 45,
              fat: 11,
            ),
            Meal(
              type: 'Lunch',
              icon: '🍗',
              name: 'Grilled Chicken Bowl',
              time: '1:30',
              kcal: 650,
              protein: 55,
              carbs: 60,
              fat: 18,
            ),
            Meal(
              type: 'Dinner',
              icon: '🐟',
              name: 'Tuna Potato Bowl',
              time: '8:00',
              kcal: 480,
              protein: 45,
              carbs: 15,
              fat: 13,
            ),
          ];

  double water = 1.6;

  void _addWater() {
    setState(() {
      water = (water + 0.25).clamp(
        0.0,
        kGoalWater,
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    if (meals.isEmpty) {
      return const _EmptyHome();
    }

    return _HomeContent(
      meals: meals,
      waterLiters: water,
      onAddWater: _addWater,
      onSeeAllMeals: widget.onSeeAllMeals,
    );
  }
}

// ============================================================
// Live Home
// ============================================================

class _LiveHome extends StatelessWidget {
  final VoidCallback? onSeeAllMeals;

  const _LiveHome({
    this.onSeeAllMeals,
  });


  static Meal _toMeal(MealEntity entity) {
    return Meal.fromEntity(entity);
  }


  static void _addWater(BuildContext context) {
    context.read<HomeCubit>().addWater(250);
  }

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<HomeCubit, HomeState>(
      builder: (context, state) {
        switch (state.status) {
          case HomeStatus.loading:
            return Scaffold(
              backgroundColor:
              Theme.of(context).scaffoldBackgroundColor,
              body: const Center(
                child: CircularProgressIndicator(),
              ),
            );

          case HomeStatus.error:
            return _HomeError(
              message: state.errorMessage,
              onRetry: () =>
                  context.read<HomeCubit>().start(),
            );

          case HomeStatus.empty:
          case HomeStatus.success:
            return _HomeContent(
              meals: state.meals.map(_toMeal).toList(),
              waterLiters: state.waterMl / 1000.0,

              goals: state.hasGoals
                  ? state.goals
                  : null,

              goalsStatus: state.goalsStatus,

              onRetryGoals: () =>
                  context.read<HomeCubit>().start(),

              isLive: true,

              onAddWater: () =>
                  _addWater(context),

              onSeeAllMeals: onSeeAllMeals,
            );
        }
      },
    );
  }
}

// ============================================================
// Account Greeting
// ============================================================

class _HomeGreeting extends StatefulWidget {
  final bool arabic;

  const _HomeGreeting({
    required this.arabic,
  });

  @override
  State<_HomeGreeting> createState() =>
      _HomeGreetingState();
}

class _HomeGreetingState
    extends State<_HomeGreeting> {
  ProfileRepository? _profileRepository;

  Stream<User?>? _users;

  User? _initialUser;

  @override
  void initState() {
    super.initState();

    if (!sl.isRegistered<ProfileRepository>()) {
      return;
    }

    final repository = sl<ProfileRepository>();

    _profileRepository = repository;
    _users = repository.users;
    _initialUser = repository.currentUser;
  }

  @override
  Widget build(BuildContext context) {
    final repository = _profileRepository;
    final users = _users;

    if (repository == null || users == null) {
      return _GreetingText(
        arabic: widget.arabic,
        name: '',
      );
    }

    return StreamBuilder<User?>(
      stream: users,
      initialData: _initialUser,
      builder: (context, session) {
        final user = session.data;

        if (user == null) {
          return _GreetingText(
            arabic: widget.arabic,
            name: '',
          );
        }

        return _UserProfileGreeting(
          key: ValueKey(user.uid),
          user: user,
          repository: repository,
          arabic: widget.arabic,
        );
      },
    );
  }
}

// ============================================================
// User Profile Greeting
// ============================================================

class _UserProfileGreeting extends StatefulWidget {
  final User user;
  final ProfileRepository repository;
  final bool arabic;

  const _UserProfileGreeting({
    super.key,
    required this.user,
    required this.repository,
    required this.arabic,
  });

  @override
  State<_UserProfileGreeting> createState() =>
      _UserProfileGreetingState();
}

class _UserProfileGreetingState
    extends State<_UserProfileGreeting> {
  late Stream<UserProfile> _profileStream;

  @override
  void initState() {
    super.initState();

    _profileStream =
        widget.repository.watchProfile(widget.user);
  }

  @override
  void didUpdateWidget(
      covariant _UserProfileGreeting oldWidget,
      ) {
    super.didUpdateWidget(oldWidget);

    if (oldWidget.user.uid != widget.user.uid ||
        oldWidget.repository != widget.repository) {
      _profileStream =
          widget.repository.watchProfile(widget.user);
    }
  }

  String _displayName(UserProfile? profile) {
    final profileName = profile?.name.trim();

    if (profileName != null &&
        profileName.isNotEmpty) {
      return profileName;
    }

    final authName =
    widget.user.displayName?.trim();

    if (authName != null && authName.isNotEmpty) {
      return authName;
    }

    return widget.user.email
        ?.split('@')
        .first
        .trim() ??
        '';
  }


  @override
  Widget build(BuildContext context) {
    return StreamBuilder<UserProfile>(
      stream: _profileStream,
      initialData: UserProfile.fromDocument(
        widget.user.uid,
        null,
        widget.user,
      ),
      builder: (context, snapshot) {
        return _GreetingText(
          arabic: widget.arabic,
          name: _displayName(snapshot.data),
        );
      },
    );
  }
}

// ============================================================
// Greeting Text
// ============================================================

class _GreetingText extends StatelessWidget {
  final bool arabic;
  final String name;

  const _GreetingText({
    required this.arabic,
    required this.name,
  });

  String _greeting() {
    final hour = DateTime.now().hour;

    if (arabic) {
      if (hour < 12) return 'صباح الخير';
      if (hour < 18) return 'نهارك سعيد';

      return 'مساء الخير';
    }

    if (hour < 12) return 'Good morning';
    if (hour < 18) return 'Good afternoon';

    return 'Good evening';
  }

  @override
  Widget build(BuildContext context) {
    final greeting = _greeting();

    final text = name.isEmpty
        ? '$greeting 👋'
        : arabic
        ? '$greeting، $name 👋'
        : '$greeting, $name 👋';

    return Text(
      text,
      style: const TextStyle(
        fontSize: 23,
        fontWeight: FontWeight.w800,
        height: 1.25,
      ),
    );
  }
}

// ============================================================
// Empty Home
// ============================================================

class _EmptyHome extends StatelessWidget {
  const _EmptyHome();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor:
      Theme.of(context).scaffoldBackgroundColor,
      body: SafeArea(
        child: NoMealsState(
          onAddMeal: () => Navigator.pushNamed(
            context,
            AppRoutes.searchFood,
          ),
        ),
      ),
    );
  }
}

// ============================================================
// Home Error
// ============================================================

class _HomeError extends StatelessWidget {
  final String? message;
  final VoidCallback onRetry;

  const _HomeError({
    this.message,
    required this.onRetry,
  });

  @override
  Widget build(BuildContext context) {
    final arabic =
        Localizations.localeOf(context)
            .languageCode ==
            'ar';

    return Scaffold(
      backgroundColor:
      Theme.of(context).scaffoldBackgroundColor,
      body: SafeArea(
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  message ??
                      (arabic
                          ? 'حدث خطأ ما.'
                          : 'Something went wrong.'),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 12),
                TextButton(
                  onPressed: onRetry,
                  child: Text(
                    arabic
                        ? 'إعادة المحاولة'
                        : 'Retry',
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

// ============================================================
// Shared Home Content
// ============================================================

class _HomeContent extends StatelessWidget {
  final List<Meal> meals;

  final double waterLiters;

  final VoidCallback onAddWater;

  final VoidCallback? onSeeAllMeals;

  final UserGoalsEntity? goals;

  final bool isLive;

  final HomeGoalsStatus goalsStatus;

  final VoidCallback? onRetryGoals;

  const _HomeContent({
    required this.meals,
    required this.waterLiters,
    required this.onAddWater,
    this.onSeeAllMeals,
    this.goals,
    this.isLive = false,
    this.goalsStatus =
        HomeGoalsStatus.unavailable,
    this.onRetryGoals,
  });
  void _openAllMeals(BuildContext context) {
    final callback = onSeeAllMeals;

    if (callback != null) {
      callback();
      return;
    }

    if (AppNavigation.hasMainNavigation(context)) {
      AppNavigation.goMeals(context);
      return;
    }

    Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) => const MealHistoryScreen(),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    // Use saved targets for live accounts.
    // Zero represents an unavailable target.

    final calorieGoal = goals != null &&
        goals!.dailyCalories > 0
        ? goals!.dailyCalories
        : (isLive ? 0 : kGoalKcal);

    final proteinGoal = goals != null &&
        goals!.dailyProteinGrams > 0
        ? goals!.dailyProteinGrams.toDouble()
        : (isLive ? 0.0 : kGoalP);

    final carbsGoal = goals != null &&
        goals!.dailyCarbsGrams > 0
        ? goals!.dailyCarbsGrams.toDouble()
        : (isLive ? 0.0 : kGoalC);

    final fatGoal = goals != null &&
        goals!.dailyFatGrams > 0
        ? goals!.dailyFatGrams.toDouble()
        : (isLive ? 0.0 : kGoalF);

    final waterGoal = goals != null &&
        goals!.dailyWaterMl > 0
        ? goals!.dailyWaterMl / 1000.0
        : (isLive ? 0.0 : kGoalWater);

    final theme = Theme.of(context);

    final ink =
        theme.textTheme.bodyLarge?.color ??
            context.nutriTextPrimary;

    final muted = _muted(context);

    final l10n = AppLocalizations.of(context);

    final arabic =
        Localizations.localeOf(context)
            .languageCode ==
            'ar';

    final kcal = meals.fold<int>(
      0,
          (total, meal) => total + meal.kcal,
    );

    final prot = meals.fold<double>(
      0,
          (total, meal) => total + meal.protein,
    );

    final carb = meals.fold<double>(
      0,
          (total, meal) => total + meal.carbs,
    );

    final fat = meals.fold<double>(
      0,
          (total, meal) => total + meal.fat,
    );

    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      body: SafeArea(
        child: DefaultTextStyle.merge(
          style: TextStyle(color: ink),

          child: ListView(
            padding: const EdgeInsets.fromLTRB(
              20,
              20,
              20,
              32,
            ),

            children: [
              // ==============================
              // Header
              // ==============================

              Row(
                crossAxisAlignment:
                CrossAxisAlignment.start,

                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment:
                      CrossAxisAlignment.start,

                      children: [
                        _HomeGreeting(
                          arabic: arabic,
                        ),

                        const SizedBox(height: 2),

                        Text(
                          arabic
                              ? 'لنجعل اليوم مليئًا بالإنجازات.'
                              : 'Let’s make today count.',
                          style: TextStyle(
                            fontSize: 13.5,
                            color: muted,
                          ),
                        ),
                      ],
                    ),
                  ),

                  // User tools: available in every build mode.
                  const SizedBox(width: 8),
                  IconButton(
                    onPressed: () {
                      Navigator.of(context).push<void>(
                        MaterialPageRoute<void>(
                          builder: (_) => const ToolsHub(),
                        ),
                      );
                    },
                    tooltip: arabic ? 'الأدوات' : 'Tools',
                    style: IconButton.styleFrom(
                      backgroundColor: theme.colorScheme.primary
                          .withValues(alpha: 0.10),
                      foregroundColor: theme.colorScheme.primary,
                      minimumSize: const Size(46, 46),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    icon: const Icon(
                      Icons.grid_view_rounded,
                      size: 24,
                    ),
                  ),
                ],
              ),

              const SizedBox(height: 18),

              // ==============================
              // Nutrition goals status
              // ==============================

              if (isLive && onRetryGoals != null)
                HomeGoalsStatusCard(
                  status: goalsStatus,
                  onRetry: onRetryGoals!,
                ),

              // ==============================
              // Calories
              // ==============================

              CaloriesCard(
                kcal: kcal,
                goal: calorieGoal,
              ),

              const SizedBox(height: 14),

              // ==============================
              // Macronutrients
              // ==============================

              Row(
                children: [
                  Expanded(
                    child: MacroCard(
                      label: l10n.protein,
                      value: prot,
                      goal: proteinGoal,
                      color: context.nutriPrimary,
                    ),
                  ),

                  const SizedBox(width: 10),

                  Expanded(
                    child: MacroCard(
                      label: l10n.carbs,
                      value: carb,
                      goal: carbsGoal,
                      color: AppColors.accentOrange,
                    ),
                  ),

                  const SizedBox(width: 10),

                  Expanded(
                    child: MacroCard(
                      label: l10n.fat,
                      value: fat,
                      goal: fatGoal,
                      color: AppColors.hydrationBlue,
                    ),
                  ),
                ],
              ),

              const SizedBox(height: 22),

              // ==============================
              // Today's Meals
              // ==============================

              Row(
                children: [
                  Expanded(
                    child: Text(
                      arabic
                          ? 'وجبات اليوم'
                          : 'Today’s Meals',
                      style: const TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),

                  GestureDetector(
                    onTap: () => _openAllMeals(context),

                    child: Text(
                      arabic
                          ? 'عرض الكل'
                          : 'See all',

                      style: TextStyle(
                        color: context.nutriPrimary,
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ),

              const SizedBox(height: 12),


              OutlinedButton.icon(
                onPressed: () => Navigator.pushNamed(
                  context,
                  AppRoutes.searchFood,
                ),
                icon: const Icon(
                  Icons.add_rounded,
                  size: 21,
                ),
                label: Text(
                  arabic ? 'إضافة طعام' : 'Add Food',
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 14,
                  ),
                ),
                style: OutlinedButton.styleFrom(
                  foregroundColor: context.nutriPrimary,
                  minimumSize: const Size.fromHeight(48),
                  side: BorderSide(
                    color: context.nutriPrimary.withValues(
                      alpha: 0.45,
                    ),
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
              ),

              const SizedBox(height: 12),


              for (final meal in meals) ...[
                MealTile(
                  meal: meal,

                  onTap: meal.id == null
                      ? null
                      : () {
                    Navigator.pushNamed(
                      context,
                      AppRoutes.mealDetails,
                      arguments: MealDetailsArgs(
                        mealId: meal.id!,
                      ),
                    );
                  },
                ),

                const SizedBox(height: 12),
              ],

              const SizedBox(height: 4),

              // ==============================
              // Hydration
              // ==============================

              WaterBar(
                water: waterLiters,
                goal: waterGoal,
                onTap: onAddWater,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
