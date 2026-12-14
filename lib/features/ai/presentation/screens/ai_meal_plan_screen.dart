import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:intl/intl.dart' show NumberFormat;

import 'package:nutrivision/core/constants/app_colors.dart';
import 'package:nutrivision/core/di/injection_container.dart';
import 'package:nutrivision/core/theme/app_theme_colors.dart';
import 'package:nutrivision/features/ai/domain/entities/meal_plan_entity.dart';
import 'package:nutrivision/features/ai/domain/failures/nutri_ai_failure.dart';
import 'package:nutrivision/features/ai/presentation/cubit/nutri_ai_cubit.dart';
import 'package:nutrivision/features/ai/presentation/cubit/nutri_ai_state.dart';
import 'package:nutrivision/l10n/app_localizations.dart';
import 'my_meal_plans_screen.dart';

const String _kPlanPrompt =
    'Generate a varied two-day meal plan with '
    'breakfast, lunch and dinner for each day.';

const Color _kProteinColor = Color(0xFF0B9B73);
const Color _kCarbsColor = Color(0xFFE7A13D);
const Color _kFatColor = Color(0xFF8B79EA);

const double _kMaxContentWidth = 840;

bool _isArabic(BuildContext context) {
  return Localizations.localeOf(context).languageCode == 'ar';
}

String _localized(
    BuildContext context, {
      required String en,
      required String ar,
    }) {
  return _isArabic(context) ? ar : en;
}

NumberFormat _numberFormat(BuildContext context) {
  return NumberFormat.decimalPattern(
    Localizations.localeOf(context).toString(),
  );
}

NumberFormat _macroFormat(BuildContext context) {
  return NumberFormat.decimalPatternDigits(
    locale: Localizations.localeOf(context).toString(),
    decimalDigits: 1,
  );
}

String _gramUnit(BuildContext context) {
  return _isArabic(context) ? 'جم' : 'g';
}

String _dayLabel(BuildContext context, int dayNumber) {
  final number = _numberFormat(context).format(dayNumber);

  return _localized(
    context,
    en: 'Day $number',
    ar: 'اليوم $number',
  );
}

Duration _motion(BuildContext context, int milliseconds) {
  return MediaQuery.of(context).disableAnimations
      ? Duration.zero
      : Duration(milliseconds: milliseconds);
}

BoxDecoration _cardDecoration(
    BuildContext context, {
      double radius = 18,
      Color? borderColor,
    }) {
  return BoxDecoration(
    color: context.nutriSurface,
    borderRadius: BorderRadius.circular(radius),
    border: Border.all(
      color: borderColor ?? context.nutriBorder,
    ),
  );
}

TextStyle _headingStyle(
    BuildContext context, {
      double size = 16,
    }) {
  return TextStyle(
    fontSize: size,
    fontWeight: FontWeight.w800,
    color: context.nutriTextPrimary,
  );
}

TextStyle _secondaryStyle(
    BuildContext context, {
      double size = 12,
    }) {
  return TextStyle(
    fontSize: size,
    height: 1.4,
    color: context.nutriTextSecondary,
  );
}

Widget _smallLoader({
  Color color = AppColors.aiPurple,
  double size = 18,
}) {
  return SizedBox(
    width: size,
    height: size,
    child: CircularProgressIndicator(
      strokeWidth: 2,
      color: color,
    ),
  );
}

class AiMealPlanScreen extends StatelessWidget {
  const AiMealPlanScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocProvider<NutriAiCubit>(
      create: (_) =>
      sl<NutriAiCubit>()..generatePlan(_kPlanPrompt),
      child: const _MealPlanView(),
    );
  }
}

class _MealPlanView extends StatefulWidget {
  const _MealPlanView();

  @override
  State<_MealPlanView> createState() => _MealPlanViewState();
}

class _MealPlanViewState extends State<_MealPlanView> {
  int _selectedDayNumber = 1;
  int _interactionRevision = 0;
  bool _sessionInvalidated = false;

  final _messengerKey = GlobalKey<ScaffoldMessengerState>();

  bool get _isActiveRoute =>
      mounted && ModalRoute.of(context)?.isCurrent == true;

  bool _isSessionInvalid(NutriAiState state) =>
      _sessionInvalidated || state.isSessionInvalid;

  bool _isCurrentInteraction(
      NutriAiCubit cubit,
      int revision,
      ) {
    return _isActiveRoute &&
        !cubit.isClosed &&
        !_isSessionInvalid(cubit.state) &&
        revision == _interactionRevision &&
        identical(context.read<NutriAiCubit>(), cubit);
  }

  void _dismissOwnedSnackBar() {
    final messenger = _messengerKey.currentState;

    if (messenger == null || !messenger.mounted) {
      return;
    }

    messenger.clearSnackBars();
    messenger.removeCurrentSnackBar();
  }

  void _invalidateLocalSession() {
    if (!mounted || _sessionInvalidated) {
      return;
    }

    _interactionRevision++;

    _dismissOwnedSnackBar();

    setState(() {
      _sessionInvalidated = true;
      _selectedDayNumber = 1;
    });
  }

  void _onStateChanged(NutriAiState state) {
    if (state.isSessionInvalid) {
      _invalidateLocalSession();
    }
  }

  PlannedDay? _resolveSelectedDay(MealPlanEntity? plan) {
    if (plan == null || plan.days.isEmpty) {
      return null;
    }

    return plan.getDay(_selectedDayNumber) ??
        plan.days.first;
  }

  void _selectDay(int dayNumber) {
    if (!_isActiveRoute) {
      return;
    }

    final cubit = context.read<NutriAiCubit>();
    final state = cubit.state;

    if (cubit.isClosed ||
        state.isBusy ||
        _isSessionInvalid(state)) {
      return;
    }

    final plan = state.plan;

    if (plan == null ||
        plan.getDay(dayNumber) == null ||
        _selectedDayNumber == dayNumber) {
      return;
    }

    setState(() {
      _selectedDayNumber = dayNumber;
    });
  }

  static String _slotLabel(
      AppLocalizations l10n,
      String type,
      ) {
    switch (type.trim().toLowerCase()) {
      case 'breakfast':
        return l10n.breakfast;

      case 'lunch':
        return l10n.lunch;

      case 'dinner':
        return l10n.dinner;

      case 'snack':
      case 'snacks':
        return l10n.snack;

      default:
        return type;
    }
  }

  static String _emoji(String type) {
    switch (type.trim().toLowerCase()) {
      case 'breakfast':
        return '🥣';

      case 'lunch':
        return '🍗';

      case 'dinner':
        return '🐟';

      case 'snack':
      case 'snacks':
        return '🍎';

      default:
        return '🍽️';
    }
  }

  // Screen-local notification protection.

  void _showFeedback(
      String message, {
        bool isError = false,
      }) {
    if (!_isActiveRoute || _sessionInvalidated) {
      return;
    }

    final cubit = context.read<NutriAiCubit>();

    if (cubit.isClosed ||
        _isSessionInvalid(cubit.state)) {
      return;
    }

    final messenger = _messengerKey.currentState;

    if (messenger == null || !messenger.mounted) {
      return;
    }

    _dismissOwnedSnackBar();

    messenger.showSnackBar(
      SnackBar(
        content: Text(message),
        behavior: SnackBarBehavior.floating,
        backgroundColor:
        isError ? AppColors.error : null,
      ),
    );
  }

  // Typed failure localization.

