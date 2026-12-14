
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:intl/intl.dart' show NumberFormat;

import 'package:nutrivision/core/constants/app_colors.dart';
import 'package:nutrivision/core/di/injection_container.dart';
import 'package:nutrivision/core/routes/app_routes.dart';
import 'package:nutrivision/core/theme/app_theme_colors.dart';
import 'package:nutrivision/core/widgets/app_back_button.dart';
import 'package:nutrivision/core/widgets/macro_stat_tile.dart';
import 'package:nutrivision/core/widgets/nutri_buttons.dart';
import 'package:nutrivision/core/widgets/nutri_card.dart';
import 'package:nutrivision/core/widgets/nutri_state_views.dart';

import 'package:nutrivision/features/ai/domain/failures/nutri_ai_failure.dart';

import 'package:nutrivision/features/favorites/domain/entities/favorite_item_entity.dart';

import 'package:nutrivision/features/recommendations/domain/entities/recipe_entity.dart';
import 'package:nutrivision/features/recommendations/presentation/cubit/recipe_details_cubit.dart';
import 'package:nutrivision/features/recommendations/presentation/cubit/recipe_details_state.dart';
import 'package:nutrivision/features/recommendations/presentation/localization/recipe_localization.dart';

import 'package:nutrivision/l10n/app_localizations.dart';

// ============================================================
// Public recipe details screen.
// ============================================================

class RecipeDetailsScreen extends StatelessWidget {
  final String recipeId;

  final RecipeEntity? initialRecipe;

  const RecipeDetailsScreen({
    super.key,
    this.recipeId = 'recipe_lemon_herb_chicken_bowl',
    this.initialRecipe,
  });

  @override
  Widget build(BuildContext context) {
    return BlocProvider<RecipeDetailsCubit>(
      create: (_) => sl<RecipeDetailsCubit>()
        ..loadRecipe(
          recipeId,
          initialRecipe: initialRecipe,
        ),
      child: _RecipeDetailsView(
        recipeId: recipeId,
      ),
    );
  }
}

// ============================================================
// Protected recipe details presentation.
// ============================================================

class _RecipeDetailsView extends StatefulWidget {
  final String recipeId;

  const _RecipeDetailsView({
    required this.recipeId,
  });

  @override
  State<_RecipeDetailsView> createState() =>
      _RecipeDetailsViewState();
}

