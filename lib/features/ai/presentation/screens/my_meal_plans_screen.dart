
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:intl/intl.dart';

import 'package:nutrivision/core/di/injection_container.dart';
import 'package:nutrivision/core/theme/app_theme_colors.dart';
import 'package:nutrivision/core/widgets/app_back_button.dart';

import 'package:nutrivision/features/ai/domain/entities/meal_plan_entity.dart';
import 'package:nutrivision/features/ai/presentation/cubit/my_meal_plans_cubit.dart';
import 'package:nutrivision/features/ai/presentation/cubit/my_meal_plans_state.dart';

import 'package:nutrivision/l10n/app_localizations.dart';

// ============================================================
// Localization helpers.
// ============================================================

String _tr(
    BuildContext context,
    String en,
    String ar,
    ) {
  return Localizations.localeOf(context).languageCode == 'ar'
      ? ar
      : en;
}

String _number(
    BuildContext context,
    num value, {
      int decimals = 0,
    }) {
  return NumberFormat.decimalPatternDigits(
    locale: Localizations.localeOf(context).toString(),
    decimalDigits: decimals,
  ).format(value);
}

String _date(
    BuildContext context,
    DateTime date,
    ) {
  return DateFormat.yMMMd(
    Localizations.localeOf(context).toString(),
  ).format(date.toUtc());
}

String _mealLabel(
    BuildContext context,
    String type,
    ) {
  final l10n = AppLocalizations.of(context);

  return switch (type) {
    'breakfast' => l10n.breakfast,
    'lunch' => l10n.lunch,
    'dinner' => l10n.dinner,
    'snack' => l10n.snack,
    _ => type,
  };
}

IconData _mealIcon(String type) {
  return switch (type) {
    'breakfast' => Icons.free_breakfast_outlined,
    'lunch' => Icons.lunch_dining_outlined,
    'dinner' => Icons.dinner_dining_outlined,
    'snack' => Icons.apple_outlined,
    _ => Icons.restaurant_menu_rounded,
  };
}

String _errorMessage(
    BuildContext context,
    MyMealPlansError? error,
    ) {
  return switch (error) {
    MyMealPlansError.authenticationRequired => _tr(
      context,
      'Sign in to access your saved meal plans.',
      'سجل الدخول للوصول إلى خططك الغذائية المحفوظة.',
    ),
    MyMealPlansError.sessionChanged => _tr(
      context,
      'Your session has changed. Reopen this screen.',
      'تغيرت جلسة تسجيل الدخول. أعد فتح هذه الشاشة.',
    ),
    MyMealPlansError.deleteFailed => _tr(
      context,
      'Unable to confirm deletion. Refresh your plans.',
      'تعذر تأكيد الحذف. أعد تحميل الخطط.',
    ),
    MyMealPlansError.deletionUnconfirmed => _tr(
      context,
      'Deletion could not be confirmed. Refresh to check.',
      'تعذر التحقق من الحذف. أعد التحميل للتحقق.',
    ),
    MyMealPlansError.unsupportedDeletion => _tr(
      context,
      'Deleting plans is currently unavailable.',
      'حذف الخطط غير متاح حاليًا.',
    ),
    _ => _tr(
      context,
      'Unable to load saved meal plans.',
      'تعذر تحميل الخطط الغذائية المحفوظة.',
    ),
  };
}

// ============================================================
// Public entry point.
// ============================================================

class MyMealPlansScreen extends StatelessWidget {
  const MyMealPlansScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocProvider<MyMealPlansCubit>(
      create: (_) => sl<MyMealPlansCubit>()..loadPlans(),
      child: const _MyMealPlansView(),
    );
  }
}

// ============================================================
// Shared page layout.
// ============================================================

class _PlansPage extends StatelessWidget {
  final String title;

  final Widget body;

  final Widget? trailing;

