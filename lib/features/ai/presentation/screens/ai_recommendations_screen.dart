
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:intl/intl.dart' show NumberFormat;

import 'package:nutrivision/core/constants/app_colors.dart';
import 'package:nutrivision/core/di/injection_container.dart';
import 'package:nutrivision/core/routes/app_routes.dart';
import 'package:nutrivision/core/theme/app_theme_colors.dart';
import 'package:nutrivision/core/widgets/app_back_button.dart';

import 'package:nutrivision/features/ai/domain/failures/nutri_ai_failure.dart';
import 'package:nutrivision/features/ai/presentation/cubit/nutri_ai_cubit.dart';
import 'package:nutrivision/features/ai/presentation/cubit/nutri_ai_state.dart';

import 'package:nutrivision/features/meal_tracking/domain/entities/meal_entity.dart';

import 'package:nutrivision/features/recommendations/domain/entities/recipe_entity.dart';
import 'package:nutrivision/features/recommendations/presentation/localization/recipe_localization.dart';

import 'package:nutrivision/l10n/app_localizations.dart';

// ============================================================
// Nutrition goal configuration.
// ============================================================

const List<String> _kGoalPrompts = [
  'Healthy high-protein meal ideas',
  'Healthy low-calorie meal ideas (300 to 400 kcal each)',
  'Muscle gain meal ideas: high protein with enough calories to build muscle',
];

const String _kRecommendationsPrompt =
    'Healthy high-protein meal ideas';

// ============================================================
// Recommendation presentation model.
// ============================================================

class RecommendedMeal {
  final String name;
  final String emoji;
  final int minutes;
  final int kcal;
  final int protein;
  final int? carbs;
  final int? fat;

  const RecommendedMeal({
    required this.name,
    required this.emoji,
    required this.minutes,
    required this.kcal,
    required this.protein,
    this.carbs,
    this.fat,
  });
}

// ============================================================
// Recommendations screen.
// ============================================================

class AiRecommendationsScreen extends StatelessWidget {
  const AiRecommendationsScreen({
    super.key,
  });

  @override
  Widget build(BuildContext context) {
    return BlocProvider<NutriAiCubit>(
      create: (_) => sl<NutriAiCubit>()
        ..loadRecommendations(
          _kRecommendationsPrompt,
        ),
      child: const _RecommendationsView(),
    );
  }
}

class _RecommendationsView extends StatefulWidget {
  const _RecommendationsView();

  @override
  State<_RecommendationsView> createState() =>
      _RecommendationsViewState();
}