class _RecipeDetailsViewState
    extends State<_RecipeDetailsView> {
  final _messengerKey =
  GlobalKey<ScaffoldMessengerState>();

  int _interactionRevision = 0;

  bool _sessionInvalidated = false;

  bool _isNavigating = false;

  // ==========================================================
  // Localization helpers.
  // ==========================================================

  bool _isArabic(BuildContext context) {
    return Localizations.localeOf(context)
        .languageCode ==
        'ar';
  }

  String _localized(
      BuildContext context, {
        required String en,
        required String ar,
      }) {
    return _isArabic(context) ? ar : en;
  }

  // ==========================================================
  // Session and interaction protection.
  // ==========================================================

  bool get _isActiveRoute =>
      mounted &&
          ModalRoute.of(context)?.isCurrent == true;

  bool get _canInteract {
    if (!_isActiveRoute ||
        _sessionInvalidated ||
        _isNavigating) {
      return false;
    }

    final cubit =
    context.read<RecipeDetailsCubit>();

    return !cubit.isClosed &&
        !cubit.state.isSessionInvalid;
  }

  bool _containsRecipe(
      RecipeDetailsState state,
      RecipeEntity recipe,
      ) {
    return !state.isSessionInvalid &&
        recipe.id == widget.recipeId &&
        identical(state.recipe, recipe);
  }

  bool _isCurrentInteraction(
      RecipeDetailsCubit cubit,
      int revision,
      RecipeEntity recipe,
      ) {
    return _canInteract &&
        !cubit.isClosed &&
        revision == _interactionRevision &&
        identical(
          context.read<RecipeDetailsCubit>(),
          cubit,
        ) &&
        _containsRecipe(
          cubit.state,
          recipe,
        );
  }

  // ==========================================================
  // Screen-local notification protection.
  // ==========================================================

  void _dismissOwnedSnackBars() {
    final messenger =
        _messengerKey.currentState;

    if (messenger == null ||
        !messenger.mounted) {
      return;
    }

    messenger.clearSnackBars();

    messenger.removeCurrentSnackBar();
  }

  void _showFeedback(
      String message, {
        bool isError = false,
        SnackBarAction? action,
      }) {
    if (!_canInteract) {
      return;
    }

    final messenger =
        _messengerKey.currentState;

    if (messenger == null ||
        !messenger.mounted) {
      return;
    }

    _dismissOwnedSnackBars();

    messenger.showSnackBar(
      SnackBar(
        content: Text(message),
        behavior: SnackBarBehavior.floating,
        backgroundColor:
        isError ? AppColors.error : null,
        action: action,
      ),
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

    _dismissOwnedSnackBars();

    FocusScope.of(context).unfocus();

    setState(() {
      _sessionInvalidated = true;
      _isNavigating = false;
    });
  }

  void _onStateChanged(
      RecipeDetailsState state,
      ) {
    if (!mounted) {
      return;
    }

    if (state.isSessionInvalid) {
      _invalidateLocalSession();
    }
  }

  // ==========================================================
  // Typed failure localization.
  //
  // Never infer failure categories from display strings.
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
        switch (failure.operation) {
          case NutriAiOperation.addRecommendation:
            return 'تعذر تأكيد إضافة الوصفة. '
                'تحقق من حالة الخطة الغذائية أولًا.';

          case NutriAiOperation.toggleRecipeFavorite:
            return 'تعذر تأكيد تحديث المفضلة. '
                'تحقق من حالتها قبل المحاولة مرة أخرى.';

          case NutriAiOperation.syncRecipeFavorite:
            return 'انتهت مهلة التحقق من المفضلة.';

          case NutriAiOperation.syncPlannedRecipes:
            return 'انتهت مهلة التحقق من الخطة الغذائية.';

          default:
            return 'انتهت مهلة الطلب. '
                'حاول مرة أخرى.';
        }

      case NutriAiFailureType.invalidInput:
        return 'بيانات الوصفة أو الطلب غير صالحة.';

      case NutriAiFailureType.invalidResponse:
        return 'تعذر الحصول على بيانات وصفة صالحة.';

      case NutriAiFailureType.noAlternatives:
        return 'لا توجد بدائل متاحة حاليًا.';

      case NutriAiFailureType.unsupportedOperation:
        return 'هذه العملية غير متاحة حاليًا.';

      case NutriAiFailureType.persistence:
        switch (failure.operation) {
          case NutriAiOperation.addRecommendation:
            return 'تعذر تأكيد إضافة الوصفة '
                'إلى الخطة الغذائية.';

          case NutriAiOperation.syncPlannedRecipes:
            return 'تعذر التحقق من حالة الخطة الغذائية.';

          case NutriAiOperation.toggleRecipeFavorite:
            return 'تعذر تأكيد تحديث المفضلة.';

          case NutriAiOperation.syncRecipeFavorite:
            return 'تعذر التحقق من حالة المفضلة.';

          default:
            return 'تعذر تأكيد حفظ التغييرات.';
        }

      case NutriAiFailureType.unknown:
        switch (failure.operation) {
          case NutriAiOperation.recipeDetails:
            return 'تعذر تحميل تفاصيل الوصفة.';

          case NutriAiOperation.toggleRecipeFavorite:
            return 'تعذر تأكيد تحديث المفضلة. '
                'تحقق من حالتها أولًا.';

          case NutriAiOperation.syncRecipeFavorite:
            return 'تعذر التحقق من حالة المفضلة.';

          case NutriAiOperation.addRecommendation:
            return 'تعذر تأكيد إضافة الوصفة '
                'إلى الخطة الغذائية.';

          case NutriAiOperation.syncPlannedRecipes:
            return 'تعذر التحقق من حالة الخطة الغذائية.';

          default:
            return fallback;
        }
    }
  }

  // ==========================================================
  // Retry the original recipe.
  // ==========================================================

  Future<void> _retryRecipe() async {
    if (!_canInteract) {
      return;
    }

    final cubit =
    context.read<RecipeDetailsCubit>();

    if (cubit.isClosed ||
        !cubit.state.canRetryRecipe) {
      return;
    }

    _interactionRevision++;

    _dismissOwnedSnackBars();

    await cubit.retryRecipe();
  }

  // ==========================================================
  // Refresh favorite status without repeating a toggle.
  // ==========================================================

  Future<void> _refreshFavoriteStatus(
      RecipeEntity expectedRecipe,
      ) async {
    if (!_canInteract) {
      return;
    }

    final cubit =
    context.read<RecipeDetailsCubit>();

    final state = cubit.state;

    if (cubit.isClosed ||
        !state.canRefreshFavoriteStatus ||
        !_containsRecipe(
          state,
          expectedRecipe,
        )) {
      return;
    }

    _interactionRevision++;

    _dismissOwnedSnackBars();

    await cubit.refreshFavoriteStatus();
  }

  // ==========================================================
  // Refresh planned recipe status.
  // ==========================================================

  Future<void> _refreshPlannedRecipeStatus(
      RecipeEntity expectedRecipe,
      ) async {
    if (!_canInteract) {
      return;
    }

    final cubit =
    context.read<RecipeDetailsCubit>();

    final state = cubit.state;

    if (cubit.isClosed ||
        !state.canRefreshMealPlanStatus ||
        !_containsRecipe(
          state,
          expectedRecipe,
        )) {
      return;
    }

    _interactionRevision++;

    _dismissOwnedSnackBars();

    await cubit.refreshPlannedRecipeStatus();
  }

  // ==========================================================
  // Protected add-to-meal-plan operation.
  // ==========================================================

  Future<void> _onAddToMealPlan(
      RecipeEntity expectedRecipe,
      ) async {
    if (!_canInteract) {
      return;
    }

    final cubit =
    context.read<RecipeDetailsCubit>();

    final state = cubit.state;

    if (cubit.isClosed ||
        !state.canAddToMealPlan ||
        !_containsRecipe(
          state,
          expectedRecipe,
        )) {
      return;
    }

    final revision = ++_interactionRevision;

    _dismissOwnedSnackBars();

    final meal = await cubit.addToMealPlan();

    // Explicit mounted check for Dart Analyzer.

    if (!mounted) {
      return;
    }

    if (!_isCurrentInteraction(
      cubit,
      revision,
      expectedRecipe,
    )) {
      return;
    }

    final latestState = cubit.state;

    final l10n = AppLocalizations.of(context);

    final failure = latestState.mealPlanFailure;

    if (failure?.invalidatesSession ?? false) {
      return;
    }

    if (meal == null) {
      final unconfirmed =
          latestState.isMealPlanStatusUnknown ||
              latestState.isCheckingMealPlan ||
              failure?.type ==
                  NutriAiFailureType.persistence ||
              failure?.type ==
                  NutriAiFailureType.timeout;

      final message = unconfirmed
          ? _localized(
        context,
        en: 'Could not confirm adding the recipe. '
            'Check the meal plan status before retrying.',
        ar: 'تعذر تأكيد إضافة الوصفة. '
            'تحقق من حالة الخطة قبل المحاولة مرة أخرى.',
      )
          : _localizedFailure(
        context,
        failure,
        fallback: l10n.failedToAddMealToPlan,
      );

      _showFeedback(
        message,
        isError: true,
      );

      return;
    }

    // Do not report confirmed success until
    // authoritative storage status confirms the addition.

    if (!latestState.hasConfirmedMealPlanAddition) {
      _showFeedback(
        _localized(
          context,
          en: 'Recipe add request completed. '
              'Check the meal plan status for confirmation.',
          ar: 'اكتمل طلب إضافة الوصفة. '
              'تحقق من حالة الخطة لتأكيد الإضافة.',
        ),
      );

      return;
    }

    _showFeedback(
      l10n.mealAddedToPlan(
        meal.name,
      ),
    );
  }

  // ==========================================================
  // Protected favorite toggle.
  // ==========================================================

  Future<void> _onSaveRecipe(
      RecipeEntity expectedRecipe,
      ) async {
    if (!_canInteract) {
      return;
    }

    final cubit =
    context.read<RecipeDetailsCubit>();

    final state = cubit.state;

    if (cubit.isClosed ||
        !state.canToggleFavorite ||
        !_containsRecipe(
          state,
          expectedRecipe,
        )) {
      return;
    }

    final wasSaved = state.isSaved;

    final revision = ++_interactionRevision;

    _dismissOwnedSnackBars();

    final isSaved =
    await cubit.toggleSaveRecipe();

    if (!mounted) {
      return;
    }

    if (!_isCurrentInteraction(
      cubit,
      revision,
      expectedRecipe,
    )) {
      return;
    }

    final latestState = cubit.state;

    final l10n = AppLocalizations.of(context);

    final failure = latestState.favoriteFailure;

    if (failure?.invalidatesSession ?? false) {
      return;
    }

    // Never repeat a toggle automatically when
    // the previous write outcome is uncertain.

    if (!latestState.hasConfirmedFavoriteStatus) {
      _showFeedback(
        _localized(
          context,
          en: 'Favorite status could not be confirmed. '
              'Check its status before trying again.',
          ar: 'تعذر تأكيد حالة المفضلة. '
              'تحقق من حالتها قبل المحاولة مرة أخرى.',
        ),
        isError: true,
      );

      return;
    }

    // A failed toggle may have been reconciled by
    // a later favorite status refresh.

    if (failure?.operation ==
        NutriAiOperation.toggleRecipeFavorite) {
      _showFeedback(
        _localizedFailure(
          context,
          failure,
          fallback: l10n.failedToUpdateFavorite,
        ),
        isError: true,
      );

      return;
    }

    if (latestState.isSaved != isSaved ||
        wasSaved == isSaved) {
      return;
    }

    _showFeedback(
      isSaved
          ? l10n.recipeSavedToFavorites
          : l10n.removedFromFavorites,

      action: isSaved
          ? SnackBarAction(
        label: l10n.favorites,
        onPressed: () {
          if (!_isCurrentInteraction(
            cubit,
            revision,
            expectedRecipe,
          ) ||
              !cubit.state.isConfirmedSaved) {
            return;
          }

          unawaited(
            _openFavorites(
              expectedRecipe,
            ),
          );
        },
      )
          : null,
    );
  }

  // ==========================================================
  // Protected navigation to Favorites.
  // ==========================================================

  Future<void> _openFavorites(
      RecipeEntity expectedRecipe,
      ) async {
    if (!_canInteract) {
      return;
    }

    final cubit =
    context.read<RecipeDetailsCubit>();

    if (cubit.isClosed ||
        cubit.state.isBusy ||
        !cubit.state.isConfirmedSaved ||
        !_containsRecipe(
          cubit.state,
          expectedRecipe,
        )) {
      return;
    }

    _interactionRevision++;

    _dismissOwnedSnackBars();

    setState(() {
      _isNavigating = true;
    });

    try {
      if (!mounted ||
          !_isActiveRoute ||
          _sessionInvalidated ||
          cubit.isClosed ||
          cubit.state.isSessionInvalid ||
          !_containsRecipe(
            cubit.state,
            expectedRecipe,
          )) {
        return;
      }

      await Navigator.of(context).pushNamed<void>(
        AppRoutes.favorites,

        arguments: const FavoritesArgs(
          initialTab: FavoriteType.recipe,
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
            _isNavigating = false;
          });
        }
      }
    }
  }

  // ==========================================================
  // Safe back navigation.
  // ==========================================================

  void _goBack() {
    if (!_isActiveRoute) {
      return;
    }

    _interactionRevision++;

    _dismissOwnedSnackBars();

    unawaited(
      Navigator.of(context).maybePop(),
    );
  }

  // ==========================================================
  // Invalid session presentation.
  // ==========================================================

  Widget _buildInvalidSession(
      BuildContext context,
      RecipeDetailsState state,
      ) {
    final authenticationRequired = [
      state.failure,
      state.favoriteFailure,
      state.mealPlanFailure,
    ].any(
          (failure) =>
      failure?.type ==
          NutriAiFailureType.authenticationRequired,
    );

    return _RecipeStatusView(
      icon: Icons.lock_outline_rounded,

      title: authenticationRequired
          ? _localized(
        context,
        en: 'Sign in required',
        ar: 'تسجيل الدخول مطلوب',
      )
          : _localized(
        context,
        en: 'Session unavailable',
        ar: 'الجلسة غير صالحة',
      ),

      message: authenticationRequired
          ? _localized(
        context,
        en: 'Sign in and reopen the recipe.',
        ar: 'سجل الدخول ثم أعد فتح الوصفة.',
      )
          : _localized(
        context,
        en: 'Previous recipe details were hidden '
            'to protect your data. '
            'Reopen this screen to continue.',
        ar: 'تم إخفاء تفاصيل الوصفة السابقة '
            'لحماية بياناتك. '
            'أعد فتح هذه الشاشة للمتابعة.',
      ),

      color: AppColors.aiPurple,

      backLabel: AppLocalizations.of(context).back,

      onGoBack: Navigator.canPop(context)
          ? _goBack
          : null,
    );
  }

  // ==========================================================
  // Missing recipe and loading failure presentation.
  // ==========================================================

  Widget _buildLoadFailure(
      BuildContext context,
      RecipeDetailsState state,
      ) {
    final l10n = AppLocalizations.of(context);

    final unavailable =
        state.isRecipeUnavailable;

    final message = unavailable
        ? _localized(
      context,
      en: 'This recipe is currently unavailable.',
      ar: 'هذه الوصفة غير متاحة حاليًا.',
    )
        : _localizedFailure(
      context,
      state.failure,
      fallback: l10n.failedToLoadRecipe,
    );

    final canRetry =
        !_sessionInvalidated &&
            !_isNavigating &&
            state.canRetryRecipe;

    return _RecipeStatusView(
      icon: unavailable
          ? Icons.restaurant_menu_rounded
          : Icons.error_outline_rounded,

      title: unavailable
          ? _localized(
        context,
        en: 'Recipe unavailable',
        ar: 'الوصفة غير متاحة',
      )
          : _localized(
        context,
        en: 'Unable to load recipe',
        ar: 'تعذر تحميل الوصفة',
      ),

      message: message,

      color: unavailable
          ? AppColors.aiPurple
          : AppColors.error,

      retryLabel: l10n.retry,

      onRetry: canRetry
          ? () {
        unawaited(
          _retryRecipe(),
        );
      }
          : null,

      backLabel: l10n.back,

      onGoBack: Navigator.canPop(context)
          ? _goBack
          : null,
    );
  }

  // ==========================================================
  // Operation-specific persistent feedback.
  // ==========================================================

  List<Widget> _buildOperationFeedback(
      BuildContext context,
      RecipeDetailsState state,
      ) {
    if (state.isSessionInvalid ||
        _sessionInvalidated) {
      return const <Widget>[];
    }

    final l10n = AppLocalizations.of(context);

    final widgets = <Widget>[];

    final favoriteFailure = state.favoriteFailure;

    final mealPlanFailure = state.mealPlanFailure;

    if (state.isFavoriteStatusUnknown &&
        !state.isTogglingFavorite) {
      widgets.addAll([
        _RecipeOperationNotice(
          icon: Icons.favorite_border_rounded,

          title: _localized(
            context,
            en: 'Favorite status unavailable',
            ar: 'حالة المفضلة غير مؤكدة',
          ),

          message: _localized(
            context,
            en: 'Check your favorite status before '
                'saving or removing this recipe again.',
            ar: 'تحقق من حالة المفضلة قبل حفظ '
                'الوصفة أو إزالتها مرة أخرى.',
          ),
        ),

        const SizedBox(height: 12),
      ]);
    } else if (favoriteFailure != null &&
        !state.isTogglingFavorite &&
        !state.isCheckingFavorite) {
      widgets.addAll([
        _RecipeOperationNotice(
          icon: Icons.favorite_border_rounded,

          title: _localized(
            context,
            en: 'Favorite update not confirmed',
            ar: 'لم يتم تأكيد تحديث المفضلة',
          ),

          message: _localizedFailure(
            context,
            favoriteFailure,
            fallback: l10n.failedToUpdateFavorite,
          ),
        ),

        const SizedBox(height: 12),
      ]);
    }

    if (state.isMealPlanStatusUnknown &&
        !state.isAddingToMealPlan) {
      widgets.addAll([
        _RecipeOperationNotice(
          icon: Icons.calendar_month_outlined,

          title: _localized(
            context,
            en: 'Meal plan status unavailable',
            ar: 'حالة الخطة الغذائية غير مؤكدة',
          ),

          message: _localized(
            context,
            en: 'Check whether this recipe is already '
                'in your meal plan before adding it again.',
            ar: 'تحقق مما إذا كانت الوصفة موجودة '
                'في خطتك الغذائية قبل إضافتها مرة أخرى.',
          ),
        ),

        const SizedBox(height: 12),
      ]);
    } else if (mealPlanFailure != null &&
        !state.isAddingToMealPlan &&
        !state.isCheckingMealPlan) {
      widgets.addAll([
        _RecipeOperationNotice(
          icon: Icons.calendar_month_outlined,

          title: _localized(
            context,
            en: 'Meal plan operation not confirmed',
            ar: 'لم يتم تأكيد عملية الخطة الغذائية',
          ),

          message: _localizedFailure(
            context,
            mealPlanFailure,
            fallback: l10n.failedToAddMealToPlan,
          ),
        ),

        const SizedBox(height: 12),
      ]);
    }

    return widgets;
  }

  // ==========================================================
  // Meal plan button.
  // ==========================================================

  Widget _buildMealPlanButton(
      BuildContext context,
      RecipeDetailsState state,
      RecipeEntity recipe,
      ) {
    final l10n = AppLocalizations.of(context);

    final String label;

    if (state.isAddingToMealPlan) {
      label = l10n.addingToMeal;
    } else if (state.isCheckingMealPlan) {
      label = _localized(
        context,
        en: 'Checking...',
        ar: 'جارٍ التحقق...',
      );
    } else if (state.isMealPlanStatusUnknown) {
      label = _localized(
        context,
        en: 'Check Again',
        ar: 'إعادة التحقق',
      );
    } else if (state.hasConfirmedMealPlanAddition) {
      label = _localized(
        context,
        en: 'Added to Plan',
        ar: 'تمت الإضافة',
      );
    } else {
      label = l10n.addToMealPlan;
    }

    final VoidCallback? onPressed;

    if (_sessionInvalidated ||
        _isNavigating ||
        state.isSessionInvalid ||
        state.isBusy) {
      onPressed = null;
    } else if (state.canRefreshMealPlanStatus) {
      onPressed = () {
        unawaited(
          _refreshPlannedRecipeStatus(
            recipe,
          ),
        );
      };
    } else if (state.canAddToMealPlan) {
      onPressed = () {
        unawaited(
          _onAddToMealPlan(recipe),
        );
      };
    } else {
      onPressed = null;
    }

    return NutriPrimaryButton(
      label: label,
      onPressed: onPressed,
    );
  }

  // ==========================================================
  // Favorite button.
  // ==========================================================

  Widget _buildFavoriteButton(
      BuildContext context,
      RecipeDetailsState state,
      RecipeEntity recipe,
      ) {
    final l10n = AppLocalizations.of(context);

    final String label;

    if (state.isTogglingFavorite) {
      label = _localized(
        context,
        en: 'Updating...',
        ar: 'جارٍ التحديث...',
      );
    } else if (state.isCheckingFavorite) {
      label = _localized(
        context,
        en: 'Checking...',
        ar: 'جارٍ التحقق...',
      );
    } else if (state.isFavoriteStatusUnknown) {
      label = _localized(
        context,
        en: 'Check Favorite',
        ar: 'تحقق من المفضلة',
      );
    } else {
      label = state.isConfirmedSaved
          ? l10n.saved
          : l10n.saveRecipe;
    }

    final VoidCallback? onPressed;

    if (_sessionInvalidated ||
        _isNavigating ||
        state.isSessionInvalid ||
        state.isBusy) {
      onPressed = null;
    } else if (state.canRefreshFavoriteStatus) {
      onPressed = () {
        unawaited(
          _refreshFavoriteStatus(
            recipe,
          ),
        );
      };
    } else if (state.canToggleFavorite) {
      onPressed = () {
        unawaited(
          _onSaveRecipe(recipe),
        );
      };
    } else {
      onPressed = null;
    }

    final isSaved =
        state.isConfirmedSaved;

    return NutriSecondaryButton(
      label: label,

      leading: state.isTogglingFavorite ||
          state.isCheckingFavorite
          ? const SizedBox(
        width: 16,
        height: 16,
        child: CircularProgressIndicator(
          strokeWidth: 2,
          color: AppColors.aiPurple,
        ),
      )
          : isSaved
          ? const Icon(
        Icons.favorite_rounded,
        size: 18,
        color: AppColors.figmaError,
      )
          : null,

      textColor: isSaved
          ? AppColors.figmaError
          : null,

      onPressed: onPressed,
    );
  }

  // ==========================================================
  // Recipe action layout.
  //
  // Stack buttons on narrow screens or with large text.
  // ==========================================================

  Widget _buildRecipeActions(
      BuildContext context,
      RecipeDetailsState state,
      RecipeEntity recipe,
      ) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final mealPlanButton =
        _buildMealPlanButton(
          context,
          state,
          recipe,
        );

        final favoriteButton =
        _buildFavoriteButton(
          context,
          state,
          recipe,
        );

        final largeText =
            MediaQuery.textScalerOf(context)
                .scale(14) >
                18;

        if (constraints.maxWidth < 330 ||
            largeText) {
          return Column(
            crossAxisAlignment:
            CrossAxisAlignment.stretch,
            children: [
              mealPlanButton,

              const SizedBox(height: 10),

              favoriteButton,
            ],
          );
        }

        return Row(
          children: [
            Expanded(
              child: mealPlanButton,
            ),

            const SizedBox(width: 8),

            Expanded(
              child: favoriteButton,
            ),
          ],
        );
      },
    );
  }

  // ==========================================================
  // Recipe nutrition statistics.
  // ==========================================================

  Widget _buildNutritionStats(
      BuildContext context,
      RecipeEntity recipe,
      NumberFormat numberFormat,
      ) {
    final l10n = AppLocalizations.of(context);

    final stats = <Widget>[
      MacroStatTile(
        value: numberFormat.format(
          recipe.calories,
        ),

        label: l10n.kcalUnit,

        valueColor: AppColors.accentOrange,
      ),

      MacroStatTile(
        value:
        '${numberFormat.format(recipe.proteinGrams)} '
            '${l10n.gramUnit}',

        label: l10n.protein,

        valueColor: context.nutriPrimary,
      ),

      MacroStatTile(
        value: RecipeLocalization.prepTime(
          l10n,
          recipe.prepTimeLabel,
        ),

        label: l10n.time,
      ),

      MacroStatTile(
        value: RecipeLocalization.difficulty(
          l10n,
          recipe.difficulty,
        ),

        label: l10n.level,
      ),
    ];

    return LayoutBuilder(
      builder: (context, constraints) {
        final largeText =
            MediaQuery.textScalerOf(context)
                .scale(14) >
                18;

        final columns =
        constraints.maxWidth < 330 ||
            largeText
            ? 2
            : 4;

        const spacing = 8.0;

        final itemWidth =
            (constraints.maxWidth -
                (columns - 1) * spacing) /
                columns;

        return Wrap(
          spacing: spacing,
          runSpacing: spacing,
          children: [
            for (final stat in stats)
              SizedBox(
                width: itemWidth,
                child: stat,
              ),
          ],
        );
      },
    );
  }

  // ==========================================================
  // Recipe hero.
  // ==========================================================

  Widget _buildRecipeHero(
      BuildContext context,
      RecipeEntity recipe,
      ) {
    return Stack(
      children: [
        Semantics(
          label: recipe.description,

          child: Container(
            width: double.infinity,

            height: 190,

            decoration: BoxDecoration(
              color: context.nutriIconTint,

              borderRadius:
              BorderRadius.circular(24),
            ),

            alignment: Alignment.center,

            child: Text(
              recipe.emoji.trim().isEmpty
                  ? '🍽️'
                  : recipe.emoji,

              style: const TextStyle(
                fontSize: 61,
                height: 1.1,
              ),
            ),
          ),
        ),

        if (Navigator.canPop(context))
          PositionedDirectional(
            top: 12,
            start: 12,

            child: AppBackButton(
              backgroundColor:
              context.nutriSurface.withValues(
                alpha: 0.85,
              ),

              showBorder: false,
            ),
          ),
      ],
    );
  }

  // ==========================================================
  // AI attribution and recipe rating.
  // ==========================================================

  Widget _buildRecipeBadges(
      BuildContext context,
      RecipeEntity recipe,
      NumberFormat ratingFormat,
      ) {
    final l10n = AppLocalizations.of(context);

    return Wrap(
      spacing: 8,
      runSpacing: 6,

      crossAxisAlignment:
      WrapCrossAlignment.center,

      children: [
        if (recipe.isAiGenerated)
          Container(
            constraints:
            const BoxConstraints(
              minHeight: 36,
            ),

            padding:
            const EdgeInsets.symmetric(
              horizontal: 14,
              vertical: 8,
            ),

            decoration: BoxDecoration(
              color: AppColors.aiPurple,

              borderRadius:
              BorderRadius.circular(18),
            ),

            child: Text(
              '✦ ${l10n.aiGenerated}',

              textAlign: TextAlign.center,

              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: Colors.white,
              ),
            ),
          ),

        if (recipe.rating > 0)
          Text(
            '★ ${ratingFormat.format(recipe.rating)}',

            style: const TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w700,
              color: AppColors.accentOrange,
            ),
          ),
      ],
    );
  }

  // ==========================================================
  // Section heading.
  // ==========================================================

  Widget _buildSectionHeading(
      BuildContext context,
      String label,
      ) {
    return Semantics(
      header: true,

      child: Text(
        label,

        style: TextStyle(
          fontSize: 16,
          fontWeight: FontWeight.w800,
          color: context.nutriTextPrimary,
        ),
      ),
    );
  }

  // ==========================================================
  // Recipe ingredients.
  // ==========================================================

  Widget _buildIngredients(
      BuildContext context,
      RecipeEntity recipe,
      ) {
    final l10n = AppLocalizations.of(context);

    return NutriCard(
      padding: const EdgeInsets.all(14),

      child: Column(
        crossAxisAlignment:
        CrossAxisAlignment.start,

        children: List.generate(
          recipe.ingredients.length,
              (index) {
            final ingredient =
            RecipeLocalization.ingredient(
              l10n,
              recipe.id,
              recipe.ingredients[index],
            );

            return Padding(
              padding: EdgeInsets.only(
                bottom: index ==
                    recipe.ingredients.length - 1
                    ? 0
                    : 14,
              ),

              child: Row(
                crossAxisAlignment:
                CrossAxisAlignment.start,

                children: [
                  Text(
                    '• ',

                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,

                      color:
                      context.nutriTextPrimary,
                    ),
                  ),

                  Expanded(
                    child: Text(
                      ingredient,

                      textAlign: TextAlign.start,

                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w400,

                        color:
                        context.nutriTextPrimary,
                      ),
                    ),
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }

  // ==========================================================
  // Recipe preparation steps.
  // ==========================================================

  Widget _buildPreparationSteps(
      BuildContext context,
      RecipeEntity recipe,
      NumberFormat numberFormat,
      ) {
    final l10n = AppLocalizations.of(context);

    return Column(
      children: List.generate(
        recipe.steps.length,
            (index) {
          return Padding(
            padding: EdgeInsets.only(
              bottom: index == recipe.steps.length - 1
                  ? 0
                  : 10,
            ),

            child: Row(
              crossAxisAlignment:
              CrossAxisAlignment.start,

              children: [
                Container(
                  width: 26,
                  height: 26,

                  decoration: BoxDecoration(
                    color: context.nutriPrimary,

                    shape: BoxShape.circle,
                  ),

                  alignment: Alignment.center,

                  child: Text(
                    numberFormat.format(index + 1),

                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,

                      color:
                      context.nutriOnPrimary,
                    ),
                  ),
                ),

                const SizedBox(width: 10),

                Expanded(
                  child: Text(
                    RecipeLocalization.step(
                      l10n,
                      recipe.id,
                      recipe.steps[index],
                    ),

                    textAlign: TextAlign.start,

                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w400,

                      color:
                      context.nutriTextPrimary,
                    ),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  // ==========================================================
  // Accepted recipe content.
  // ==========================================================

  Widget _buildRecipeContent(
      BuildContext context,
      RecipeDetailsState state,
      RecipeEntity recipe,
      ) {
    final l10n = AppLocalizations.of(context);

    final locale =
    Localizations.localeOf(context).toString();

    final numberFormat =
    NumberFormat.decimalPattern(locale);

    final ratingFormat =
    NumberFormat('0.0', locale);

    final displayTitle =
    RecipeLocalization.title(
      l10n,
      recipe.id,
      recipe.title,
    );

    return SingleChildScrollView(
      key: ValueKey(
        'recipe_details_${recipe.id}',
      ),

      padding: const EdgeInsets.fromLTRB(
        20,
        12,
        20,
        28,
      ),

      child: Column(
        crossAxisAlignment:
        CrossAxisAlignment.start,

        children: [
          _buildRecipeHero(
            context,
            recipe,
          ),

          const SizedBox(height: 10),

          _buildRecipeBadges(
            context,
            recipe,
            ratingFormat,
          ),

          const SizedBox(height: 10),

          Semantics(
            header: true,

            child: Text(
              displayTitle,

              textAlign: TextAlign.start,

              style: TextStyle(
                fontSize: 24,
                fontWeight: FontWeight.w800,
                color: context.nutriTextPrimary,
              ),
            ),
          ),

          const SizedBox(height: 10),

          _buildNutritionStats(
            context,
            recipe,
            numberFormat,
          ),

          const SizedBox(height: 10),

          _buildSectionHeading(
            context,
            l10n.ingredients,
          ),

          const SizedBox(height: 10),

          _buildIngredients(
            context,
            recipe,
          ),

          const SizedBox(height: 10),

          _buildSectionHeading(
            context,
            l10n.steps,
          ),

          const SizedBox(height: 10),

          _buildPreparationSteps(
            context,
            recipe,
            numberFormat,
          ),

          const SizedBox(height: 12),

          // Operation errors remain visible even after
          // temporary notifications disappear.

          ..._buildOperationFeedback(
            context,
            state,
          ),

          _buildRecipeActions(
            context,
            state,
            recipe,
          ),
        ],
      ),
    );
  }

  // ==========================================================
  // Lifecycle cleanup.
  // ==========================================================

  @override
  void dispose() {
    _sessionInvalidated = true;

    _interactionRevision++;

    // The local ScaffoldMessenger is disposed together
    // with this screen. Do not access BuildContext here.

    super.dispose();
  }

  // ==========================================================
  // Protected main screen.
  // ==========================================================

  @override
  Widget build(BuildContext context) {
    return ScaffoldMessenger(
      key: _messengerKey,

      child: Scaffold(
        backgroundColor:
        context.nutriBackground,

        body: SafeArea(
          child: BlocConsumer<
              RecipeDetailsCubit,
              RecipeDetailsState>(
            listenWhen: (previous, current) =>
            previous.isSessionInvalid !=
                current.isSessionInvalid,

            listener: (_, state) =>
                _onStateChanged(state),

            builder: (context, state) {
              // ============================================
              // Authentication errors take precedence
              // over every loading and content state.
              // ============================================

              if (_sessionInvalidated ||
                  state.isSessionInvalid) {
                // Handle an invalid session emitted before
                // BlocConsumer started listening.

                if (!_sessionInvalidated) {
                  WidgetsBinding.instance
                      .addPostFrameCallback((_) {
                    if (mounted &&
                        !_sessionInvalidated) {
                      _invalidateLocalSession();
                    }
                  });
                }

                return _buildInvalidSession(
                  context,
                  state,
                );
              }

              // ============================================
              // Recipe loading.
              // ============================================

              if (state.isLoading &&
                  state.recipe == null) {
                return const Padding(
                  padding: EdgeInsets.all(20),

                  child: NutriLoadingState(),
                );
              }

              final recipe = state.recipe;

              // ============================================
              // Missing or invalid recipe identity.
              // ============================================

              if (recipe == null ||
                  !state.hasValidRecipe ||
                  recipe.id != widget.recipeId) {
                return _buildLoadFailure(
                  context,
                  state,
                );
              }

              // ============================================
              // Display only the accepted recipe.
              // ============================================

              return _buildRecipeContent(
                context,
                state,
                recipe,
              );
            },
          ),
        ),
      ),
    );
  }
}

// ============================================================
// Reusable recipe loading failure and session status presentation.
// ============================================================

class _RecipeStatusView extends StatelessWidget {
  final IconData icon;

  final String title;

  final String message;

  final Color color;

  final String? retryLabel;

  final VoidCallback? onRetry;

  final String backLabel;

  final VoidCallback? onGoBack;

  const _RecipeStatusView({
    required this.icon,
    required this.title,
    required this.message,
    required this.color,
    this.retryLabel,
    this.onRetry,
    required this.backLabel,
    required this.onGoBack,
  });

  @override
  Widget build(BuildContext context) {
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),

        child: ConstrainedBox(
          constraints: const BoxConstraints(
            maxWidth: 400,
          ),

          child: Column(
            mainAxisSize: MainAxisSize.min,

            children: [
              Container(
                width: 80,
                height: 80,

                decoration: BoxDecoration(
                  color: color.withValues(
                    alpha: 0.10,
                  ),

                  shape: BoxShape.circle,
                ),

                child: Icon(
                  icon,
                  color: color,
                  size: 38,
                ),
              ),

              const SizedBox(height: 20),

              Semantics(
                header: true,
                liveRegion: true,

                child: Text(
                  title,

                  textAlign: TextAlign.center,

                  style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w800,
                    color:
                    context.nutriTextPrimary,
                  ),
                ),
              ),

              const SizedBox(height: 10),

              Text(
                message,

                textAlign: TextAlign.center,

                style: TextStyle(
                  fontSize: 14,
                  height: 1.5,
                  color:
                  context.nutriTextSecondary,
                ),
              ),

              if (onRetry != null &&
                  retryLabel != null) ...[
                const SizedBox(height: 24),

                SizedBox(
                  width: double.infinity,

                  child: NutriPrimaryButton(
                    label: retryLabel!,
                    onPressed: onRetry,
                  ),
                ),
              ],

              if (onGoBack != null) ...[
                const SizedBox(height: 12),

                SizedBox(
                  width: double.infinity,

                  child: NutriSecondaryButton(
                    label: backLabel,
                    onPressed: onGoBack,
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

// ============================================================
// Persistent operation notice.
//
// No automatic write retry is exposed here.
// ============================================================

class _RecipeOperationNotice
    extends StatelessWidget {
  final IconData icon;

  final String title;

  final String message;

  const _RecipeOperationNotice({
    required this.icon,
    required this.title,
    required this.message,
  });

  @override
  Widget build(BuildContext context) {
    return Semantics(
      liveRegion: true,

      child: Container(
        width: double.infinity,

        padding: const EdgeInsets.all(14),

        decoration: BoxDecoration(
          color: AppColors.error.withValues(
            alpha: 0.07,
          ),

          borderRadius:
          BorderRadius.circular(14),

          border: Border.all(
            color: AppColors.error.withValues(
              alpha: 0.25,
            ),
          ),
        ),

        child: Row(
          crossAxisAlignment:
          CrossAxisAlignment.start,

          children: [
            Icon(
              icon,
              color: AppColors.error,
              size: 21,
            ),

            const SizedBox(width: 10),

            Expanded(
              child: Column(
                crossAxisAlignment:
                CrossAxisAlignment.start,

                children: [
                  Text(
                    title,

                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,

                      color:
                      context.nutriTextPrimary,
                    ),
                  ),

                  const SizedBox(height: 5),

                  Text(
                    message,

                    style: TextStyle(
                      fontSize: 12,
                      height: 1.4,

                      color:
                      context.nutriTextSecondary,
                    ),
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