  const _PlansPage({
    required this.title,
    required this.body,
    this.trailing,
  });

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: context.nutriBackground,
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding:
              const EdgeInsets.fromLTRB(18, 24, 18, 18),
              child: Row(
                children: [
                  const AppBackButton(),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: context.nutriTextPrimary,
                        fontSize: 23,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  ?trailing,
                ],
              ),
            ),
            Expanded(child: body),
          ],
        ),
      ),
    );
  }
}

// ============================================================
// Shared empty, error and session states.
// ============================================================

class _StatusView extends StatelessWidget {
  final IconData icon;

  final String title;

  final String description;

  final String? actionLabel;

  final VoidCallback? onAction;

  const _StatusView({
    required this.icon,
    required this.title,
    required this.description,
    this.actionLabel,
    this.onAction,
  });

  @override
  Widget build(BuildContext context) {
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 90,
              height: 90,
              decoration: BoxDecoration(
                color: context.nutriIconTint,
                borderRadius: BorderRadius.circular(28),
              ),
              child: Icon(
                icon,
                size: 42,
                color: context.nutriPrimary,
              ),
            ),
            const SizedBox(height: 22),
            Text(
              title,
              textAlign: TextAlign.center,
              style: TextStyle(
                color: context.nutriTextPrimary,
                fontSize: 21,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 10),
            Text(
              description,
              textAlign: TextAlign.center,
              style: TextStyle(
                color: context.nutriTextSecondary,
                fontSize: 14,
                height: 1.6,
              ),
            ),
            if (onAction != null &&
                actionLabel != null) ...[
              const SizedBox(height: 24),
              FilledButton(
                onPressed: onAction,
                child: Text(actionLabel!),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _SessionUnavailable extends StatelessWidget {
  final MyMealPlansError? error;

  const _SessionUnavailable({
    this.error,
  });

  @override
  Widget build(BuildContext context) {
    return _StatusView(
      icon: Icons.lock_outline_rounded,
      title: _tr(
        context,
        'Account unavailable',
        'الحساب غير متاح',
      ),
      description: _errorMessage(
        context,
        error ?? MyMealPlansError.sessionChanged,
      ),
    );
  }
}

// ============================================================
// Saved plans list.
// ============================================================

class _MyMealPlansView extends StatefulWidget {
  const _MyMealPlansView();

  @override
  State<_MyMealPlansView> createState() =>
      _MyMealPlansViewState();
}

class _MyMealPlansViewState
    extends State<_MyMealPlansView> {
  bool _isConfirming = false;

  bool _isNavigating = false;

  bool get _isCurrentRoute =>
      mounted &&
          ModalRoute.of(context)?.isCurrent == true;

  // ==========================================================
  // Open details using the same session-owned Cubit.
  // ==========================================================

  Future<void> _openPlan(String planId) async {
    if (!_isCurrentRoute ||
        _isNavigating ||
        _isConfirming) {
      return;
    }

    final cubit = context.read<MyMealPlansCubit>();

    if (cubit.isClosed ||
        !cubit.hasCurrentSession ||
        cubit.state.isBusy ||
        cubit.state.planById(planId) == null) {
      return;
    }

    _isNavigating = true;

    try {
      await Navigator.of(context).push<void>(
        MaterialPageRoute<void>(
          builder: (_) =>
          BlocProvider<MyMealPlansCubit>.value(
            value: cubit,
            child: SavedMealPlanDetailsScreen(
              planId: planId,
            ),
          ),
        ),
      );
    } finally {
      _isNavigating = false;
    }
  }

  // ==========================================================
  // Confirm and delete an exact saved plan.
  // ==========================================================

  Future<void> _confirmDeletion(
      String planId,
      ) async {
    if (!_isCurrentRoute ||
        _isConfirming ||
        _isNavigating) {
      return;
    }

    final cubit = context.read<MyMealPlansCubit>();

    if (cubit.isClosed ||
        !cubit.hasCurrentSession ||
        !cubit.state.canDelete ||
        cubit.state.planById(planId) == null) {
      return;
    }

    final l10n = AppLocalizations.of(context);

    _isConfirming = true;

    try {
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (dialogContext) {
          return AlertDialog(
            title: Text(
              _tr(
                dialogContext,
                'Delete meal plan?',
                'حذف الخطة الغذائية؟',
              ),
            ),
            content: Text(
              _tr(
                dialogContext,
                'This will permanently remove the saved '
                    'plan. Your consumed meal history '
                    'will not be affected.',
                'سيؤدي ذلك إلى حذف الخطة المحفوظة نهائيًا. '
                    'لن يتأثر سجل الوجبات التي تناولتها.',
              ),
            ),
            actions: [
              TextButton(
                onPressed: () =>
                    Navigator.pop(dialogContext, false),
                child: Text(l10n.cancel),
              ),
              FilledButton(
                style: FilledButton.styleFrom(
                  backgroundColor:
                  Theme.of(dialogContext)
                      .colorScheme
                      .error,
                  foregroundColor:
                  Theme.of(dialogContext)
                      .colorScheme
                      .onError,
                ),
                onPressed: () =>
                    Navigator.pop(dialogContext, true),
                child: Text(
                  _tr(
                    dialogContext,
                    'Delete',
                    'حذف',
                  ),
                ),
              ),
            ],
          );
        },
      );

      if (!mounted || confirmed != true) {
        return;
      }

      if (!_isCurrentRoute ||
          cubit.isClosed ||
          !cubit.hasCurrentSession ||
          !cubit.state.canDelete ||
          cubit.state.planById(planId) == null) {
        return;
      }

      final deleted = await cubit.deletePlan(planId);

      if (!mounted) {
        return;
      }

      if (!_isCurrentRoute ||
          cubit.isClosed ||
          !cubit.hasCurrentSession) {
        return;
      }

      if (deleted) {
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(
            SnackBar(
              content: Text(
                _tr(
                  context,
                  'Meal plan deleted.',
                  'تم حذف الخطة الغذائية.',
                ),
              ),
            ),
          );
      }
    } finally {
      _isConfirming = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final cubit = context.read<MyMealPlansCubit>();

    return BlocBuilder<
        MyMealPlansCubit,
        MyMealPlansState>(
      builder: (context, state) {
        final title = _tr(
          context,
          'My Meal Plans',
          'خططي الغذائية',
        );

        if (state.isSessionInvalid ||
            !cubit.hasCurrentSession) {
          return _PlansPage(
            title: title,
            body: _SessionUnavailable(
              error: state.error,
            ),
          );
        }

        return _PlansPage(
          title: title,
          trailing: IconButton(
            tooltip: _tr(
              context,
              'Refresh',
              'تحديث',
            ),
            onPressed: state.canRefresh
                ? () => cubit.refresh()
                : null,
            icon: Icon(
              Icons.refresh_rounded,
              color: state.canRefresh
                  ? context.nutriPrimary
                  : context.nutriTextSecondary,
            ),
          ),
          body: _buildBody(
            context,
            cubit,
            state,
          ),
        );
      },
    );
  }

  Widget _buildBody(
      BuildContext context,
      MyMealPlansCubit cubit,
      MyMealPlansState state,
      ) {
    final l10n = AppLocalizations.of(context);

    if (state.isLoading ||
        state.status == MyMealPlansStatus.initial) {
      return Center(
        child: CircularProgressIndicator(
          color: context.nutriPrimary,
        ),
      );
    }

    if (state.status == MyMealPlansStatus.failure) {
      return _StatusView(
        icon: Icons.cloud_off_outlined,
        title: l10n.somethingWentWrong,
        description: _errorMessage(
          context,
          state.error,
        ),
        actionLabel: l10n.retry,
        onAction: () => cubit.loadPlans(),
      );
    }

    if (state.isEmpty) {
      return _StatusView(
        icon: Icons.calendar_month_outlined,
        title: _tr(
          context,
          'No saved meal plans yet',
          'لا توجد خطط غذائية محفوظة بعد',
        ),
        description: _tr(
          context,
          'Create a personalized meal plan with NutriAI '
              'and save it to access it here later.',
          'أنشئ خطة غذائية مخصصة باستخدام NutriAI '
              'واحفظها للوصول إليها هنا لاحقًا.',
        ),
        actionLabel: _tr(
          context,
          'Refresh',
          'تحديث',
        ),
        onAction: () => cubit.refresh(),
      );
    }

    return RefreshIndicator(
      onRefresh: cubit.refresh,
      color: context.nutriPrimary,
      child: ListView.builder(
        physics:
        const AlwaysScrollableScrollPhysics(),
        padding:
        const EdgeInsets.fromLTRB(18, 0, 18, 28),
        itemCount: state.plans.length + 1,
        itemBuilder: (context, index) {
          if (index == 0) {
            return Column(
              children: [
                _PlansOverview(
                  count: state.plans.length,
                ),
                if (state.error != null)
                  _ErrorBanner(
                    message: _errorMessage(
                      context,
                      state.error,
                    ),
                  ),
              ],
            );
          }

          final plan = state.plans[index - 1];

          return _SavedPlanCard(
            key: ValueKey(plan.id),
            plan: plan,
            isDeleting:
            state.deletingPlanId == plan.id,
            onOpen: state.isBusy
                ? null
                : () => _openPlan(plan.id),
            onDelete: state.canDelete
                ? () => _confirmDeletion(plan.id)
                : null,
          );
        },
      ),
    );
  }
}

// ============================================================
// Overview header.
// ============================================================

class _PlansOverview extends StatelessWidget {
  final int count;

  const _PlansOverview({
    required this.count,
  });

  @override
  Widget build(BuildContext context) {
    final formattedCount = _number(context, count);

    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 20),
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Color(0xFF0B6B4F),
            Color(0xFF168A65),
          ],
        ),
        borderRadius: BorderRadius.circular(25),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment:
              CrossAxisAlignment.start,
              children: [
                Text(
                  _tr(
                    context,
                    'Your nutrition journey',
                    'رحلتك الغذائية',
                  ),
                  style: const TextStyle(
                    color: Colors.white70,
                    fontSize: 13,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  _tr(
                    context,
                    '$formattedCount Saved Plans',
                    'الخطط المحفوظة: $formattedCount',
                  ),
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 27,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 7),
                Text(
                  _tr(
                    context,
                    'Plan smarter. Eat better.',
                    'خطط بذكاء. وتناول طعامًا أفضل.',
                  ),
                  style: const TextStyle(
                    color: Colors.white70,
                    fontSize: 13,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          const Icon(
            Icons.calendar_month_rounded,
            size: 46,
            color: Colors.white,
          ),
        ],
      ),
    );
  }
}

// ============================================================
// Error banner.
// ============================================================

class _ErrorBanner extends StatelessWidget {
  final String message;

  const _ErrorBanner({
    required this.message,
  });

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;

    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: colors.errorContainer,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        children: [
          Icon(
            Icons.info_outline_rounded,
            color: colors.onErrorContainer,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              message,
              style: TextStyle(
                color: colors.onErrorContainer,
                fontSize: 13,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ============================================================
// Saved plan card.
// ============================================================

class _SavedPlanCard extends StatelessWidget {
  final MealPlanEntity plan;

  final bool isDeleting;

  final VoidCallback? onOpen;

  final VoidCallback? onDelete;

  const _SavedPlanCard({
    super.key,
    required this.plan,
    required this.isDeleting,
    this.onOpen,
    this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    final days = _number(context, plan.dayCount);

    final meals = _number(context, plan.mealCount);

    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      padding: const EdgeInsets.all(17),
      decoration: BoxDecoration(
        color: context.nutriSurface,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(
          color: context.nutriBorder,
        ),
        boxShadow: context.nutriCardShadow,
      ),
      child: Column(
        crossAxisAlignment:
        CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  color: context.nutriIconTint,
                  borderRadius:
                  BorderRadius.circular(15),
                ),
                child: Icon(
                  Icons.event_note_rounded,
                  color: context.nutriPrimary,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment:
                  CrossAxisAlignment.start,
                  children: [
                    Text(
                      plan.title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color:
                        context.nutriTextPrimary,
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 5),
                    Text(
                      _date(
                        context,
                        plan.createdAt,
                      ),
                      style: TextStyle(
                        color:
                        context.nutriTextSecondary,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),
              if (isDeleting)
                const SizedBox(
                  width: 22,
                  height: 22,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                  ),
                )
              else
                IconButton(
                  tooltip: _tr(
                    context,
                    'Delete plan',
                    'حذف الخطة',
                  ),
                  onPressed: onDelete,
                  icon: Icon(
                    Icons.delete_outline_rounded,
                    color: onDelete != null
                        ? Theme.of(context)
                        .colorScheme
                        .error
                        : context.nutriTextSecondary,
                  ),
                ),
            ],
          ),
          const SizedBox(height: 14),
          Text(
            _tr(
              context,
              '$days days · $meals meals',
              'الأيام: $days · الوجبات: $meals',
            ),
            style: TextStyle(
              color: context.nutriTextSecondary,
              fontSize: 13,
              fontWeight: FontWeight.w500,
            ),
          ),
          const SizedBox(height: 12),
          Divider(
            color: context.nutriBorder,
          ),
          const SizedBox(height: 8),
          _NutritionSummary(
            calories: plan.averageDailyCalories,
            protein: plan.averageDailyProteinGrams,
            carbs: plan.averageDailyCarbsGrams,
            fat: plan.averageDailyFatGrams,
          ),
          const SizedBox(height: 8),
          Text(
            _tr(
              context,
              'Daily average',
              'المتوسط اليومي',
            ),
            style: TextStyle(
              color: context.nutriTextSecondary,
              fontSize: 11,
            ),
          ),
          const SizedBox(height: 16),
          SizedBox(
            width: double.infinity,
            child: OutlinedButton.icon(
              onPressed: onOpen,
              icon: const Icon(
                Icons.visibility_outlined,
              ),
              label: Text(
                _tr(
                  context,
                  'View Plan',
                  'عرض الخطة',
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ============================================================
// Responsive nutrition summary.
// ============================================================

class _NutritionSummary extends StatelessWidget {
  final num calories;

  final double protein;

  final double carbs;

  final double fat;

  const _NutritionSummary({
    required this.calories,
    required this.protein,
    required this.carbs,
    required this.fat,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);

    final gram = l10n.gramUnit;

    final metrics = <(String, String, Color)>[
      (
      '${_number(context, calories)} '
          '${l10n.kcalUnit}',
      l10n.calories,
      context.nutriPrimary,
      ),
      (
      '${_number(context, protein, decimals: 1)} '
          '$gram',
      l10n.protein,
      const Color(0xFF0B9B73),
      ),
      (
      '${_number(context, carbs, decimals: 1)} '
          '$gram',
      l10n.carbs,
      const Color(0xFFE7A13D),
      ),
      (
      '${_number(context, fat, decimals: 1)} '
          '$gram',
      l10n.fat,
      const Color(0xFF8B79EA),
      ),
    ];

    return LayoutBuilder(
      builder: (context, constraints) {
        final itemWidth =
            (constraints.maxWidth - 10) / 2;

        return Wrap(
          spacing: 10,
          runSpacing: 10,
          children: [
            for (final metric in metrics)
              SizedBox(
                width: itemWidth,
                child: Container(
                  padding:
                  const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color:
                    context.nutriBackground,
                    borderRadius:
                    BorderRadius.circular(14),
                  ),
                  child: Column(
                    crossAxisAlignment:
                    CrossAxisAlignment.start,
                    children: [
                      Container(
                        width: 20,
                        height: 4,
                        decoration: BoxDecoration(
                          color: metric.$3,
                          borderRadius:
                          BorderRadius.circular(4),
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        metric.$1,
                        style: TextStyle(
                          color:
                          context.nutriTextPrimary,
                          fontWeight:
                          FontWeight.w800,
                          fontSize: 15,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        metric.$2,
                        style: TextStyle(
                          color:
                          context.nutriTextSecondary,
                          fontSize: 11,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
}

// ============================================================
// Saved meal plan details.
//
// Only the plan ID is passed through navigation.
// The actual plan remains owned by the shared Cubit.
// ============================================================

class SavedMealPlanDetailsScreen
    extends StatelessWidget {
  final String planId;

  const SavedMealPlanDetailsScreen({
    super.key,
    required this.planId,
  });

  @override
  Widget build(BuildContext context) {
    final cubit = context.read<MyMealPlansCubit>();

    return BlocBuilder<
        MyMealPlansCubit,
        MyMealPlansState>(
      builder: (context, state) {
        final title = _tr(
          context,
          'Meal Plan Details',
          'تفاصيل الخطة الغذائية',
        );

        if (state.isSessionInvalid ||
            !cubit.hasCurrentSession) {
          return _PlansPage(
            title: title,
            body: _SessionUnavailable(
              error: state.error,
            ),
          );
        }

        final plan = state.planById(planId);

        if (plan == null) {
          return _PlansPage(
            title: title,
            body: _StatusView(
              icon: Icons.event_busy_outlined,
              title: _tr(
                context,
                'Plan unavailable',
                'الخطة غير متاحة',
              ),
              description: _tr(
                context,
                'Return to your saved plans and refresh '
                    'the list.',
                'ارجع إلى الخطط المحفوظة وأعد تحميل القائمة.',
              ),
            ),
          );
        }

        return _PlansPage(
          title: title,
          body: ListView(
            padding: const EdgeInsets.fromLTRB(
              18,
              0,
              18,
              28,
            ),
            children: [
              _PlanDetailsHeader(plan: plan),
              const SizedBox(height: 18),
              for (final day in plan.days)
                _PlannedDayCard(day: day),
            ],
          ),
        );
      },
    );
  }
}

// ============================================================
// Plan details header.
// ============================================================

class _PlanDetailsHeader extends StatelessWidget {
  final MealPlanEntity plan;

  const _PlanDetailsHeader({
    required this.plan,
  });

  @override
  Widget build(BuildContext context) {
    final days = _number(context, plan.dayCount);

    final meals = _number(context, plan.mealCount);

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: context.nutriSurface,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(
          color: context.nutriBorder,
        ),
        boxShadow: context.nutriCardShadow,
      ),
      child: Column(
        crossAxisAlignment:
        CrossAxisAlignment.start,
        children: [
          Icon(
            Icons.calendar_today_rounded,
            color: context.nutriPrimary,
            size: 34,
          ),
          const SizedBox(height: 14),
          Text(
            plan.title,
            style: TextStyle(
              color: context.nutriTextPrimary,
              fontSize: 23,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            _date(context, plan.createdAt),
            style: TextStyle(
              color: context.nutriTextSecondary,
              fontSize: 13,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            _tr(
              context,
              '$days days · $meals meals',
              'الأيام: $days · الوجبات: $meals',
            ),
            style: TextStyle(
              color: context.nutriTextSecondary,
              fontSize: 13,
            ),
          ),
          const SizedBox(height: 18),
          Text(
            _tr(
              context,
              'Average Daily Nutrition',
              'متوسط التغذية اليومي',
            ),
            style: TextStyle(
              color: context.nutriTextPrimary,
              fontSize: 16,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 12),
          _NutritionSummary(
            calories: plan.averageDailyCalories,
            protein: plan.averageDailyProteinGrams,
            carbs: plan.averageDailyCarbsGrams,
            fat: plan.averageDailyFatGrams,
          ),
          const SizedBox(height: 14),
          Text(
            _tr(
              context,
              'This is a saved dietary plan, '
                  'not a record of consumed meals.',
              'هذه خطة غذائية محفوظة، وليست سجلًا '
                  'للوجبات التي تناولتها.',
            ),
            style: TextStyle(
              color: context.nutriTextSecondary,
              fontSize: 12,
              height: 1.5,
            ),
          ),
        ],
      ),
    );
  }
}

// ============================================================
// Individual planned day.
// ============================================================

class _PlannedDayCard extends StatelessWidget {
  final PlannedDay day;

  const _PlannedDayCard({
    required this.day,
  });

  @override
  Widget build(BuildContext context) {
    final dayNumber = _number(
      context,
      day.dayNumber,
    );

    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: context.nutriSurface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: context.nutriBorder,
        ),
      ),
      child: Column(
        crossAxisAlignment:
        CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                Icons.today_rounded,
                color: context.nutriPrimary,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  _tr(
                    context,
                    'Day $dayNumber',
                    'اليوم $dayNumber',
                  ),
                  style: TextStyle(
                    color:
                    context.nutriTextPrimary,
                    fontSize: 19,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          _NutritionSummary(
            calories: day.calories,
            protein: day.proteinGrams,
            carbs: day.carbsGrams,
            fat: day.fatGrams,
          ),
          const SizedBox(height: 16),
          for (final meal in day.meals)
            _PlannedMealCard(meal: meal),
        ],
      ),
    );
  }
}

// ============================================================
// Individual planned meal.
// ============================================================

class _PlannedMealCard extends StatelessWidget {
  final PlannedMeal meal;

  const _PlannedMealCard({
    required this.meal,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(13),
      decoration: BoxDecoration(
        color: context.nutriBackground,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment:
        CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                _mealIcon(meal.normalizedType),
                color: context.nutriPrimary,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  _mealLabel(
                    context,
                    meal.normalizedType,
                  ),
                  style: TextStyle(
                    color:
                    context.nutriTextPrimary,
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              Text(
                '${_number(context, meal.calories)} '
                    '${l10n.kcalUnit}',
                style: TextStyle(
                  color: context.nutriPrimary,
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            '${l10n.protein}: '
                '${_number(context, meal.proteinGrams, decimals: 1)} '
                '${l10n.gramUnit}  ·  '
                '${l10n.carbs}: '
                '${_number(context, meal.carbsGrams, decimals: 1)} '
                '${l10n.gramUnit}  ·  '
                '${l10n.fat}: '
                '${_number(context, meal.fatGrams, decimals: 1)} '
                '${l10n.gramUnit}',
            style: TextStyle(
              color: context.nutriTextSecondary,
              fontSize: 11,
              height: 1.5,
            ),
          ),
          Divider(
            height: 22,
            color: context.nutriBorder,
          ),
          for (final food in meal.foods)
            _PlannedFoodRow(food: food),
        ],
      ),
    );
  }
}

// ============================================================
// Individual food and quantity.
// ============================================================

class _PlannedFoodRow extends StatelessWidget {
  final PlannedFood food;

  const _PlannedFoodRow({
    required this.food,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);

    return Padding(
      padding: const EdgeInsets.symmetric(
        vertical: 8,
      ),
      child: Row(
        crossAxisAlignment:
        CrossAxisAlignment.start,
        children: [
          Icon(
            Icons.restaurant_outlined,
            size: 19,
            color: context.nutriTextSecondary,
          ),
          const SizedBox(width: 9),
          Expanded(
            child: Column(
              crossAxisAlignment:
              CrossAxisAlignment.start,
              children: [
                Text(
                  food.name,
                  style: TextStyle(
                    color:
                    context.nutriTextPrimary,
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  '${_number(context, food.grams, decimals: 1)} '
                      '${l10n.gramUnit}',
                  style: TextStyle(
                    color:
                    context.nutriTextSecondary,
                    fontSize: 12,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Text(
            '${_number(context, food.calories)} '
                '${l10n.kcalUnit}',
            style: TextStyle(
              color: context.nutriTextPrimary,
              fontSize: 12,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}