  String _localizedFailure(
      BuildContext context,
      NutriAiFailure? failure, {
        required String fallback,
      }) {
    if (failure == null) {
      return fallback;
    }

    if (!_isArabic(context)) {
      return failure.message;
    }

    switch (failure.type) {
      case NutriAiFailureType.sessionChanged:
        return 'تغيرت جلسة تسجيل الدخول. '
            'أعد فتح الشاشة للمتابعة.';

      case NutriAiFailureType.authenticationRequired:
        return 'يجب تسجيل الدخول أولًا.';

      case NutriAiFailureType.network:
        return 'تحقق من اتصال الإنترنت وحاول مرة أخرى.';

      case NutriAiFailureType.timeout:
        return failure.operation == NutriAiOperation.savePlan
            ? 'تعذر تأكيد حفظ الخطة الغذائية. '
            'أعد محاولة حفظ الخطة نفسها.'
            : 'انتهت مهلة الطلب. حاول مرة أخرى.';

      case NutriAiFailureType.invalidInput:
        return 'الطلب أو الخطة غير صالحين. تحقق من البيانات.';

      case NutriAiFailureType.invalidResponse:
        return 'تعذر الحصول على نتيجة غذائية صالحة. '
            'حاول مرة أخرى.';

      case NutriAiFailureType.noAlternatives:
        return 'لا توجد وجبة بديلة مناسبة حاليًا.';

      case NutriAiFailureType.unsupportedOperation:
        return 'هذه العملية غير متاحة حاليًا.';

      case NutriAiFailureType.persistence:
        return 'تعذر تأكيد حفظ الخطة الغذائية.';

      case NutriAiFailureType.unknown:
        switch (failure.operation) {
          case NutriAiOperation.generatePlan:
            return 'تعذر إنشاء الخطة الغذائية. حاول مرة أخرى.';

          case NutriAiOperation.swapPlannedMeal:
            return 'تعذر استبدال الوجبة. '
                'تم الاحتفاظ بالوجبة الأصلية.';

          case NutriAiOperation.savePlan:
            return 'تعذر تأكيد حفظ الخطة الغذائية.';

          default:
            return fallback;
        }
    }
  }

  bool _canRetryFailure(
      NutriAiFailure? failure,
      NutriAiOperation operation,
      ) {
    return failure == null ||
        (failure.operation == operation &&
            failure.isRetryable);
  }

  bool _canSaveCurrentPlan(NutriAiState state) {
    if (_isSessionInvalid(state) ||
        !state.canSavePlan) {
      return false;
    }

    final failure = state.planOperationFailure;

    return failure == null ||
        failure.operation != NutriAiOperation.savePlan ||
        failure.isRetryable;
  }

  // Safe meal plan generation.

  Future<void> _generate() async {
    if (!_isActiveRoute) {
      return;
    }

    final cubit = context.read<NutriAiCubit>();

    if (cubit.isClosed ||
        !cubit.state.canGeneratePlan ||
        _isSessionInvalid(cubit.state)) {
      return;
    }

    final previousPlan = cubit.state.plan;

    final revision = ++_interactionRevision;

    _dismissOwnedSnackBar();

    await cubit.generatePlan(_kPlanPrompt);

    if (!mounted) {
      return;
    }

    if (!_isCurrentInteraction(cubit, revision)) {
      return;
    }

    final currentPlan = cubit.state.plan;

    if (cubit.state.isSuccess &&
        currentPlan != null &&
        currentPlan.isValid &&
        !identical(previousPlan, currentPlan)) {
      setState(() {
        _selectedDayNumber =
            currentPlan.days.first.dayNumber;
      });
    }
  }

  // Safe targeted meal replacement.

  Future<void> _swapMeal({
    required MealPlanEntity expectedPlan,
    required int dayNumber,
    required PlannedMeal expectedMeal,
  }) async {
    if (!_isActiveRoute) {
      return;
    }

    final cubit = context.read<NutriAiCubit>();
    final state = cubit.state;

    if (cubit.isClosed ||
        state.isBusy ||
        _isSessionInvalid(state) ||
        !cubit.supportsTargetedMealSwap ||
        !identical(state.plan, expectedPlan)) {
      return;
    }

    final selectedDay = _resolveSelectedDay(state.plan);

    if (selectedDay == null ||
        selectedDay.dayNumber != dayNumber) {
      return;
    }

    final currentMeal = state.getPlannedMeal(
      dayNumber: dayNumber,
      mealType: expectedMeal.normalizedType,
    );

    if (!identical(currentMeal, expectedMeal) ||
        !state.canSwapPlannedMeal(
          dayNumber: dayNumber,
          mealType: expectedMeal.normalizedType,
        )) {
      return;
    }

    final revision = ++_interactionRevision;

    _dismissOwnedSnackBar();

    final replacement = await cubit.swapPlannedMeal(
      dayNumber: dayNumber,
      mealType: expectedMeal.normalizedType,
      expectedPlanId: expectedPlan.id,
      expectedMeal: expectedMeal,
    );

    if (!mounted) {
      return;
    }

    if (!_isCurrentInteraction(cubit, revision)) {
      return;
    }

    final latestState = cubit.state;

    if (replacement == null) {
      if (!identical(latestState.plan, expectedPlan) ||
          latestState.isBusy) {
        return;
      }

      final failure = latestState.planOperationFailure;

      if (failure != null &&
          (failure.invalidatesSession ||
              failure.operation !=
                  NutriAiOperation.swapPlannedMeal)) {
        return;
      }

      _showFeedback(
        _localizedFailure(
          context,
          failure,
          fallback: _localized(
            context,
            en: 'Could not replace this meal. '
                'Your original meal is unchanged.',
            ar: 'تعذر استبدال الوجبة. '
                'تم الاحتفاظ بالوجبة الأصلية.',
          ),
        ),
        isError: true,
      );

      return;
    }

    final committedMeal = latestState.getPlannedMeal(
      dayNumber: dayNumber,
      mealType: replacement.normalizedType,
    );

    if (!identical(committedMeal, replacement) ||
        latestState.isBusy) {
      return;
    }

    final revisionCreated =
        latestState.plan?.id != expectedPlan.id;

    _showFeedback(
      revisionCreated
          ? _localized(
        context,
        en: 'Meal replaced. Save your updated plan '
            'as a new version.',
        ar: 'تم استبدال الوجبة. احفظ الخطة المعدلة '
            'كنسخة جديدة.',
      )
          : _localized(
        context,
        en: 'Meal replaced successfully.',
        ar: 'تم استبدال الوجبة بنجاح.',
      ),
    );
  }

  // Safe plan persistence.

  Future<void> _savePlan(
      MealPlanEntity expectedPlan,
      ) async {
    if (!_isActiveRoute) {
      return;
    }

    final cubit = context.read<NutriAiCubit>();
    final state = cubit.state;

    if (cubit.isClosed ||
        _isSessionInvalid(state) ||
        !_canSaveCurrentPlan(state) ||
        !identical(state.plan, expectedPlan)) {
      return;
    }

    final revision = ++_interactionRevision;

    _dismissOwnedSnackBar();

    final savedCount = await cubit.savePlan(
      expectedPlanId: expectedPlan.id,
      expectedPlan: expectedPlan,
    );

    if (!mounted) {
      return;
    }

    if (!_isCurrentInteraction(cubit, revision)) {
      return;
    }

    final latestState = cubit.state;

    if (!identical(latestState.plan, expectedPlan) ||
        latestState.isBusy) {
      return;
    }

    final success =
        savedCount == expectedPlan.mealCount &&
            latestState.planSaved;

    if (success) {
      final count =
      _numberFormat(context).format(savedCount);

      _showFeedback(
        _localized(
          context,
          en: 'All $count meals saved successfully.',
          ar: 'تم حفظ جميع الوجبات وعددها $count بنجاح.',
        ),
      );

      return;
    }

    final failure = latestState.planOperationFailure;

    if (failure != null &&
        (failure.invalidatesSession ||
            failure.operation != NutriAiOperation.savePlan)) {
      return;
    }

    final message = latestState.hasUnconfirmedPlanSave
        ? _unconfirmedSaveMessage(context, latestState)
        : _localizedFailure(
      context,
      failure,
      fallback: _localized(
        context,
        en: 'Could not save the meal plan.',
        ar: 'تعذر حفظ الخطة الغذائية.',
      ),
    );

    _showFeedback(message, isError: true);
  }



// ============================================================
// Open saved meal plans after confirmed persistence.
// ============================================================

  Future<void> _openSavedPlans() async {
    if (!_isActiveRoute) {
      return;
    }

    final cubit = context.read<NutriAiCubit>();
    final state = cubit.state;

    if (cubit.isClosed ||
        _isSessionInvalid(state) ||
        state.isBusy ||
        !state.planSaved) {
      return;
    }

    _interactionRevision++;

    _dismissOwnedSnackBar();

    await Navigator.of(context).pushReplacement<void, void>(
      MaterialPageRoute<void>(
        builder: (_) => const MyMealPlansScreen(),
      ),
    );
  }


  String _unconfirmedSaveMessage(
      BuildContext context,
      NutriAiState state,
      ) {
    return _canSaveCurrentPlan(state)
        ? _localized(
      context,
      en: 'The last save was not confirmed. '
          'Retry saving the unchanged plan. '
          'Further edits create a new version.',
      ar: 'لم يتم تأكيد الحفظ السابق. '
          'أعد محاولة حفظ الخطة دون تعديلها. '
          'تؤدي التعديلات إلى إنشاء نسخة جديدة.',
    )
        : _localized(
      context,
      en: 'The last save was not confirmed. '
          'Check your saved plans before continuing.',
      ar: 'لم يتم تأكيد الحفظ السابق. '
          'تحقق من الخطط المحفوظة قبل المتابعة.',
    );
  }