class _RecommendationsViewState
    extends State<_RecommendationsView> {
  int _selected = 0;

  int _shown = 0;

  int? _failedGoal;

  bool _isOpeningRecipe = false;

  bool _sessionInvalidated = false;

  int _interactionRevision = 0;

  ScaffoldFeatureController<
      SnackBar,
      SnackBarClosedReason>? _activeSnackBar;

  // ==========================================================
  // Interaction and session protection.
  // ==========================================================

  bool get _canInteract {
    if (!mounted ||
        _isOpeningRecipe ||
        _sessionInvalidated ||
        ModalRoute.of(context)?.isCurrent != true) {
      return false;
    }

    final cubit = context.read<NutriAiCubit>();

    return !cubit.isClosed &&
        !cubit.state.isSessionInvalid;
  }

  bool _isArabic(BuildContext context) {
    return Localizations.localeOf(context)
        .languageCode ==
        'ar';
  }

  bool _containsRecipe(
      NutriAiState state,
      RecipeEntity recipe,
      ) {
    return !state.isSessionInvalid &&
        state.recommendations.any(
              (item) =>
          item.id == recipe.id &&
              identical(item, recipe),
        );
  }

  // ==========================================================
  // Reject stale asynchronous UI results.
  // ==========================================================

  bool _isCurrentInteraction(
      NutriAiCubit cubit,
      int revision,
      ) {
    return _canInteract &&
        !cubit.isClosed &&
        !cubit.state.isSessionInvalid &&
        revision == _interactionRevision &&
        identical(
          context.read<NutriAiCubit>(),
          cubit,
        );
  }

  // ==========================================================
  // SnackBar lifecycle protection.
  //
  // Track notifications created by this screen rather than
  // clearing unrelated notifications globally.
  // ==========================================================

  void _dismissOwnedSnackBar() {
    final notification = _activeSnackBar;

    _activeSnackBar = null;

    notification?.close();
  }

  void _showOwnedSnackBar(
      SnackBar snackBar,
      ) {
    if (!_canInteract) {
      return;
    }

    _dismissOwnedSnackBar();

    final notification =
    ScaffoldMessenger.of(context)
        .showSnackBar(snackBar);

    _activeSnackBar = notification;

    unawaited(
      notification.closed.then<void>((_) {
        if (identical(
          _activeSnackBar,
          notification,
        )) {
          _activeSnackBar = null;
        }
      }),
    );
  }

  // ==========================================================
  // Permanently invalidate local screen state.
  // ==========================================================

  void _invalidateLocalSession() {
    if (!mounted ||
        _sessionInvalidated) {
      return;
    }

    _interactionRevision++;

    _dismissOwnedSnackBar();

    FocusScope.of(context).unfocus();

    setState(() {
      _sessionInvalidated = true;

      _selected = 0;

      _shown = 0;

      _failedGoal = null;

      _isOpeningRecipe = false;
    });
  }

  // ==========================================================
  // Nutrition goal selection.
  // ==========================================================

  Future<void> _requestGoal(
      int index, {
        bool force = false,
      }) async {
    if (!_canInteract ||
        index < 0 ||
        index >= _kGoalPrompts.length) {
      return;
    }

    final cubit = context.read<NutriAiCubit>();

    if (cubit.isClosed ||
        cubit.state.isSessionInvalid ||
        cubit.state.isBusy) {
      return;
    }

    if (!force &&
        index == _selected &&
        !cubit.state.isFailure &&
        cubit.state.hasRecommendations) {
      return;
    }

    final revision = ++_interactionRevision;

    _dismissOwnedSnackBar();

    setState(() {
      _selected = index;

      _failedGoal = null;
    });

    await cubit.loadRecommendations(
      _kGoalPrompts[index],
    );

    if (!_isCurrentInteraction(
      cubit,
      revision,
    )) {
      return;
    }

    // State acceptance remains authoritative.
  }

  void _selectGoal(int index) {
    unawaited(
      _requestGoal(index),
    );
  }

  // ==========================================================
  // Retry only a retryable recommendation failure.
  // ==========================================================

  void _retryRecommendations() {
    if (!_canInteract) {
      return;
    }

    final cubit = context.read<NutriAiCubit>();

    final state = cubit.state;

    if (cubit.isClosed ||
        state.isSessionInvalid ||
        state.isBusy) {
      return;
    }

    final failure = state.failure;

    if (failure != null &&
        (failure.operation !=
            NutriAiOperation.loadRecommendations ||
            !failure.isRetryable)) {
      return;
    }

    unawaited(
      _requestGoal(
        _failedGoal ?? _selected,
        force: true,
      ),
    );
  }

  // ==========================================================
  // Recipe presentation mapping.
  // ==========================================================

  static int _minutes(String label) {
    final match =
    RegExp(r'\d+').firstMatch(label);

    return int.tryParse(
      match?.group(0) ?? '',
    ) ??
        0;
  }

  RecommendedMeal _toMeal(
      AppLocalizations l10n,
      RecipeEntity recipe,
      ) {
    return RecommendedMeal(
      name: RecipeLocalization.title(
        l10n,
        recipe.id,
        recipe.title,
      ),

      emoji: recipe.emoji,

      minutes: _minutes(
        recipe.prepTimeLabel,
      ),

      kcal: recipe.calories,

      protein: recipe.proteinGrams,

      carbs: recipe.carbsGrams,

      fat: recipe.fatGrams,
    );
  }

  // ==========================================================
  // Open the exact currently accepted recipe.
  // ==========================================================

  Future<void> _openRecipe(
      RecipeEntity recipe,
      ) async {
    if (!_canInteract) {
      return;
    }

    final cubit = context.read<NutriAiCubit>();

    if (cubit.isClosed ||
        cubit.state.isSessionInvalid ||
        cubit.state.isBusy ||
        recipe.id.trim().isEmpty ||
        !_containsRecipe(
          cubit.state,
          recipe,
        )) {
      return;
    }

    _interactionRevision++;

    _dismissOwnedSnackBar();

    setState(() {
      _isOpeningRecipe = true;
    });

    try {
      FocusScope.of(context).unfocus();

      // Verify the selected recipe again immediately
      // before navigating.

      if (!mounted ||
          _sessionInvalidated ||
          cubit.isClosed ||
          cubit.state.isSessionInvalid ||
          cubit.state.isBusy ||
          ModalRoute.of(context)?.isCurrent != true ||
          !_containsRecipe(
            cubit.state,
            recipe,
          )) {
        return;
      }

      await Navigator.of(context).pushNamed<void>(
        AppRoutes.recipeDetails,

        arguments: RecipeDetailsArgs(
          recipeId: recipe.id,
          initialRecipe: recipe,
        ),
      );
    } finally {
      if (mounted) {
        if (cubit.isClosed ||
            cubit.state.isSessionInvalid) {
          _invalidateLocalSession();
        }

        if (!_sessionInvalidated) {
          setState(() {
            _isOpeningRecipe = false;
          });
        }
      }
    }
  }

  // ==========================================================
  // Retry planned recipe synchronization.
  // ==========================================================

  Future<void> _retryPlannedRecipeStatus() async {
    if (!_canInteract) {
      return;
    }

    final cubit = context.read<NutriAiCubit>();

    final state = cubit.state;

    if (cubit.isClosed ||
        state.isSessionInvalid ||
        state.isBusy ||
        !state.isPlannedRecipesStatusUnknown) {
      return;
    }

    final failure =
        state.recommendationOperationFailure;

    if (failure != null &&
        failure.operation ==
            NutriAiOperation.syncPlannedRecipes &&
        !failure.isRetryable) {
      return;
    }

    _interactionRevision++;

    _dismissOwnedSnackBar();

    await cubit.refreshPlannedRecipeStatus();
  }

  // ==========================================================
  // Add recommendation to meal plan.
  // ==========================================================

  Future<void> _addToMealPlan(
      RecipeEntity recipe,
      ) async {
    if (!_canInteract) {
      return;
    }

    final cubit = context.read<NutriAiCubit>();

    if (cubit.isClosed ||
        cubit.state.isSessionInvalid ||
        !cubit.state.canAddRecipe(recipe.id) ||
        !_containsRecipe(
          cubit.state,
          recipe,
        )) {
      return;
    }

    final revision = ++_interactionRevision;

    _dismissOwnedSnackBar();

    final meal =
    await cubit.addRecommendationToMealPlan(
      recipe,
    );
    if (!mounted) {
      return;
    }

    // Never display notifications from outdated sessions,
    // routes or interactions.

    if (!_isCurrentInteraction(
      cubit,
      revision,
    )) {
      return;
    }

    final state = cubit.state;

    if (!_containsRecipe(
      state,
      recipe,
    )) {
      return;
    }

    final l10n = AppLocalizations.of(context);

    if (meal == null) {
      final failure =
          state.recommendationOperationFailure;

      if (failure?.invalidatesSession ?? false) {
        return;
      }

      final isArabic = _isArabic(context);

      final String message;

      // Do not report a definite failure when the
      // remote persistence outcome remains uncertain.

      if (state.isPlannedRecipesStatusUnknown ||
          state.isCheckingPlannedRecipes ||
          failure?.type ==
              NutriAiFailureType.persistence ||
          failure?.type ==
              NutriAiFailureType.timeout) {
        message = isArabic
            ? 'تعذر تأكيد إضافة الوصفة. '
            'تحقق من حالة الخطة قبل المحاولة مرة أخرى.'
            : 'Could not confirm adding the recipe. '
            'Check the meal plan status before retrying.';
      } else {
        message = _localizedFailure(
          context,
          failure,
          fallback: l10n.failedToAddMealToPlan,
        );
      }

      // Do not provide a direct write retry.
      // The authoritative planned recipe status must
      // determine whether another add is allowed.

      _showOwnedSnackBar(
        SnackBar(
          content: Text(message),
          behavior: SnackBarBehavior.floating,
        ),
      );

      return;
    }

    // The write returned successfully, but reactive
    // status may still be waiting for confirmation.

    if (state.isRecipeAdded(recipe.id)) {
      _showAddedSnackBar(
        l10n,
        meal,
      );

      return;
    }

    _showOwnedSnackBar(
      SnackBar(
        content: Text(
          _isArabic(context)
              ? 'تم إرسال طلب الإضافة. '
              'جارٍ التحقق من حالة الخطة.'
              : 'Recipe add request completed. '
              'Check the meal plan status for confirmation.',
        ),

        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  // ==========================================================
  // Confirmed add notification.
  // ==========================================================

  void _showAddedSnackBar(
      AppLocalizations l10n,
      MealEntity meal,
      ) {
    if (!_canInteract) {
      return;
    }

    _showOwnedSnackBar(
      SnackBar(
        content: Text(
          l10n.mealAddedToPlan(
            meal.name,
          ),
        ),

        behavior: SnackBarBehavior.floating,

        action: SnackBarAction(
          label: MaterialLocalizations.of(
            context,
          ).closeButtonLabel,

          onPressed: () {
            if (!_canInteract) {
              return;
            }

            _dismissOwnedSnackBar();
          },
        ),
      ),
    );
  }

  // ==========================================================
  // Smart recommendation replacement.
  // ==========================================================

  Future<void> _swapRecommendation(
      RecipeEntity recipe,
      ) async {
    if (!_canInteract) {
      return;
    }

    final cubit = context.read<NutriAiCubit>();

    if (cubit.isClosed ||
        cubit.state.isSessionInvalid ||
        !cubit.supportsRecommendationSwap ||
        !cubit.state.canSwapRecipe(recipe.id) ||
        !_containsRecipe(
          cubit.state,
          recipe,
        )) {
      return;
    }

    final revision = ++_interactionRevision;

    _dismissOwnedSnackBar();

    final replacement =
    await cubit.swapRecommendation(
      recipe.id,
    );
    if (!mounted) {
      return;
    }

    if (!_isCurrentInteraction(
      cubit,
      revision,
    )) {
      return;
    }

    final state = cubit.state;

    final isArabic = _isArabic(context);

    if (replacement == null) {
      final failure =
          state.recommendationOperationFailure;

      if (failure?.invalidatesSession ?? false) {
        return;
      }

      // Ignore a failure belonging to a recipe
      // that is no longer accepted.

      if (!_containsRecipe(
        state,
        recipe,
      )) {
        return;
      }

      final canRetry =
          failure != null &&
              failure.operation ==
                  NutriAiOperation.swapRecommendation &&
              failure.isRetryable &&
              state.canSwapRecipe(recipe.id);

      _showOwnedSnackBar(
        SnackBar(
          content: Text(
            _localizedFailure(
              context,
              failure,
              fallback: isArabic
                  ? 'تعذر استبدال الوصفة. '
                  'حاول مرة أخرى.'
                  : 'Could not swap recipe. '
                  'Please try again.',
            ),
          ),

          behavior: SnackBarBehavior.floating,

          action: canRetry
              ? SnackBarAction(
            label: AppLocalizations.of(
              context,
            ).retry,

            onPressed: () {
              if (!_isCurrentInteraction(
                cubit,
                revision,
              ) ||
                  !cubit.state.canSwapRecipe(
                    recipe.id,
                  ) ||
                  !_containsRecipe(
                    cubit.state,
                    recipe,
                  ) ||
                  cubit.state
                      .recommendationOperationFailure !=
                      failure) {
                return;
              }

              unawaited(
                _swapRecommendation(recipe),
              );
            },
          )
              : null,
        ),
      );

      return;
    }

    // A successful replacement must still belong to
    // the current visible recommendations.

    if (!_containsRecipe(
      state,
      replacement,
    )) {
      return;
    }

    _showOwnedSnackBar(
      SnackBar(
        content: Text(
          isArabic
              ? 'تم استبدال الوصفة بنجاح.'
              : 'Recipe replaced successfully.',
        ),

        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  // ==========================================================
  // Typed failure localization.
  //
  // Never classify failures by comparing display strings.
  // ==========================================================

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
        return 'تحقق من اتصال الإنترنت '
            'وحاول مرة أخرى.';

      case NutriAiFailureType.timeout:
        if (failure.operation ==
            NutriAiOperation.addRecommendation) {
          return 'تعذر تأكيد إضافة الوصفة. '
              'تحقق من حالة الخطة أولًا.';
        }

        if (failure.operation ==
            NutriAiOperation.syncPlannedRecipes) {
          return 'انتهت مهلة التحقق من حالة الخطة. '
              'أعد التحقق.';
        }

        return 'انتهت مهلة الطلب. '
            'حاول مرة أخرى.';

      case NutriAiFailureType.invalidInput:
        return 'الطلب غير صالح. '
            'تحقق من المدخلات.';

      case NutriAiFailureType.invalidResponse:
        return 'تعذر الحصول على اقتراح صالح. '
            'حاول مرة أخرى.';

      case NutriAiFailureType.noAlternatives:
        if (failure.operation ==
            NutriAiOperation.swapRecommendation) {
          return 'لا توجد وصفة بديلة متاحة '
              'لهذا الهدف الغذائي.';
        }

        return 'لا توجد وصفات مناسبة '
            'لهذا الهدف الغذائي.';

      case NutriAiFailureType.unsupportedOperation:
        return 'هذه العملية غير متاحة حاليًا.';

      case NutriAiFailureType.persistence:
        if (failure.operation ==
            NutriAiOperation.addRecommendation) {
          return 'تعذر تأكيد إضافة الوصفة. '
              'تحقق من حالة الخطة أولًا.';
        }

        if (failure.operation ==
            NutriAiOperation.syncPlannedRecipes) {
          return 'تعذر تأكيد حالة الوصفات '
              'المضافة إلى الخطة.';
        }

        return 'تعذر تأكيد حفظ التغييرات.';

      case NutriAiFailureType.unknown:
        switch (failure.operation) {
          case NutriAiOperation.loadRecommendations:
            return 'تعذر تحميل الاقتراحات. '
                'حاول مرة أخرى.';

          case NutriAiOperation.swapRecommendation:
            return 'تعذر استبدال الوصفة. '
                'حاول مرة أخرى.';

          case NutriAiOperation.addRecommendation:
            return 'تعذر تأكيد إضافة الوصفة. '
                'تحقق من حالة الخطة أولًا.';

          case NutriAiOperation.syncPlannedRecipes:
            return 'تعذر التحقق من حالة الخطة.';

          default:
            return fallback;
        }
    }
  }

  // ==========================================================
  // Track the successfully displayed nutrition goal.
  // ==========================================================

  void _onStateChanged(
      NutriAiState previous,
      NutriAiState current,
      ) {
    if (!mounted) {
      return;
    }

    // Session invalidation takes precedence over
    // every other state transition.

    if (current.isSessionInvalid) {
      _invalidateLocalSession();

      return;
    }

    if (_sessionInvalidated) {
      return;
    }

    if (previous.status == current.status) {
      return;
    }

    if (current.isSuccess) {
      setState(() {
        _shown = _selected;

        _failedGoal = null;
      });

      return;
    }

    if (current.isFailure) {
      setState(() {
        _failedGoal = _selected;

        // Preserve the nutrition goal belonging
        // to the accepted recipes.

        if (current.hasRecommendations) {
          _selected = _shown;
        }
      });
    }
  }

  // ==========================================================
  // Loading state.
  // ==========================================================

  Widget _buildLoading() {
    return const Padding(
      padding: EdgeInsets.symmetric(
        vertical: 32,
      ),

      child: Center(
        child: CircularProgressIndicator(
          color: AppColors.aiPurple,
        ),
      ),
    );
  }

  // ==========================================================
  // Empty recommendation state.
  // ==========================================================

  Widget _buildEmpty(
      BuildContext context,
      AppLocalizations l10n, {
        required bool enabled,
      }) {
    final isArabic = _isArabic(context);

    return _RecommendationStatusCard(
      icon: Icons.restaurant_menu_rounded,

      title: isArabic
          ? 'لا توجد اقتراحات حاليًا'
          : 'No recommendations yet',

      message: isArabic
          ? 'حاول مرة أخرى أو اختر هدفًا غذائيًا مختلفًا.'
          : 'Try again or choose a different nutrition goal.',

      actionLabel: l10n.retry,

      onAction: enabled
          ? _retryRecommendations
          : null,
    );
  }

  // ==========================================================
  // General recommendation failure.
  // ==========================================================

  Widget _buildError(
      BuildContext context,
      NutriAiState state,
      AppLocalizations l10n, {
        required bool enabled,
      }) {
    final failure = state.failure;

    final canRetry =
        enabled &&
            !state.isSessionInvalid &&
            (failure == null ||
                (failure.operation ==
                    NutriAiOperation.loadRecommendations &&
                    failure.isRetryable));

    return _RecommendationStatusCard(
      icon: Icons.error_outline_rounded,

      title: _isArabic(context)
          ? 'تعذر تحميل الاقتراحات'
          : 'Unable to load recommendations',

      message: _localizedFailure(
        context,
        failure,
        fallback: _isArabic(context)
            ? 'تعذر تحميل الاقتراحات. '
            'حاول مرة أخرى.'
            : state.errorMessage ??
            l10n.somethingWentWrong,
      ),

      actionLabel: l10n.retry,

      onAction: canRetry
          ? _retryRecommendations
          : null,

      isError: true,
    );
  }

  // ==========================================================
  // Operation-specific failure presentation.
  // ==========================================================

  Widget _buildOperationFailure(
      BuildContext context,
      NutriAiFailure failure,
      ) {
    final isArabic = _isArabic(context);

    final l10n = AppLocalizations.of(context);

    final String title;

    switch (failure.operation) {
      case NutriAiOperation.addRecommendation:
        title = isArabic
            ? 'تعذر تأكيد الإضافة'
            : 'Recipe add not confirmed';

      case NutriAiOperation.swapRecommendation:
        title = isArabic
            ? 'تعذر استبدال الوصفة'
            : 'Recipe replacement failed';

      case NutriAiOperation.syncPlannedRecipes:
        title = isArabic
            ? 'حالة الخطة غير مؤكدة'
            : 'Meal plan status unavailable';

      default:
        title = isArabic
            ? 'تعذر إكمال العملية'
            : 'Unable to complete operation';
    }

    return _RecommendationStatusCard(
      icon: Icons.info_outline_rounded,

      title: title,

      message: _localizedFailure(
        context,
        failure,
        fallback: l10n.somethingWentWrong,
      ),

      actionLabel: l10n.retry,

      // Recipe actions remain attached to their exact
      // recipe cards. Never retry an ambiguous target.

      onAction: null,

      isError: true,
    );
  }

  // ==========================================================
  // Invalid authentication session presentation.
  // ==========================================================

  Widget _buildInvalidSession(
      BuildContext context,
      NutriAiState state,
      ) {
    final isArabic = _isArabic(context);

    final authenticationRequired =
        state.failure?.type ==
            NutriAiFailureType.authenticationRequired ||
            state.recommendationOperationFailure?.type ==
                NutriAiFailureType.authenticationRequired ||
            state.planOperationFailure?.type ==
                NutriAiFailureType.authenticationRequired;

    return _RecommendationStatusCard(
      icon: Icons.lock_outline_rounded,

      title: authenticationRequired
          ? isArabic
          ? 'تسجيل الدخول مطلوب'
          : 'Sign in required'
          : isArabic
          ? 'الجلسة غير صالحة'
          : 'Session unavailable',

      message: authenticationRequired
          ? isArabic
          ? 'سجل الدخول ثم أعد فتح الاقتراحات.'
          : 'Sign in and reopen recommendations.'
          : isArabic
          ? 'تم إخفاء الاقتراحات السابقة لحماية بياناتك. '
          'أعد فتح الشاشة للمتابعة.'
          : 'Previous recommendations were hidden '
          'to protect your data. Reopen this screen '
          'to continue.',

      actionLabel: isArabic
          ? 'رجوع'
          : 'Go back',

      actionIcon: Icons.arrow_back_rounded,

      onAction: Navigator.of(context).canPop()
          ? () {
        if (!mounted ||
            ModalRoute.of(context)?.isCurrent !=
                true) {
          return;
        }

        unawaited(
          Navigator.of(context).maybePop(),
        );
      }
          : null,
    );
  }

  // ==========================================================
  // Screen header.
  // ==========================================================

  Widget _buildHeader(
      BuildContext context,
      AppLocalizations l10n,
      ) {
    return Row(
      children: [
        const AppBackButton(),

        const SizedBox(width: 12),

        Expanded(
          child: Column(
            crossAxisAlignment:
            CrossAxisAlignment.start,

            children: [
              Text(
                l10n.aiRecommendations,

                textAlign: TextAlign.start,

                style: TextStyle(
                  fontSize: 24,

                  fontWeight: FontWeight.w800,

                  color: context.nutriTextPrimary,
                ),
              ),

              const SizedBox(height: 2),

              Text(
                '✦ ${l10n.aiRecommendationsSubtitle}',

                textAlign: TextAlign.start,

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

  // ==========================================================
  // Lifecycle.
  // ==========================================================

  @override
  void dispose() {
    _sessionInvalidated = true;

    _interactionRevision++;

    // Avoid using a deactivated BuildContext during dispose.
    // The stored controller does not require context.

    final notification = _activeSnackBar;

    _activeSnackBar = null;

    if (notification != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        notification.close();
      });
    }

    super.dispose();
  }

  // ==========================================================
  // Main protected screen layout.
  // ==========================================================

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);

    final filters = [
      l10n.highProtein,
      l10n.lowCalorie,
      l10n.muscleGain,
    ];

    return Scaffold(
      backgroundColor: context.nutriBackground,

      body: SafeArea(
        child: BlocListener<NutriAiCubit, NutriAiState>(
          listenWhen: (previous, current) =>
          previous.status != current.status ||
              previous.isSessionInvalid !=
                  current.isSessionInvalid,

          listener: (_, state) {
            if (state.isSessionInvalid) {
              _invalidateLocalSession();
            }
          },

          child: BlocConsumer<
              NutriAiCubit,
              NutriAiState>(
            listenWhen: (previous, current) =>
            !current.isSessionInvalid &&
                previous.status != current.status,

            listener: (_, state) {
              // This listener runs only when status changes.
              // Reconstruct the previous status distinction
              // without depending on error-message strings.

              final previous = NutriAiState(
                status: state.isSuccess
                    ? NutriAiStatus.loading
                    : NutriAiStatus.initial,
              );

              _onStateChanged(
                previous,
                state,
              );
            },

            builder: (context, state) {
              final cubit =
              context.read<NutriAiCubit>();

              final sessionInvalid =
                  _sessionInvalidated ||
                      state.isSessionInvalid;

              // Handle a failure emitted before the
              // screen subscribed to the Cubit.

              if (sessionInvalid &&
                  !_sessionInvalidated) {
                WidgetsBinding.instance
                    .addPostFrameCallback((_) {
                  if (mounted &&
                      !_sessionInvalidated) {
                    _invalidateLocalSession();
                  }
                });
              }

              // Never render session-owned cards or
              // filters once the session is invalid.

              if (sessionInvalid) {
                return ListView(
                  padding: const EdgeInsets.fromLTRB(
                    16,
                    16,
                    16,
                    24,
                  ),

                  children: [
                    _buildHeader(
                      context,
                      l10n,
                    ),

                    const SizedBox(height: 24),

                    _buildInvalidSession(
                      context,
                      state,
                    ),
                  ],
                );
              }

              final recipes =
                  state.recommendations;

              final refreshing =
                  state.isLoading;

              final actionsEnabled =
                  !cubit.isClosed &&
                      !state.isSessionInvalid &&
                      !state.isBusy &&
                      !_isOpeningRecipe &&
                      !_sessionInvalidated;

              final hasRecipes =
                  recipes.isNotEmpty;

              final supportsSwap =
                  cubit.supportsRecommendationSwap;

              final operationFailure =
                  state.recommendationOperationFailure;

              final canRetryPlanStatus =
                  actionsEnabled &&
                      state.isPlannedRecipesStatusUnknown &&
                      (operationFailure == null ||
                          operationFailure.operation !=
                              NutriAiOperation.syncPlannedRecipes ||
                          operationFailure.isRetryable);

              return ListView(
                padding: const EdgeInsets.fromLTRB(
                  16,
                  16,
                  16,
                  24,
                ),

                children: [
                  // ==========================================
                  // Header.
                  // ==========================================

                  _buildHeader(
                    context,
                    l10n,
                  ),

                  const SizedBox(height: 16),

                  // ==========================================
                  // Nutrition goal filters.
                  // ==========================================

                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,

                    child: Row(
                      children: [
                        for (
                        var i = 0;
                        i < filters.length;
                        i++
                        ) ...[
                          _FilterChip(
                            label: filters[i],

                            selected: i == _selected,

                            onTap: actionsEnabled
                                ? () => _selectGoal(i)
                                : null,
                          ),

                          if (i < filters.length - 1)
                            const SizedBox(width: 8),
                        ],
                      ],
                    ),
                  ),

                  const SizedBox(height: 16),

                  // ==========================================
                  // Recommendation content.
                  // ==========================================

                  if (refreshing && !hasRecipes)
                    _buildLoading()

                  else if (state.isFailure && !hasRecipes)
                    _buildError(
                      context,
                      state,
                      l10n,
                      enabled: actionsEnabled,
                    )

                  else if (!hasRecipes)
                      _buildEmpty(
                        context,
                        l10n,
                        enabled: actionsEnabled,
                      )

                    else ...[
                        if (refreshing)
                          const Padding(
                            padding: EdgeInsets.only(
                              bottom: 12,
                            ),

                            child: LinearProgressIndicator(
                              color: AppColors.aiPurple,
                            ),
                          ),

                        if (state.isFailure) ...[
                          _buildError(
                            context,
                            state,
                            l10n,
                            enabled: actionsEnabled,
                          ),

                          const SizedBox(height: 14),
                        ],

                        // Preserve accepted recipes when
                        // an ordinary operation fails.

                        if (operationFailure != null) ...[
                          _buildOperationFailure(
                            context,
                            operationFailure,
                          ),

                          const SizedBox(height: 14),
                        ],

                        for (final recipe in recipes) ...[
                          Opacity(
                            key: ValueKey(
                              'recommendation_${recipe.id}',
                            ),

                            opacity: refreshing
                                ? 0.45
                                : 1,

                            child: RecommendedMealCard(
                              meal: _toMeal(
                                l10n,
                                recipe,
                              ),

                              isAdding:
                              state.isAddingRecipe(
                                recipe.id,
                              ),

                              isAdded:
                              state.isRecipeAdded(
                                recipe.id,
                              ),

                              isCheckingPlan:
                              state.isCheckingPlannedRecipes,

                              isPlanStatusUnknown:
                              state.isPlannedRecipesStatusUnknown,

                              isSwapping:
                              state.isSwappingRecipe(
                                recipe.id,
                              ),

                              onViewRecipe: actionsEnabled
                                  ? () {
                                unawaited(
                                  _openRecipe(recipe),
                                );
                              }
                                  : null,

                              onAddToPlan:
                              actionsEnabled &&
                                  state.canAddRecipe(
                                    recipe.id,
                                  )
                                  ? () {
                                unawaited(
                                  _addToMealPlan(
                                    recipe,
                                  ),
                                );
                              }
                                  : null,

                              onRetryPlanStatus:
                              canRetryPlanStatus
                                  ? () {
                                unawaited(
                                  _retryPlannedRecipeStatus(),
                                );
                              }
                                  : null,

                              onSwap:
                              actionsEnabled &&
                                  supportsSwap &&
                                  state.canSwapRecipe(
                                    recipe.id,
                                  )
                                  ? () {
                                unawaited(
                                  _swapRecommendation(
                                    recipe,
                                  ),
                                );
                              }
                                  : null,
                            ),
                          ),

                          const SizedBox(height: 14),
                        ],
                      ],

                  const SizedBox(height: 8),

                  // ==========================================
                  // AI attribution.
                  // ==========================================

                  if (hasRecipes)
                    Center(
                      child: Text(
                        '✦ ${l10n.generatedByNutriAI}',

                        textAlign: TextAlign.center,

                        style: const TextStyle(
                          fontSize: 11,

                          color: AppColors.aiPurple,
                        ),
                      ),
                    ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}

// ============================================================
// Nutrition goal filter chip.
// ============================================================

class _FilterChip extends StatelessWidget {
  final String label;

  final bool selected;

  final VoidCallback? onTap;

  const _FilterChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final enabled = onTap != null;

    return Semantics(
      button: true,

      selected: selected,

      enabled: enabled,

      child: Opacity(
        opacity: enabled ? 1 : 0.6,

        child: Material(
          color: selected
              ? AppColors.aiPurple
              : context.nutriSurface,

          borderRadius:
          BorderRadius.circular(20),

          child: InkWell(
            onTap: onTap,

            borderRadius:
            BorderRadius.circular(20),

            child: Container(
              padding:
              const EdgeInsets.symmetric(
                horizontal: 16,
                vertical: 9,
              ),

              decoration: BoxDecoration(
                borderRadius:
                BorderRadius.circular(20),

                border: Border.all(
                  color: selected
                      ? AppColors.aiPurple
                      : context.nutriBorder,
                ),
              ),

              child: Text(
                label,

                textAlign: TextAlign.center,

                style: TextStyle(
                  fontSize: 13,

                  fontWeight: FontWeight.w600,

                  color: selected
                      ? Colors.white
                      : context.nutriTextPrimary,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

// ============================================================
// Loading, error and empty status card.
// ============================================================

class _RecommendationStatusCard
    extends StatelessWidget {
  final IconData icon;

  final String title;

  final String message;

  final String actionLabel;

  final VoidCallback? onAction;

  final IconData actionIcon;

  final bool isError;

  const _RecommendationStatusCard({
    required this.icon,
    required this.title,
    required this.message,
    required this.actionLabel,
    required this.onAction,
    this.actionIcon = Icons.refresh_rounded,
    this.isError = false,
  });

  @override
  Widget build(BuildContext context) {
    final accent = isError
        ? AppColors.error
        : AppColors.aiPurple;

    return Container(
      padding: const EdgeInsets.all(20),

      decoration: BoxDecoration(
        color: context.nutriSurface,

        borderRadius:
        BorderRadius.circular(18),

        border: Border.all(
          color: context.nutriBorder,
        ),
      ),

      child: Column(
        mainAxisSize: MainAxisSize.min,

        children: [
          Container(
            width: 52,

            height: 52,

            decoration: BoxDecoration(
              color: accent.withValues(
                alpha: 0.1,
              ),

              borderRadius:
              BorderRadius.circular(16),
            ),

            child: Icon(
              icon,
              color: accent,
              size: 27,
            ),
          ),

          const SizedBox(height: 14),

          Text(
            title,

            textAlign: TextAlign.center,

            style: TextStyle(
              fontSize: 16,

              fontWeight: FontWeight.w800,

              color: context.nutriTextPrimary,
            ),
          ),

          const SizedBox(height: 6),

          Text(
            message,

            textAlign: TextAlign.center,

            style: TextStyle(
              fontSize: 13,

              color: context.nutriTextSecondary,
            ),
          ),

          // Do not show invalid retry actions.

          if (onAction != null) ...[
            const SizedBox(height: 12),

            TextButton.icon(
              onPressed: onAction,

              icon: Icon(
                actionIcon,
                size: 18,
              ),

              label: Text(actionLabel),

              style: TextButton.styleFrom(
                foregroundColor:
                AppColors.aiPurple,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

// ============================================================
// Recommendation card.
//
// Preserve the existing public constructor and
// interaction contract.
// ============================================================

class RecommendedMealCard extends StatelessWidget {
  final RecommendedMeal meal;

  final VoidCallback? onViewRecipe;

  final VoidCallback? onAddToPlan;

  final VoidCallback? onSwap;

  final VoidCallback? onRetryPlanStatus;

  final bool isAdding;

  final bool isAdded;

  final bool isCheckingPlan;

  final bool isPlanStatusUnknown;

  final bool isSwapping;

  const RecommendedMealCard({
    super.key,

    required this.meal,

    this.onViewRecipe,

    this.onAddToPlan,

    this.onSwap,

    this.onRetryPlanStatus,

    this.isAdding = false,

    this.isAdded = false,

    this.isCheckingPlan = false,

    this.isPlanStatusUnknown = false,

    this.isSwapping = false,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);

    final isArabic =
        Localizations.localeOf(context)
            .languageCode ==
            'ar';

    final isPlanCompleted =
        isAdded &&
            !isAdding &&
            !isCheckingPlan &&
            !isPlanStatusUnknown;

    final isPlanLoading =
        isAdding || isCheckingPlan;

    String planLabel;

    if (isAdding) {
      planLabel = isArabic
          ? 'جارٍ الإضافة...'
          : 'Adding...';
    } else if (isCheckingPlan) {
      planLabel = isArabic
          ? 'جارٍ التحقق...'
          : 'Checking...';
    } else if (isPlanStatusUnknown) {
      planLabel = isArabic
          ? 'إعادة التحقق'
          : 'Check Again';
    } else if (isPlanCompleted) {
      planLabel = isArabic
          ? 'تمت الإضافة'
          : 'Added to Plan';
    } else {
      planLabel = l10n.addToMealPlan;
    }

    final VoidCallback? planAction;

    if (isSwapping ||
        isPlanLoading ||
        isPlanCompleted) {
      planAction = null;
    } else if (isPlanStatusUnknown) {
      planAction = onRetryPlanStatus;
    } else {
      planAction = onAddToPlan;
    }

    final swapLabel = isSwapping
        ? isArabic
        ? 'جارٍ الاستبدال...'
        : 'Swapping...'
        : l10n.swap;

    return AnimatedContainer(
      duration: const Duration(
        milliseconds: 180,
      ),

      padding: const EdgeInsets.all(14),

      decoration: BoxDecoration(
        color: context.nutriSurface,

        borderRadius:
        BorderRadius.circular(18),

        border: Border.all(
          color: isSwapping
              ? AppColors.aiPurple.withValues(
            alpha: 0.6,
          )
              : context.nutriBorder,
        ),
      ),

      child: Column(
        children: [
          // ================================================
          // Recipe header.
          // ================================================

          Row(
            children: [
              Container(
                width: 50,

                height: 50,

                alignment: Alignment.center,

                decoration: BoxDecoration(
                  color: context.nutriPrimary
                      .withValues(alpha: 0.1),

                  borderRadius:
                  BorderRadius.circular(14),
                ),

                child: Text(
                  meal.emoji.trim().isEmpty
                      ? '🍽️'
                      : meal.emoji,

                  style: const TextStyle(
                    fontSize: 26,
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
                      meal.name,

                      textAlign: TextAlign.start,

                      style: TextStyle(
                        fontSize: 15,

                        fontWeight: FontWeight.w700,

                        color:
                        context.nutriTextPrimary,
                      ),
                    ),

                    const SizedBox(height: 3),

                    Row(
                      children: [
                        Icon(
                          Icons.timer_outlined,

                          size: 13,

                          color:
                          context.nutriTextSecondary,
                        ),

                        const SizedBox(width: 3),

                        Flexible(
                          child: Text(
                            meal.minutes > 0
                                ? l10n.minutesShort(
                              meal.minutes,
                            )
                                : '—',

                            style: TextStyle(
                              fontSize: 12,

                              color: context
                                  .nutriTextSecondary,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),

          const SizedBox(height: 12),

          // ================================================
          // Nutrition values.
          // ================================================

          _MacroRow(
            meal: meal,
          ),

          const SizedBox(height: 12),

          // ================================================
          // Recommendation actions.
          // ================================================

          Row(
            children: [
              // View recipe.

              Expanded(
                child: _ActionButton(
                  label: isArabic
                      ? 'عرض الوصفة'
                      : 'View Recipe',

                  background:
                  context.nutriBackground,

                  foreground:
                  context.nutriTextPrimary,

                  onTap: isAdding || isSwapping
                      ? null
                      : onViewRecipe,
                ),
              ),

              const SizedBox(width: 8),

              // Add to meal plan.

              Expanded(
                child: _ActionButton(
                  label: planLabel,

                  background: isPlanCompleted
                      ? context.nutriPrimary.withValues(
                    alpha: 0.12,
                  )
                      : context.nutriPrimary,

                  foreground: isPlanCompleted
                      ? context.nutriPrimary
                      : context.nutriOnPrimary,

                  loading: isPlanLoading,

                  completed: isPlanCompleted,

                  onTap: planAction,
                ),
              ),

              const SizedBox(width: 8),

              // Smart recommendation replacement.

              Expanded(
                child: _ActionButton(
                  label: swapLabel,

                  background: isSwapping
                      ? AppColors.aiPurple.withValues(
                    alpha: 0.1,
                  )
                      : context.nutriBackground,

                  foreground: isSwapping
                      ? AppColors.aiPurple
                      : context.nutriTextPrimary,

                  loading: isSwapping,

                  onTap: isAdding || isSwapping
                      ? null
                      : onSwap,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

// ============================================================
// Nutrition macro summary.
// ============================================================

class _MacroRow extends StatelessWidget {
  final RecommendedMeal meal;

  const _MacroRow({
    required this.meal,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);

    final numberFormat =
    NumberFormat.decimalPattern(
      Localizations.localeOf(context).toString(),
    );

    String formatGrams(int? value) {
      if (value == null) {
        return '—';
      }

      return '${numberFormat.format(value)} '
          '${l10n.gramUnit}';
    }

    return Container(
      padding: const EdgeInsets.symmetric(
        vertical: 10,
        horizontal: 4,
      ),

      decoration: BoxDecoration(
        color: context.nutriBackground,

        borderRadius:
        BorderRadius.circular(12),
      ),

      child: Row(
        crossAxisAlignment:
        CrossAxisAlignment.start,

        children: [
          _Macro(
            value: numberFormat.format(
              meal.kcal,
            ),

            label: l10n.kcalUnit,

            color: AppColors.accentOrange,
          ),

          _Macro(
            value: formatGrams(
              meal.protein,
            ),

            label: l10n.protein,

            color: context.nutriPrimary,
          ),

          _Macro(
            value: formatGrams(
              meal.carbs,
            ),

            label: l10n.carbs,

            color: context.nutriTextPrimary,
          ),

          _Macro(
            value: formatGrams(
              meal.fat,
            ),

            label: l10n.fat,

            color: context.nutriTextPrimary,
          ),
        ],
      ),
    );
  }
}

// ============================================================
// Individual nutrition value.
// ============================================================

class _Macro extends StatelessWidget {
  final String value;

  final String label;

  final Color color;

  const _Macro({
    required this.value,
    required this.label,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: 2,
        ),

        child: Column(
          children: [
            FittedBox(
              fit: BoxFit.scaleDown,

              child: Text(
                value,

                textAlign: TextAlign.center,

                style: TextStyle(
                  fontSize: 16,

                  fontWeight: FontWeight.w800,

                  color: color,
                ),
              ),
            ),

            const SizedBox(height: 2),

            Text(
              label,

              textAlign: TextAlign.center,

              style: TextStyle(
                fontSize: 11,

                color:
                context.nutriTextSecondary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ============================================================
// Reusable recommendation action button.
// ============================================================

class _ActionButton extends StatelessWidget {
  final String label;

  final Color background;

  final Color foreground;

  final VoidCallback? onTap;

  final bool loading;

  final bool completed;

  const _ActionButton({
    required this.label,
    required this.background,
    required this.foreground,
    required this.onTap,
    this.loading = false,
    this.completed = false,
  });

  @override
  Widget build(BuildContext context) {
    final enabled =
        onTap != null &&
            !loading &&
            !completed;

    return Semantics(
      button: true,

      enabled: enabled,

      child: Opacity(
        opacity:
        enabled || loading || completed
            ? 1
            : 0.5,

        child: Material(
          color: background,

          borderRadius:
          BorderRadius.circular(10),

          child: InkWell(
            borderRadius:
            BorderRadius.circular(10),

            onTap: enabled
                ? onTap
                : null,

            child: Container(
              constraints:
              const BoxConstraints(
                minHeight: 38,
              ),

              padding:
              const EdgeInsets.symmetric(
                horizontal: 4,
                vertical: 8,
              ),

              alignment: Alignment.center,

              child: Row(
                mainAxisAlignment:
                MainAxisAlignment.center,

                mainAxisSize:
                MainAxisSize.min,

                children: [
                  if (loading) ...[
                    SizedBox(
                      width: 12,

                      height: 12,

                      child:
                      CircularProgressIndicator(
                        strokeWidth: 2,

                        color: foreground,
                      ),
                    ),

                    const SizedBox(width: 4),
                  ] else if (completed) ...[
                    Icon(
                      Icons.check_circle_outline_rounded,

                      size: 14,

                      color: foreground,
                    ),

                    const SizedBox(width: 4),
                  ],

                  Flexible(
                    child: Text(
                      label,

                      textAlign:
                      TextAlign.center,

                      style: TextStyle(
                        fontSize: 11,

                        fontWeight:
                        FontWeight.w600,

                        color: foreground,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