  @override
  void dispose() {
    _sessionInvalidated = true;
    _interactionRevision++;
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ScaffoldMessenger(
      key: _messengerKey,
      child: Scaffold(
        backgroundColor: context.nutriBackground,
        body: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(
                maxWidth: _kMaxContentWidth,
              ),
              child: BlocConsumer<NutriAiCubit, NutriAiState>(
                listenWhen: (previous, current) =>
                previous.isSessionInvalid !=
                    current.isSessionInvalid,
                listener: (_, state) =>
                    _onStateChanged(state),
                builder: (context, state) {
                  return LayoutBuilder(
                    builder: (context, constraints) {
                      final padding =
                      constraints.maxWidth >= 600
                          ? 24.0
                          : 16.0;

                      return ListView(
                        key: const PageStorageKey(
                          'ai_meal_plan_scroll',
                        ),
                        keyboardDismissBehavior:
                        ScrollViewKeyboardDismissBehavior.onDrag,
                        padding: EdgeInsets.fromLTRB(
                          padding, 12, padding, 28,
                        ),
                        children: [
                          _buildHeader(context),
                          const SizedBox(height: 20),
                          ..._buildContent(context, state),
                        ],
                      );
                    },
                  );
                },
              ),
            ),
          ),
        ),
      ),
    );
  }

  List<Widget> _buildContent(
      BuildContext context,
      NutriAiState state,
      ) {
    final cubit = context.read<NutriAiCubit>();
    final plan = state.plan;
    final selectedDay = _resolveSelectedDay(plan);

    final sessionInvalid = _isSessionInvalid(state);

    final canGenerate =
        !sessionInvalid &&
            !cubit.isClosed &&
            state.canGeneratePlan;

    final generationFailure =
    state.failure?.operation == NutriAiOperation.generatePlan
        ? state.failure
        : state.planOperationFailure?.operation ==
        NutriAiOperation.generatePlan
        ? state.planOperationFailure
        : null;

    final canRetryGeneration =
        canGenerate &&
            _canRetryFailure(
              generationFailure,
              NutriAiOperation.generatePlan,
            );

    if (sessionInvalid) {
      if (!_sessionInvalidated) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted && !_sessionInvalidated) {
            _invalidateLocalSession();
          }
        });
      }

      final authenticationRequired = [
        state.failure,
        state.planOperationFailure,
        state.recommendationOperationFailure,
      ].any(
            (failure) =>
        failure?.type ==
            NutriAiFailureType.authenticationRequired,
      );

      return [
        _ScreenMessage(
          icon: Icons.shield_outlined,
          title: authenticationRequired
              ? _localized(
            context,
            en: 'Sign in required',
            ar: 'تسجيل الدخول مطلوب',
          )
              : _localized(
            context,
            en: 'Session has changed',
            ar: 'تغيرت جلسة تسجيل الدخول',
          ),
          description: authenticationRequired
              ? _localized(
            context,
            en: 'Sign in and reopen this screen.',
            ar: 'سجل الدخول ثم أعد فتح هذه الشاشة.',
          )
              : _localized(
            context,
            en: 'Your previous meal plan was hidden '
                'to protect your data. '
                'Reopen this screen to continue.',
            ar: 'تم إخفاء خطتك الغذائية السابقة '
                'لحماية بياناتك. أعد فتح الشاشة للمتابعة.',
          ),
          color: AppColors.error,
          actionLabel: _localized(
            context,
            en: 'Go Back',
            ar: 'رجوع',
          ),
          action: Navigator.of(context).canPop()
              ? () {
            if (!_isActiveRoute) {
              return;
            }
            unawaited(
              Navigator.of(this.context).maybePop(),
            );
          }
              : null,
        ),
      ];
    }

    if (plan == null ||
        selectedDay == null ||
        !state.hasValidPlan) {
      if (state.isLoading) {
        return const [_MealPlanSkeleton()];
      }

      if (state.isFailure || plan != null) {
        return [
          _ScreenMessage(
            icon: Icons.cloud_off_rounded,
            title: _localized(
              context,
              en: 'Unable to generate your plan',
              ar: 'تعذر إنشاء خطتك الغذائية',
            ),
            description: _localizedFailure(
              context,
              generationFailure,
              fallback: _localized(
                context,
                en: 'We could not prepare a valid meal plan.',
                ar: 'تعذر إعداد خطة غذائية صالحة.',
              ),
            ),
            color: AppColors.error,
            actionLabel: AppLocalizations.of(context).retry,
            action: canRetryGeneration ? _generate : null,
          ),
        ];
      }

      return [
        _ScreenMessage(
          icon: Icons.calendar_month_rounded,
          title: _localized(
            context,
            en: 'Create your meal plan',
            ar: 'أنشئ خطتك الغذائية',
          ),
          description: _localized(
            context,
            en: 'Explore AI-generated meal suggestions '
                'for two days.',
            ar: 'اكتشف اقتراحات غذائية لمدة يومين '
                'باستخدام الذكاء الاصطناعي.',
          ),
          color: AppColors.aiPurple,
          actionLabel: _localized(
            context,
            en: 'Generate Meal Plan',
            ar: 'إنشاء خطة غذائية',
          ),
          action: canGenerate ? _generate : null,
        ),
      ];
    }

    final l10n = AppLocalizations.of(context);
    final busy = state.isBusy;

    return [
      if (state.isLoading) ...[
        _RegenerationBanner(),
        const SizedBox(height: 12),
      ],

      _PlanStatusCard(plan: plan, state: state),

      const SizedBox(height: 12),

      _DaySelector(
        days: plan.days,
        selectedDayNumber: selectedDay.dayNumber,
        enabled: !busy,
        onDaySelected: _selectDay,
      ),

      const SizedBox(height: 12),

      _SummaryCard(day: selectedDay),

      const SizedBox(height: 20),

      _buildMealsHeader(context, selectedDay),

      const SizedBox(height: 12),

      for (final meal in selectedDay.meals) ...[
        _PlannedMealTile(
          key: ValueKey(
            '${plan.id}_'
                '${selectedDay.dayNumber}_'
                '${meal.normalizedType}',
          ),
          meal: meal,
          slot: _slotLabel(l10n, meal.normalizedType),
          emoji: _emoji(meal.normalizedType),
          showSwap: cubit.supportsTargetedMealSwap,
          isSwapping: state.isSwappingPlannedMeal(
            dayNumber: selectedDay.dayNumber,
            mealType: meal.normalizedType,
          ),
          onSwap: cubit.supportsTargetedMealSwap &&
              state.canSwapPlannedMeal(
                dayNumber: selectedDay.dayNumber,
                mealType: meal.normalizedType,
              )
              ? () => _swapMeal(
            expectedPlan: plan,
            dayNumber: selectedDay.dayNumber,
            expectedMeal: meal,
          )
              : null,
        ),
        const SizedBox(height: 12),
      ],

      if (!busy) ...[
        ..._buildOperationFeedback(
          context,
          state: state,
          plan: plan,
        ),
      ],


      _buildSaveButton(
        context,
        plan: plan,
        state: state,
        onPressed: _canSaveCurrentPlan(state)
            ? () => _savePlan(plan)
            : null,
      ),

      if (state.planSaved) ...[
        const SizedBox(height: 10),

        OutlinedButton.icon(
          key: const ValueKey(
            'meal_plan_view_saved',
          ),
          onPressed: state.isBusy ||
              _isSessionInvalid(state)
              ? null
              : _openSavedPlans,
          icon: const Icon(
            Icons.bookmarks_outlined,
            size: 20,
          ),
          label: Text(
            _localized(
              context,
              en: 'View Saved Plans',
              ar: 'عرض الخطط المحفوظة',
            ),
            textAlign: TextAlign.center,
          ),
          style: OutlinedButton.styleFrom(
            minimumSize: const Size(0, 52),
            foregroundColor: context.nutriPrimary,
            backgroundColor: context.nutriSurface,
            side: BorderSide(
              color: context.nutriPrimary,
            ),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
            ),
            textStyle: const TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      ],


      const SizedBox(height: 10),

      OutlinedButton.icon(
        key: const ValueKey('meal_plan_regenerate'),
        onPressed: canGenerate ? _generate : null,
        icon: state.isLoading
            ? _smallLoader()
            : const Icon(Icons.auto_awesome, size: 19),
        label: Text(
          state.isLoading
              ? _localized(
            context,
            en: 'Generating plan...',
            ar: 'جارٍ إنشاء الخطة...',
          )
              : l10n.regenerateWithAI,
          textAlign: TextAlign.center,
        ),
        style: OutlinedButton.styleFrom(
          minimumSize: const Size(0, 52),
          padding: const EdgeInsets.symmetric(
            horizontal: 14,
            vertical: 12,
          ),
          foregroundColor: AppColors.aiPurple,
          backgroundColor: context.nutriSurface,
          side: BorderSide(
            color: busy
                ? context.nutriBorder
                : AppColors.aiPurple.withValues(alpha: 0.5),
          ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
          textStyle: const TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),

      const SizedBox(height: 14),

      Text(
        _localized(
          context,
          en: 'AI-generated nutritional estimates. '
              'Review ingredients and serving sizes '
              'before using this plan.',
          ar: 'القيم الغذائية تقديرية ومولدة بالذكاء الاصطناعي. '
              'راجع المكونات والكميات قبل استخدام الخطة.',
        ),
        textAlign: TextAlign.center,
        style: _secondaryStyle(context, size: 11),
      ),
    ];
  }

  // Typed operation-specific feedback.

  List<Widget> _buildOperationFeedback(
      BuildContext context, {
        required NutriAiState state,
        required MealPlanEntity plan,
      }) {
    if (_isSessionInvalid(state)) {
      return const <Widget>[];
    }

    final l10n = AppLocalizations.of(context);
    final failure = state.planOperationFailure;
    final widgets = <Widget>[];

    final swapFailed =
        failure?.operation == NutriAiOperation.swapPlannedMeal;

    final saveFailed =
        failure?.operation == NutriAiOperation.savePlan;

    final generationFailed =
        state.failure?.operation == NutriAiOperation.generatePlan ||
            failure?.operation == NutriAiOperation.generatePlan;

    if (swapFailed) {
      final message = _localizedFailure(
        context,
        failure,
        fallback: _localized(
          context,
          en: 'Meal replacement failed.',
          ar: 'تعذر استبدال الوجبة.',
        ),
      );

      final unchanged = _localized(
        context,
        en: 'Your original plan is unchanged.',
        ar: 'لم تتغير خطتك الأصلية.',
      );

      widgets.addAll([
        _PlanError(message: '$message\n$unchanged'),
        const SizedBox(height: 12),
      ]);
    }

    if (state.hasUnconfirmedPlanSave || saveFailed) {
      widgets.addAll([
        _PlanError(
          message: state.hasUnconfirmedPlanSave
              ? _unconfirmedSaveMessage(context, state)
              : _localizedFailure(
            context,
            failure,
            fallback: _localized(
              context,
              en: 'Could not save the meal plan.',
              ar: 'تعذر حفظ الخطة الغذائية.',
            ),
          ),
          retryLabel: l10n.retry,
          onRetry: _canSaveCurrentPlan(state)
              ? () => unawaited(_savePlan(plan))
              : null,
        ),
        const SizedBox(height: 12),
      ]);
    }

    if (generationFailed) {
      final generationFailure =
      state.failure?.operation ==
          NutriAiOperation.generatePlan
          ? state.failure
          : failure;

      final message = _localizedFailure(
        context,
        generationFailure,
        fallback: _localized(
          context,
          en: 'Could not generate a new plan.',
          ar: 'تعذر إنشاء خطة جديدة.',
        ),
      );

      final preserved = _localized(
        context,
        en: 'Your previous plan remains available.',
        ar: 'لا تزال خطتك السابقة متاحة.',
      );

      widgets.addAll([
        _PlanError(
          message: '$message\n$preserved',
          retryLabel: l10n.retry,
          onRetry: state.canGeneratePlan &&
              _canRetryFailure(
                generationFailure,
                NutriAiOperation.generatePlan,
              )
              ? () => unawaited(_generate())
              : null,
        ),
        const SizedBox(height: 12),
      ]);
    }

    if (!generationFailed &&
        !swapFailed &&
        !saveFailed &&
        !state.hasUnconfirmedPlanSave &&
        (state.hasPlanOperationError || state.isFailure)) {
      widgets.addAll([
        _PlanError(
          message: _localizedFailure(
            context,
            failure ?? state.failure,
            fallback: _localized(
              context,
              en: 'The last operation could not be completed. '
                  'Your current plan remains available.',
              ar: 'تعذر إكمال العملية السابقة. '
                  'لا تزال خطتك الحالية متاحة.',
            ),
          ),
        ),
        const SizedBox(height: 12),
      ]);
    }

    return widgets;
  }

  Widget _buildHeader(BuildContext context) {
    final l10n = AppLocalizations.of(context);

    return Row(
      children: [
        DecoratedBox(
          decoration: _cardDecoration(context, radius: 12),
          child: IconButton(
            tooltip: l10n.back,
            onPressed: () => Navigator.maybePop(context),
            icon: const BackButtonIcon(),
            color: context.nutriTextPrimary,
          ),
        ),

        const SizedBox(width: 12),

        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Semantics(
                header: true,
                child: Text(
                  l10n.yourAiMealPlan,
                  style: _headingStyle(context, size: 22),
                ),
              ),

              const SizedBox(height: 4),

              Text(
                _localized(
                  context,
                  en: '✦ AI-generated meal suggestions',
                  ar: '✦ اقتراحات غذائية بالذكاء الاصطناعي',
                ),
                style: const TextStyle(
                  fontSize: 12,
                  color: AppColors.aiPurple,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildMealsHeader(
      BuildContext context,
      PlannedDay day,
      ) {
    final format = _numberFormat(context);

    return Row(
      children: [
        Expanded(
          child: Semantics(
            header: true,
            child: Text(
              _localized(
                context,
                en: '${_dayLabel(context, day.dayNumber)} Meals',
                ar: 'وجبات اليوم ${format.format(day.dayNumber)}',
              ),
              style: _headingStyle(context, size: 17),
            ),
          ),
        ),

        const SizedBox(width: 8),

        Flexible(
          child: Text(
            _localized(
              context,
              en: '${format.format(day.mealCount)} '
                  '${day.mealCount == 1 ? 'meal' : 'meals'}',
              ar: 'عدد الوجبات: ${format.format(day.mealCount)}',
            ),
            textAlign: TextAlign.end,
            style: _secondaryStyle(context),
          ),
        ),
      ],
    );
  }

  Widget _buildSaveButton(
      BuildContext context, {
        required MealPlanEntity plan,
        required NutriAiState state,
        required VoidCallback? onPressed,
      }) {
    final count = _numberFormat(context).format(plan.mealCount);

    final String label;

    if (state.savingPlan) {
      label = _localized(
        context,
        en: 'Saving meal plan...',
        ar: 'جارٍ حفظ الخطة الغذائية...',
      );
    } else if (state.planSaved) {
      label = _localized(
        context,
        en: 'Meal Plan Saved',
        ar: 'تم حفظ الخطة الغذائية',
      );
    } else if (state.hasUnconfirmedPlanSave) {
      final failure = state.planOperationFailure;

      final retryable =
          failure == null ||
              failure.operation != NutriAiOperation.savePlan ||
              failure.isRetryable;

      label = retryable
          ? _localized(
        context,
        en: 'Retry Saving Meal Plan',
        ar: 'إعادة محاولة حفظ الخطة',
      )
          : _localized(
        context,
        en: 'Save Not Confirmed',
        ar: 'الحفظ غير مؤكد',
      );
    } else {
      label = _localized(
        context,
        en: 'Save All $count Meals',
        ar: 'حفظ جميع الوجبات ($count)',
      );
    }

    return ElevatedButton.icon(
      key: const ValueKey('meal_plan_save'),
      onPressed: onPressed,
      icon: state.savingPlan
          ? _smallLoader(color: context.nutriOnPrimary)
          : Icon(
        state.planSaved
            ? Icons.check_circle_rounded
            : state.hasUnconfirmedPlanSave
            ? Icons.refresh_rounded
            : Icons.bookmark_add_outlined,
        size: 20,
      ),
      label: Text(label, textAlign: TextAlign.center),
      style: ElevatedButton.styleFrom(
        minimumSize: const Size(0, 54),
        padding: const EdgeInsets.symmetric(
          horizontal: 14,
          vertical: 12,
        ),
        backgroundColor: context.nutriPrimary,
        foregroundColor: context.nutriOnPrimary,
        disabledBackgroundColor: state.planSaved
            ? context.nutriPrimary.withValues(alpha: 0.15)
            : context.nutriPrimary.withValues(alpha: 0.5),
        disabledForegroundColor: state.planSaved
            ? context.nutriPrimary
            : context.nutriOnPrimary,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
        ),
        textStyle: const TextStyle(
          fontSize: 14,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}
class _MealPlanSkeleton extends StatelessWidget {
  const _MealPlanSkeleton();

  @override
  Widget build(BuildContext context) {
    final label = _localized(
      context,
      en: 'Creating your meal plan',
      ar: 'جارٍ إعداد خطتك الغذائية',
    );

    return Semantics(
      container: true,
      liveRegion: true,
      label: label,
      child: ExcludeSemantics(
        child: Column(
          key: const ValueKey('meal_plan_loading'),
          children: [
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(16),
              decoration: _cardDecoration(context),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      _smallLoader(size: 24),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment:
                          CrossAxisAlignment.start,
                          children: [
                            Text(
                              label,
                              style: _headingStyle(context),
                            ),
                            const SizedBox(height: 5),
                            Text(
                              _localized(
                                context,
                                en: 'Preparing meal suggestions '
                                    'and nutritional estimates...',
                                ar: 'جارٍ إعداد الوجبات '
                                    'والقيم الغذائية التقديرية...',
                              ),
                              style: _secondaryStyle(context),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),

                  const SizedBox(height: 16),

                  ClipRRect(
                    borderRadius: BorderRadius.circular(8),
                    child: const LinearProgressIndicator(
                      minHeight: 4,
                      color: AppColors.aiPurple,
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 14),

            Container(
              padding: const EdgeInsets.all(16),
              decoration: _cardDecoration(context),
              child: const Column(
                children: [
                  Row(
                    children: [
                      _SkeletonBlock(width: 96, height: 34),
                      SizedBox(width: 10),
                      _SkeletonBlock(width: 96, height: 34),
                    ],
                  ),

                  SizedBox(height: 20),

                  Row(
                    children: [
                      _SkeletonBlock(
                        width: 96,
                        height: 96,
                        radius: 48,
                      ),

                      SizedBox(width: 16),

                      Expanded(
                        child: Column(
                          children: [
                            _SkeletonBlock(height: 12),
                            SizedBox(height: 14),
                            _SkeletonBlock(height: 12),
                            SizedBox(height: 14),
                            _SkeletonBlock(height: 12),
                          ],
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),

            const SizedBox(height: 14),

            for (var i = 0; i < 3; i++) ...[
              const _MealSkeletonCard(),
              const SizedBox(height: 12),
            ],
          ],
        ),
      ),
    );
  }
}

class _SkeletonBlock extends StatelessWidget {
  final double? width;
  final double height;
  final double radius;

  const _SkeletonBlock({
    this.width,
    required this.height,
    this.radius = 10,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: width ?? double.infinity,
      height: height,
      decoration: BoxDecoration(
        color: context.nutriBorder.withValues(alpha: 0.65),
        borderRadius: BorderRadius.circular(radius),
      ),
    );
  }
}

class _MealSkeletonCard extends StatelessWidget {
  const _MealSkeletonCard();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: _cardDecoration(context),
      child: const Column(
        children: [
          Row(
            children: [
              _SkeletonBlock(
                width: 48,
                height: 48,
                radius: 14,
              ),

              SizedBox(width: 12),

              Expanded(
                child: Column(
                  children: [
                    _SkeletonBlock(height: 12),
                    SizedBox(height: 9),
                    _SkeletonBlock(height: 10),
                  ],
                ),
              ),
            ],
          ),

          SizedBox(height: 16),

          Row(
            children: [
              Expanded(
                child: _SkeletonBlock(height: 58),
              ),
              SizedBox(width: 8),
              Expanded(
                child: _SkeletonBlock(height: 58),
              ),
              SizedBox(width: 8),
              Expanded(
                child: _SkeletonBlock(height: 58),
              ),
            ],
          ),

          SizedBox(height: 14),

          _SkeletonBlock(height: 36),
        ],
      ),
    );
  }
}

class _ScreenMessage extends StatelessWidget {
  final IconData icon;
  final String title;
  final String description;
  final Color color;
  final String actionLabel;
  final VoidCallback? action;

  const _ScreenMessage({
    required this.icon,
    required this.title,
    required this.description,
    required this.color,
    required this.actionLabel,
    required this.action,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(24),
      decoration: _cardDecoration(context, radius: 24),
      child: Column(
        children: [
          Container(
            width: 80,
            height: 80,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: color.withValues(alpha: 0.10),
            ),
            child: Icon(
              icon,
              size: 38,
              color: color,
            ),
          ),

          const SizedBox(height: 20),

          Semantics(
            header: true,
            liveRegion: true,
            child: Text(
              title,
              textAlign: TextAlign.center,
              style: _headingStyle(context, size: 20),
            ),
          ),

          const SizedBox(height: 10),

          Text(
            description,
            textAlign: TextAlign.center,
            style: _secondaryStyle(context, size: 14),
          ),

          const SizedBox(height: 24),

          SizedBox(
            width: double.infinity,
            child: ElevatedButton(
              key: const ValueKey('meal_plan_state_action'),
              onPressed: action,
              style: ElevatedButton.styleFrom(
                minimumSize: const Size(0, 50),
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 12,
                ),
                backgroundColor: context.nutriPrimary,
                foregroundColor: context.nutriOnPrimary,
                elevation: 0,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
              child: Text(
                actionLabel,
                textAlign: TextAlign.center,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _RegenerationBanner extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Semantics(
      liveRegion: true,
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: _cardDecoration(
          context,
          borderColor: AppColors.aiPurple.withValues(
            alpha: 0.35,
          ),
        ),
        child: Column(
          children: [
            Row(
              children: [
                _smallLoader(size: 22),

                const SizedBox(width: 12),

                Expanded(
                  child: Column(
                    crossAxisAlignment:
                    CrossAxisAlignment.start,
                    children: [
                      Text(
                        _localized(
                          context,
                          en: 'Generating a new plan',
                          ar: 'جارٍ إنشاء خطة جديدة',
                        ),
                        style: _headingStyle(context, size: 14),
                      ),

                      const SizedBox(height: 4),

                      Text(
                        _localized(
                          context,
                          en: 'Your current plan remains available.',
                          ar: 'لا تزال خطتك الحالية متاحة.',
                        ),
                        style: _secondaryStyle(context),
                      ),
                    ],
                  ),
                ),
              ],
            ),

            const SizedBox(height: 12),

            ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: const LinearProgressIndicator(
                minHeight: 3,
                color: AppColors.aiPurple,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _PlanStatusCard extends StatelessWidget {
  final MealPlanEntity plan;
  final NutriAiState state;

  const _PlanStatusCard({
    required this.plan,
    required this.state,
  });

  @override
  Widget build(BuildContext context) {
    final format = _numberFormat(context);

    final String title;
    final String description;
    final IconData icon;
    final Color color;

    if (state.savingPlan) {
      title = _localized(
        context,
        en: 'Saving Plan',
        ar: 'جارٍ حفظ الخطة',
      );

      description = _localized(
        context,
        en: 'Saving all days and meals.',
        ar: 'يتم حفظ جميع الأيام والوجبات.',
      );

      icon = Icons.cloud_upload_outlined;
      color = AppColors.aiPurple;
    } else if (state.planSaved) {
      title = _localized(
        context,
        en: 'Saved Plan',
        ar: 'خطة محفوظة',
      );

      description = _localized(
        context,
        en: 'All meals have been saved. '
            'Further changes create a new version.',
        ar: 'تم حفظ جميع الوجبات. '
            'تؤدي التعديلات إلى إنشاء نسخة جديدة.',
      );

      icon = Icons.bookmark_added_rounded;
      color = context.nutriPrimary;
    } else if (state.hasUnconfirmedPlanSave) {
      title = _localized(
        context,
        en: 'Save Not Confirmed',
        ar: 'الحفظ غير مؤكد',
      );

      final failure = state.planOperationFailure;

      final canRetry =
          failure == null ||
              failure.operation != NutriAiOperation.savePlan ||
              failure.isRetryable;

      description = canRetry
          ? _localized(
        context,
        en: 'Retry saving the unchanged plan.',
        ar: 'أعد محاولة حفظ الخطة دون تعديلها.',
      )
          : _localized(
        context,
        en: 'Check your saved plans before continuing.',
        ar: 'تحقق من الخطط المحفوظة قبل المتابعة.',
      );

      icon = Icons.info_outline_rounded;
      color = AppColors.error;
    } else {
      title = _localized(
        context,
        en: 'Draft Plan',
        ar: 'مسودة خطة',
      );

      description = _localized(
        context,
        en: 'Customize your meals before saving.',
        ar: 'يمكنك تعديل الوجبات قبل الحفظ.',
      );

      icon = Icons.edit_note_rounded;
      color = AppColors.aiPurple;
    }

    final counts = _localized(
      context,
      en: '${format.format(plan.dayCount)} days · '
          '${format.format(plan.mealCount)} meals',
      ar: 'عدد الأيام: ${format.format(plan.dayCount)}'
          ' · عدد الوجبات: ${format.format(plan.mealCount)}',
    );

    return Semantics(
      liveRegion: true,
      child: AnimatedContainer(
        duration: _motion(context, 180),
        padding: const EdgeInsets.all(14),
        decoration: _cardDecoration(context),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 42,
              height: 42,
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.10),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Center(
                child: state.savingPlan
                    ? _smallLoader(color: color)
                    : Icon(
                  icon,
                  size: 22,
                  color: color,
                ),
              ),
            ),

            const SizedBox(width: 12),

            Expanded(
              child: Column(
                crossAxisAlignment:
                CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: _headingStyle(context, size: 15),
                  ),

                  const SizedBox(height: 4),

                  Text(
                    counts,
                    style: _secondaryStyle(context),
                  ),

                  const SizedBox(height: 6),

                  Text(
                    description,
                    style: _secondaryStyle(context),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _DaySelector extends StatelessWidget {
  final List<PlannedDay> days;
  final int selectedDayNumber;
  final bool enabled;
  final ValueChanged<int> onDaySelected;

  const _DaySelector({
    required this.days,
    required this.selectedDayNumber,
    required this.enabled,
    required this.onDaySelected,
  });

  @override
  Widget build(BuildContext context) {
    final format = _numberFormat(context);

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: _cardDecoration(context, radius: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                Icons.calendar_month_rounded,
                size: 20,
                color: context.nutriPrimary,
              ),

              const SizedBox(width: 8),

              Expanded(
                child: Text(
                  _localized(
                    context,
                    en: 'Meal Plan Days',
                    ar: 'أيام الخطة الغذائية',
                  ),
                  style: _headingStyle(context, size: 14),
                ),
              ),

              Flexible(
                child: Text(
                  _localized(
                    context,
                    en: '${format.format(days.length)} '
                        '${days.length == 1 ? 'day' : 'days'}',
                    ar: 'عدد الأيام: ${format.format(days.length)}',
                  ),
                  textAlign: TextAlign.end,
                  style: _secondaryStyle(context),
                ),
              ),
            ],
          ),

          const SizedBox(height: 12),

          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final day in days)
                _buildChip(context, day),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildChip(
      BuildContext context,
      PlannedDay day,
      ) {
    final selected = day.dayNumber == selectedDayNumber;

    return ChoiceChip(
      key: ValueKey('meal_plan_day_${day.dayNumber}'),
      label: Text(_dayLabel(context, day.dayNumber)),
      selected: selected,
      showCheckmark: false,
      onSelected: enabled
          ? (value) {
        if (value) {
          onDaySelected(day.dayNumber);
        }
      }
          : null,
      avatar: Icon(
        selected
            ? Icons.check_circle_rounded
            : Icons.calendar_today_rounded,
        size: 16,
        color: selected
            ? context.nutriOnPrimary
            : context.nutriTextSecondary,
      ),
      labelStyle: TextStyle(
        fontSize: 13,
        fontWeight: selected
            ? FontWeight.w700
            : FontWeight.w500,
        color: selected
            ? context.nutriOnPrimary
            : context.nutriTextPrimary,
      ),
      backgroundColor: context.nutriBackground,
      selectedColor: context.nutriPrimary,
      disabledColor: selected
          ? context.nutriPrimary.withValues(alpha: 0.65)
          : context.nutriBackground,
      side: BorderSide(
        color: selected
            ? context.nutriPrimary
            : context.nutriBorder,
      ),
      padding: const EdgeInsets.symmetric(
        horizontal: 12,
        vertical: 8,
      ),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
      ),
    );
  }
}
class _MacroValue {
  final String label;
  final double grams;
  final double energy;
  final Color color;

  const _MacroValue({
    required this.label,
    required this.grams,
    required this.energy,
    required this.color,
  });
}

List<_MacroValue> _nutritionMacros(
    BuildContext context, {
      required double protein,
      required double carbs,
      required double fat,
    }) {
  return [
    _MacroValue(
      label: _localized(
        context,
        en: 'Protein',
        ar: 'البروتين',
      ),
      grams: protein,
      energy: protein * 4,
      color: _kProteinColor,
    ),

    _MacroValue(
      label: _localized(
        context,
        en: 'Carbs',
        ar: 'الكربوهيدرات',
      ),
      grams: carbs,
      energy: carbs * 4,
      color: _kCarbsColor,
    ),

    _MacroValue(
      label: _localized(
        context,
        en: 'Fat',
        ar: 'الدهون',
      ),
      grams: fat,
      energy: fat * 9,
      color: _kFatColor,
    ),
  ];
}

class _SummaryCard extends StatelessWidget {
  final PlannedDay day;

  const _SummaryCard({
    required this.day,
  });

  @override
  Widget build(BuildContext context) {
    final format = _numberFormat(context);
    final macroFormat = _macroFormat(context);

    final macros = _nutritionMacros(
      context,
      protein: day.proteinGrams,
      carbs: day.carbsGrams,
      fat: day.fatGrams,
    );

    final totalEnergy = macros.fold<double>(
      0,
          (sum, macro) => sum + macro.energy,
    );

    double ratio(_MacroValue macro) {
      if (!totalEnergy.isFinite || totalEnergy <= 0) {
        return 0;
      }

      return (macro.energy / totalEnergy)
          .clamp(0.0, 1.0)
          .toDouble();
    }

    final ratios = [
      for (final macro in macros) ratio(macro),
    ];

    final calories = format.format(day.calories);

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: _cardDecoration(
        context,
        radius: 20,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: context.nutriPrimary.withValues(
                    alpha: 0.10,
                  ),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(
                  Icons.insights_rounded,
                  color: context.nutriPrimary,
                  size: 21,
                ),
              ),

              const SizedBox(width: 10),

              Expanded(
                child: Column(
                  crossAxisAlignment:
                  CrossAxisAlignment.start,
                  children: [
                    Semantics(
                      header: true,
                      child: Text(
                        _localized(
                          context,
                          en: 'Daily Nutrition',
                          ar: 'الملخص الغذائي اليومي',
                        ),
                        style: _headingStyle(context),
                      ),
                    ),

                    const SizedBox(height: 3),

                    Text(
                      _dayLabel(context, day.dayNumber),
                      style: _secondaryStyle(context),
                    ),
                  ],
                ),
              ),
            ],
          ),

          const SizedBox(height: 22),

          LayoutBuilder(
            builder: (context, constraints) {
              final chartSize = math.min(
                132.0,
                constraints.maxWidth,
              );

              final chart = Semantics(
                label: _localized(
                  context,
                  en: 'Total daily calories: $calories',
                  ar: 'إجمالي السعرات اليومية: $calories',
                ),
                child: ExcludeSemantics(
                  child: SizedBox(
                    width: chartSize,
                    height: chartSize,
                    child: Stack(
                      alignment: Alignment.center,
                      children: [
                        SizedBox.expand(
                          child: CustomPaint(
                            painter: _NutritionRingPainter(
                              ratios: ratios,
                              trackColor: context.nutriBorder,
                            ),
                          ),
                        ),

                        Padding(
                          padding: const EdgeInsets.all(18),
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  calories,
                                  style: _headingStyle(
                                    context,
                                    size: 28,
                                  ),
                                ),

                                const SizedBox(height: 3),

                                Text(
                                  _localized(
                                    context,
                                    en: 'kcal',
                                    ar: 'سعرة حرارية',
                                  ),
                                  style: _secondaryStyle(
                                    context,
                                    size: 11,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              );

              final legend = Column(
                children: [
                  for (var i = 0; i < macros.length; i++) ...[
                    _NutritionMacroRow(
                      macro: macros[i],
                      amount: macroFormat.format(
                        macros[i].grams,
                      ),
                      ratio: ratios[i],
                    ),

                    if (i < macros.length - 1)
                      const SizedBox(height: 14),
                  ],
                ],
              );

              final largeText =
                  MediaQuery.textScalerOf(context)
                      .scale(14) >
                      18;

              if (constraints.maxWidth < 320 ||
                  largeText) {
                return Column(
                  children: [
                    chart,
                    const SizedBox(height: 20),
                    legend,
                  ],
                );
              }

              return Row(
                children: [
                  chart,
                  const SizedBox(width: 20),
                  Expanded(child: legend),
                ],
              );
            },
          ),

          const SizedBox(height: 18),

          Divider(
            height: 1,
            color: context.nutriBorder,
          ),

          const SizedBox(height: 12),

          Text(
            _localized(
              context,
              en: 'Chart shows estimated energy distribution '
                  'from protein, carbohydrates and fat.',
              ar: 'يوضح الرسم التوزيع التقديري للطاقة '
                  'الناتجة عن البروتين والكربوهيدرات والدهون.',
            ),
            style: _secondaryStyle(context, size: 11),
          ),

          const SizedBox(height: 10),

          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(
                Icons.info_outline_rounded,
                size: 16,
                color: context.nutriTextSecondary,
              ),

              const SizedBox(width: 7),

              Expanded(
                child: Text(
                  _localized(
                    context,
                    en: 'Estimated nutrition values, '
                        'not personalized nutrition targets.',
                    ar: 'القيم الغذائية تقديرية '
                        'وليست أهدافًا غذائية شخصية.',
                  ),
                  style: _secondaryStyle(
                    context,
                    size: 11,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _NutritionMacroRow extends StatelessWidget {
  final _MacroValue macro;
  final String amount;
  final double ratio;

  const _NutritionMacroRow({
    required this.macro,
    required this.amount,
    required this.ratio,
  });

  @override
  Widget build(BuildContext context) {
    final percent = _numberFormat(context).format(
      (ratio * 100).round(),
    );

    return Column(
      children: [
        Row(
          children: [
            Container(
              width: 8,
              height: 8,
              decoration: BoxDecoration(
                color: macro.color,
                shape: BoxShape.circle,
              ),
            ),

            const SizedBox(width: 7),

            Expanded(
              child: Text(
                macro.label,
                style: _secondaryStyle(context),
              ),
            ),

            const SizedBox(width: 4),

            Flexible(
              child: Text(
                '$amount ${_gramUnit(context)}',
                textAlign: TextAlign.end,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: context.nutriTextPrimary,
                ),
              ),
            ),
          ],
        ),

        const SizedBox(height: 7),

        ClipRRect(
          borderRadius: BorderRadius.circular(10),
          child: LinearProgressIndicator(
            value: ratio,
            minHeight: 5,
            color: macro.color,
            backgroundColor: context.nutriBorder,
            semanticsLabel: macro.label,
            semanticsValue: '$percent%',
          ),
        ),
      ],
    );
  }
}

class _NutritionRingPainter extends CustomPainter {
  final List<double> ratios;
  final Color trackColor;

  const _NutritionRingPainter({
    required this.ratios,
    required this.trackColor,
  });

  @override
  void paint(Canvas canvas, Size size) {
    const strokeWidth = 10.0;

    final radius =
        math.min(size.width, size.height) / 2 -
            strokeWidth / 2;

    if (radius <= 0) {
      return;
    }

    final center = Offset(
      size.width / 2,
      size.height / 2,
    );

    final rect = Rect.fromCircle(
      center: center,
      radius: radius,
    );

    final trackPaint = Paint()
      ..color = trackColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth;

    canvas.drawCircle(
      center,
      radius,
      trackPaint,
    );

    const colors = [
      _kProteinColor,
      _kCarbsColor,
      _kFatColor,
    ];

    var startAngle = -math.pi / 2;

    for (var i = 0; i < ratios.length; i++) {
      final ratio = ratios[i];

      if (!ratio.isFinite || ratio <= 0) {
        continue;
      }

      final sweep = ratio * math.pi * 2;

      final gap = math.min(
        0.06,
        sweep * 0.25,
      );

      final paint = Paint()
        ..color = colors[i]
        ..style = PaintingStyle.stroke
        ..strokeWidth = strokeWidth
        ..strokeCap = StrokeCap.butt;

      canvas.drawArc(
        rect,
        startAngle + gap / 2,
        sweep - gap,
        false,
        paint,
      );

      startAngle += sweep;
    }
  }

  @override
  bool shouldRepaint(
      covariant _NutritionRingPainter oldDelegate,
      ) {
    if (oldDelegate.trackColor != trackColor ||
        oldDelegate.ratios.length != ratios.length) {
      return true;
    }

    for (var i = 0; i < ratios.length; i++) {
      if (oldDelegate.ratios[i] != ratios[i]) {
        return true;
      }
    }

    return false;
  }
}
class _PlannedMealTile extends StatefulWidget {
  final PlannedMeal meal;
  final String slot;
  final String emoji;
  final bool isSwapping;
  final bool showSwap;
  final VoidCallback? onSwap;

  const _PlannedMealTile({
    super.key,
    required this.meal,
    required this.slot,
    required this.emoji,
    required this.isSwapping,
    required this.showSwap,
    required this.onSwap,
  });

  @override
  State<_PlannedMealTile> createState() =>
      _PlannedMealTileState();
}

class _PlannedMealTileState
    extends State<_PlannedMealTile> {
  bool _expanded = false;

  @override
  void didUpdateWidget(
      covariant _PlannedMealTile oldWidget,
      ) {
    super.didUpdateWidget(oldWidget);

    if (!identical(oldWidget.meal, widget.meal)) {
      _expanded = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final format = _numberFormat(context);
    final meal = widget.meal;

    final borderColor = widget.isSwapping
        ? AppColors.aiPurple
        : _expanded
        ? context.nutriPrimary.withValues(alpha: 0.45)
        : context.nutriBorder;

    return AnimatedContainer(
      duration: _motion(context, 180),
      curve: Curves.easeOut,
      padding: const EdgeInsets.all(14),
      decoration: _cardDecoration(
        context,
        borderColor: borderColor,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ExcludeSemantics(
                child: Container(
                  width: 48,
                  height: 48,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: context.nutriPrimary.withValues(
                      alpha: 0.10,
                    ),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Text(
                    widget.emoji,
                    style: const TextStyle(fontSize: 25),
                  ),
                ),
              ),

              const SizedBox(width: 12),

              Expanded(
                child: Column(
                  crossAxisAlignment:
                  CrossAxisAlignment.start,
                  children: [
                    Semantics(
                      header: true,
                      child: Text(
                        widget.slot,
                        style: _headingStyle(
                          context,
                          size: 15,
                        ),
                      ),
                    ),

                    const SizedBox(height: 4),

                    Text(
                      _localized(
                        context,
                        en: '${format.format(meal.foodCount)} '
                            '${meal.foodCount == 1 ? 'food' : 'foods'}',
                        ar: 'عدد الأطعمة: '
                            '${format.format(meal.foodCount)}',
                      ),
                      style: _secondaryStyle(context),
                    ),
                  ],
                ),
              ),

              const SizedBox(width: 8),

              Flexible(
                child: Text(
                  l10n.calorieAmount(meal.calories),
                  textAlign: TextAlign.end,
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                    color: context.nutriPrimary,
                  ),
                ),
              ),
            ],
          ),

          const SizedBox(height: 12),

          Text(
            meal.foods.map((food) => food.name).join(
              _isArabic(context) ? '، ' : ', ',
            ),
            style: TextStyle(
              fontSize: 13,
              height: 1.5,
              fontWeight: FontWeight.w500,
              color: context.nutriTextPrimary,
            ),
          ),

          const SizedBox(height: 14),

          _MealMacros(meal: meal),

          const SizedBox(height: 12),

          if (widget.showSwap) ...[
            _buildSwapButton(context),

            if (widget.isSwapping) ...[
              const SizedBox(height: 8),

              ClipRRect(
                borderRadius: BorderRadius.circular(4),
                child: const LinearProgressIndicator(
                  minHeight: 3,
                  color: AppColors.aiPurple,
                ),
              ),
            ],
          ],

          Align(
            alignment: AlignmentDirectional.centerEnd,
            child: TextButton.icon(
              onPressed: () {
                setState(() {
                  _expanded = !_expanded;
                });
              },
              icon: AnimatedRotation(
                turns: _expanded ? 0.5 : 0,
                duration: _motion(context, 180),
                child: const Icon(
                  Icons.keyboard_arrow_down_rounded,
                  size: 20,
                ),
              ),
              label: Text(
                _expanded
                    ? _localized(
                  context,
                  en: 'Hide details',
                  ar: 'إخفاء التفاصيل',
                )
                    : _localized(
                  context,
                  en: 'View details',
                  ar: 'عرض التفاصيل',
                ),
              ),
              style: TextButton.styleFrom(
                foregroundColor: context.nutriPrimary,
                minimumSize: const Size(0, 44),
                textStyle: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ),

          AnimatedSize(
            duration: _motion(context, 220),
            curve: Curves.easeInOut,
            alignment: Alignment.topCenter,
            child: !_expanded
                ? const SizedBox.shrink()
                : Column(
              crossAxisAlignment:
              CrossAxisAlignment.start,
              children: [
                Divider(
                  color: context.nutriBorder,
                ),

                const SizedBox(height: 6),

                Text(
                  _localized(
                    context,
                    en: 'Meal Components',
                    ar: 'مكونات الوجبة',
                  ),
                  style: _headingStyle(
                    context,
                    size: 13,
                  ),
                ),

                const SizedBox(height: 8),

                for (
                var i = 0;
                i < meal.foods.length;
                i++
                ) ...[
                  _PlannedFoodRow(
                    food: meal.foods[i],
                  ),

                  if (i < meal.foods.length - 1)
                    Divider(
                      height: 16,
                      color: context.nutriBorder,
                    ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSwapButton(BuildContext context) {
    final label = widget.isSwapping
        ? _localized(
      context,
      en: 'Replacing meal...',
      ar: 'جارٍ استبدال الوجبة...',
    )
        : _localized(
      context,
      en: 'Swap this meal',
      ar: 'استبدال هذه الوجبة',
    );

    return Semantics(
      liveRegion: widget.isSwapping,
      child: SizedBox(
        width: double.infinity,
        child: OutlinedButton.icon(
          key: const ValueKey('swap_planned_meal'),
          onPressed: widget.isSwapping
              ? null
              : widget.onSwap,
          icon: widget.isSwapping
              ? _smallLoader(size: 17)
              : const Icon(
            Icons.swap_horiz_rounded,
            size: 20,
          ),
          label: Text(
            label,
            textAlign: TextAlign.center,
          ),
          style: OutlinedButton.styleFrom(
            minimumSize: const Size(0, 46),
            padding: const EdgeInsets.symmetric(
              horizontal: 12,
              vertical: 10,
            ),
            foregroundColor: AppColors.aiPurple,
            disabledForegroundColor: widget.isSwapping
                ? AppColors.aiPurple
                : context.nutriTextSecondary,
            side: BorderSide(
              color: widget.isSwapping
                  ? AppColors.aiPurple
                  : widget.onSwap != null
                  ? AppColors.aiPurple.withValues(
                alpha: 0.5,
              )
                  : context.nutriBorder,
            ),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
            textStyle: const TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      ),
    );
  }
}

// ==========================================================
// Responsive meal macronutrients.
// ==========================================================

class _MealMacros extends StatelessWidget {
  final PlannedMeal meal;

  const _MealMacros({
    required this.meal,
  });

  @override
  Widget build(BuildContext context) {
    final format = _macroFormat(context);

    final macros = _nutritionMacros(
      context,
      protein: meal.proteinGrams,
      carbs: meal.carbsGrams,
      fat: meal.fatGrams,
    );

    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;

        final largeText =
            MediaQuery.textScalerOf(context).scale(14) >
                18;

        final columns = width < 180
            ? 1
            : width < 280 || largeText
            ? 2
            : 3;

        final itemWidth = math.max(
          0.0,
          (width - (columns - 1) * 8) / columns,
        );

        return Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final macro in macros)
              SizedBox(
                width: itemWidth,
                child: _MealMacroChip(
                  label: macro.label,
                  amount: format.format(macro.grams),
                  color: macro.color,
                ),
              ),
          ],
        );
      },
    );
  }
}

class _MealMacroChip extends StatelessWidget {
  final String label;
  final String amount;
  final Color color;

  const _MealMacroChip({
    required this.label,
    required this.amount,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: 8,
        vertical: 10,
      ),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: _secondaryStyle(
              context,
              size: 11,
            ),
          ),

          const SizedBox(height: 5),

          Text(
            '$amount ${_gramUnit(context)}',
            style: _headingStyle(
              context,
              size: 14,
            ),
          ),

          const SizedBox(height: 6),

          Container(
            width: 18,
            height: 3,
            decoration: BoxDecoration(
              color: color,
              borderRadius: BorderRadius.circular(4),
            ),
          ),
        ],
      ),
    );
  }
}

// ==========================================================
// Food components.
// ==========================================================

class _PlannedFoodRow extends StatelessWidget {
  final PlannedFood food;

  const _PlannedFoodRow({
    required this.food,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final format = _macroFormat(context);
    final unit = _gramUnit(context);

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 34,
            height: 34,
            decoration: BoxDecoration(
              color: context.nutriPrimary.withValues(
                alpha: 0.08,
              ),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(
              Icons.restaurant_rounded,
              size: 17,
              color: context.nutriPrimary,
            ),
          ),

          const SizedBox(width: 10),

          Expanded(
            child: Column(
              crossAxisAlignment:
              CrossAxisAlignment.start,
              children: [
                Text(
                  food.name,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: context.nutriTextPrimary,
                  ),
                ),

                const SizedBox(height: 4),

                Text(
                  '${format.format(food.grams)} $unit',
                  style: _secondaryStyle(context),
                ),

                const SizedBox(height: 5),

                Wrap(
                  spacing: 8,
                  runSpacing: 4,
                  children: [
                    _foodMacro(
                      context,
                      '${_localized(
                        context,
                        en: 'P',
                        ar: 'بروتين',
                      )} '
                          '${format.format(food.proteinGrams)} $unit',
                    ),

                    _foodMacro(
                      context,
                      '${_localized(
                        context,
                        en: 'C',
                        ar: 'كارب',
                      )} '
                          '${format.format(food.carbsGrams)} $unit',
                    ),

                    _foodMacro(
                      context,
                      '${_localized(
                        context,
                        en: 'F',
                        ar: 'دهون',
                      )} '
                          '${format.format(food.fatGrams)} $unit',
                    ),
                  ],
                ),
              ],
            ),
          ),

          const SizedBox(width: 8),

          Flexible(
            child: Text(
              l10n.calorieAmount(food.calories),
              textAlign: TextAlign.end,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: context.nutriTextPrimary,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _foodMacro(
      BuildContext context,
      String label,
      ) {
    return Text(
      label,
      style: _secondaryStyle(
        context,
        size: 10,
      ),
    );
  }
}

// ==========================================================
// Persistent operation error.
// ==========================================================

class _PlanError extends StatelessWidget {
  final String message;
  final String? retryLabel;
  final VoidCallback? onRetry;

  const _PlanError({
    required this.message,
    this.retryLabel,
    this.onRetry,
  });

  @override
  Widget build(BuildContext context) {
    return Semantics(
      liveRegion: true,
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: AppColors.error.withValues(alpha: 0.08),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: AppColors.error.withValues(alpha: 0.3),
          ),
        ),
        child: Column(
          crossAxisAlignment:
          CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment:
              CrossAxisAlignment.start,
              children: [
                const Icon(
                  Icons.error_outline_rounded,
                  size: 20,
                  color: AppColors.error,
                ),

                const SizedBox(width: 8),

                Expanded(
                  child: Text(
                    message,
                    style: TextStyle(
                      fontSize: 13,
                      height: 1.4,
                      color: context.nutriTextPrimary,
                    ),
                  ),
                ),
              ],
            ),

            if (onRetry != null &&
                retryLabel != null) ...[
              const SizedBox(height: 6),

              TextButton.icon(
                onPressed: onRetry,
                icon: const Icon(
                  Icons.refresh_rounded,
                  size: 18,
                ),
                label: Text(retryLabel!),
                style: TextButton.styleFrom(
                  foregroundColor: AppColors.aiPurple,
                  minimumSize: const Size(0, 44),
                  textStyle: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
