
import 'package:nutrivision/features/ai/domain/entities/meal_plan_entity.dart';
import 'package:nutrivision/features/ai/domain/failures/nutri_ai_failure.dart';
import 'package:nutrivision/features/recommendations/domain/entities/recipe_entity.dart';

// ==========================================================
// General AI operation status.
// ==========================================================

enum NutriAiStatus {
  initial,
  loading,
  success,
  failure,
}

// ==========================================================
// Planned recipe synchronization status.
// ==========================================================

enum PlannedRecipesStatus {
  checking,
  confirmed,
  unknown,
}

// ==========================================================
// Chat message.
// ==========================================================

class ChatMessage {
  final String text;

  final bool isUser;

  const ChatMessage({
    required this.text,
    required this.isUser,
  });
}

// ==========================================================
// NutriAI presentation state.
// ==========================================================

class NutriAiState {
  final NutriAiStatus status;

  final List<ChatMessage> messages;

  final MealPlanEntity? plan;

  final List<RecipeEntity> recommendations;

  // ========================================================
  // Recommendation operations.
  // ========================================================

  final String? addingRecipeId;

  final String? swappingRecipeId;

  final Set<String> addedRecipeIds;

  final PlannedRecipesStatus plannedRecipesStatus;

  // ========================================================
  // Meal plan operations.
  // ========================================================

  final bool swappingMeal;

  final int? swappingDayNumber;

  final String? swappingMealType;

  final bool savingPlan;

  final bool planSaved;

  // A save attempt may have reached the server even
  // when its completion could not be confirmed.

  final bool planSaveAttempted;

  // ========================================================
  // Typed failures.
  //
  // Keep operation-specific failures independent so
  // ordinary failures do not discard accepted content.
  // ========================================================

  final NutriAiFailure? failure;

  final NutriAiFailure? planOperationFailure;

  final NutriAiFailure? recommendationOperationFailure;

  // ========================================================
  // Legacy error messages.
  //
  // Preserved temporarily for existing screens and tests.
  // Typed failures take precedence when available.
  // ========================================================

  final String? _errorMessage;

  final String? _planOperationError;

  const NutriAiState({
    this.status = NutriAiStatus.initial,
    this.messages = const [],
    this.plan,
    this.recommendations = const [],
    this.addingRecipeId,
    this.swappingRecipeId,
    this.addedRecipeIds = const <String>{},
    this.plannedRecipesStatus =
        PlannedRecipesStatus.confirmed,
    this.swappingMeal = false,
    this.swappingDayNumber,
    this.swappingMealType,
    this.savingPlan = false,
    this.planSaved = false,
    this.planSaveAttempted = false,

    // Typed failures.

    this.failure,
    this.planOperationFailure,
    this.recommendationOperationFailure,

    // Legacy compatibility.

    String? errorMessage,
    String? planOperationError,
  })  :
  // ignore: prefer_initializing_formals
        _errorMessage = errorMessage,
  // ignore: prefer_initializing_formals
        _planOperationError = planOperationError;

  // ==========================================================
  // Safe error messages.
  //
  // Existing UI callers can continue reading the old
  // getters while typed failure integration is completed.
  // ==========================================================

  String? get errorMessage =>
      failure?.message ?? _errorMessage;

  String? get planOperationError =>
      planOperationFailure?.message ??
          _planOperationError;

  String? get recommendationOperationError =>
      recommendationOperationFailure?.message;

  // ==========================================================
  // Session invalidation.
  //
  // Typed session failures take precedence over
  // ordinary operation availability.
  //
  // Legacy string checks are temporary compatibility
  // fallbacks until all producers have been migrated.
  // ==========================================================

  bool get isSessionInvalid =>
      (failure?.invalidatesSession ?? false) ||
          (planOperationFailure?.invalidatesSession ?? false) ||
          (recommendationOperationFailure?.invalidatesSession ??
              false) ||
          _errorMessage == 'Authentication session changed.' ||
          _errorMessage == 'An authenticated session is required.' ||
          _planOperationError ==
              'Authentication session changed.' ||
          _planOperationError ==
              'An authenticated session is required.';

  bool get requiresAuthentication =>
      isSessionInvalid;

  // ==========================================================
  // Typed failure availability.
  // ==========================================================

  bool get hasFailure => failure != null;

  bool get hasPlanOperationFailure =>
      planOperationFailure != null;

  bool get hasRecommendationOperationFailure =>
      recommendationOperationFailure != null;

  bool get hasRecommendationOperationError =>
      recommendationOperationError?.trim().isNotEmpty ??
          false;

  // ==========================================================
  // General operation status.
  // ==========================================================

  bool get isLoading =>
      status == NutriAiStatus.loading;

  bool get isInitial =>
      status == NutriAiStatus.initial;

  bool get isSuccess =>
      status == NutriAiStatus.success;

  bool get isFailure =>
      status == NutriAiStatus.failure;

  bool get isAddingRecommendation =>
      addingRecipeId != null;

  bool get isSwappingRecommendation =>
      swappingRecipeId != null;

  bool get isSwappingPlannedMealOperation =>
      swappingMeal ||
          swappingDayNumber != null ||
          swappingMealType != null;

  bool get isBusy =>
      isLoading ||
          isAddingRecommendation ||
          isSwappingRecommendation ||
          isSwappingPlannedMealOperation ||
          savingPlan;

  // ==========================================================
  // Chat state.
  // ==========================================================

  bool get hasMessages =>
      messages.isNotEmpty;

  bool get canRetryChat {
    if (isSessionInvalid ||
        isBusy ||
        !isFailure ||
        messages.isEmpty ||
        !messages.last.isUser) {
      return false;
    }

    final currentFailure = failure;

    // Preserve existing behavior for legacy callers.

    if (currentFailure == null) {
      return true;
    }

    // Do not retry unrelated or non-retryable failures.

    return currentFailure.operation ==
        NutriAiOperation.chat &&
        currentFailure.isRetryable;
  }

  bool get canSendMessage =>
      !isSessionInvalid && !isBusy;

  // ==========================================================
  // Recommendations state.
  // ==========================================================

  bool get hasRecommendations =>
      recommendations.isNotEmpty;

  bool get hasEmptyRecommendations =>
      isSuccess && recommendations.isEmpty;

  bool get isCheckingPlannedRecipes =>
      plannedRecipesStatus ==
          PlannedRecipesStatus.checking;

  bool get isPlannedRecipesStatusUnknown =>
      plannedRecipesStatus ==
          PlannedRecipesStatus.unknown;

  bool get hasConfirmedPlannedRecipes =>
      plannedRecipesStatus ==
          PlannedRecipesStatus.confirmed;

  bool isAddingRecipe(
      String recipeId,
      ) =>
      addingRecipeId == recipeId;

  bool isSwappingRecipe(
      String recipeId,
      ) =>
      swappingRecipeId == recipeId;

  bool isRecipeAdded(
      String recipeId,
      ) {
    return hasConfirmedPlannedRecipes &&
        addedRecipeIds.contains(recipeId);
  }

  bool canAddRecipe(
      String recipeId,
      ) {
    return !isSessionInvalid &&
        !isBusy &&
        hasConfirmedPlannedRecipes &&
        recipeId.trim().isNotEmpty &&
        !isRecipeAdded(recipeId) &&
        recommendations.any(
              (recipe) => recipe.id == recipeId,
        );
  }

  bool canSwapRecipe(
      String recipeId,
      ) {
    return !isSessionInvalid &&
        !isBusy &&
        recipeId.trim().isNotEmpty &&
        recommendations.any(
              (recipe) => recipe.id == recipeId,
        );
  }

  // ==========================================================
  // Meal plan structure.
  // ==========================================================

  bool get hasPlan =>
      plan != null;

  bool get hasPlanMeals =>
      plan?.hasMeals ?? false;

  bool get hasValidPlan =>
      plan?.isValid ?? false;

  int get planDayCount =>
      plan?.dayCount ?? 0;

  int get planMealCount =>
      plan?.mealCount ?? 0;

  // ==========================================================
  // Meal plan generation.
  // ==========================================================

  bool get canGeneratePlan =>
      !isSessionInvalid && !isBusy;

  bool get isGeneratingPlan =>
      isLoading;

  // ==========================================================
  // Meal plan revision identity.
  //
  // Once a save has been attempted, the existing plan ID
  // must not be reused for modified content.
  // ==========================================================

  bool get requiresNewPlanIdentity =>
      hasPlan &&
          (planSaved || planSaveAttempted);

  bool get isPlanDraft =>
      hasPlan && !planSaved;

  bool get hasUnconfirmedPlanSave =>
      hasPlan &&
          planSaveAttempted &&
          !planSaved &&
          !savingPlan;

  // ==========================================================
  // Meal plan lookup.
  // ==========================================================

  static String normalizeMealType(
      String type,
      ) {
    final normalized =
    type.trim().toLowerCase();

    return normalized == 'snacks'
        ? 'snack'
        : normalized;
  }

  PlannedDay? getPlannedDay(
      int dayNumber,
      ) {
    if (dayNumber <= 0) {
      return null;
    }

    return plan?.getDay(
      dayNumber,
    );
  }

  PlannedMeal? getPlannedMeal({
    required int dayNumber,
    required String mealType,
  }) {
    final day = getPlannedDay(
      dayNumber,
    );

    if (day == null) {
      return null;
    }

    final normalized =
    normalizeMealType(mealType);

    if (normalized.isEmpty) {
      return null;
    }

    for (final meal in day.meals) {
      if (meal.normalizedType == normalized) {
        return meal;
      }
    }

    return null;
  }

  // ==========================================================
  // Legacy meal swap availability.
  // ==========================================================

  bool get canSwapMeal =>
      !isSessionInvalid &&
          !isBusy &&
          hasValidPlan &&
          (plan?.days.isNotEmpty ?? false) &&
          plan!.days.first.meals.isNotEmpty;

  // ==========================================================
  // Targeted meal swap availability.
  // ==========================================================

  bool canSwapPlannedMeal({
    required int dayNumber,
    required String mealType,
  }) {
    if (isSessionInvalid ||
        isBusy ||
        !hasValidPlan ||
        dayNumber <= 0) {
      return false;
    }

    final meal = getPlannedMeal(
      dayNumber: dayNumber,
      mealType: mealType,
    );

    return meal != null &&
        meal.isValid;
  }

  // ==========================================================
  // Targeted meal loading feedback.
  // ==========================================================

  bool isSwappingPlannedMeal({
    required int dayNumber,
    required String mealType,
  }) {
    if (!isSwappingPlannedMealOperation ||
        swappingDayNumber == null ||
        swappingMealType == null) {
      return false;
    }

    return swappingDayNumber == dayNumber &&
        normalizeMealType(swappingMealType!) ==
            normalizeMealType(mealType);
  }

  // ==========================================================
  // Meal plan saving.
  // ==========================================================

  bool get canSavePlan =>
      !isSessionInvalid &&
          !isBusy &&
          hasValidPlan &&
          hasPlanMeals &&
          !planSaved;

  // ==========================================================
  // Meal plan operation feedback.
  // ==========================================================

  bool get hasPlanOperationError =>
      planOperationError?.trim().isNotEmpty ??
          false;

  // ==========================================================
  // Copy state.
  //
  // Typed and legacy errors are replaced or cleared
  // together to prevent stale error messages.
  // ==========================================================

  NutriAiState copyWith({
    NutriAiStatus? status,

    List<ChatMessage>? messages,

    MealPlanEntity? plan,
    bool clearPlan = false,

    List<RecipeEntity>? recommendations,

    String? addingRecipeId,
    bool clearAdding = false,

    String? swappingRecipeId,
    bool clearSwappingRecipe = false,

    Set<String>? addedRecipeIds,

    PlannedRecipesStatus? plannedRecipesStatus,

    bool? swappingMeal,

    int? swappingDayNumber,

    String? swappingMealType,

    bool clearSwapping = false,

    bool? savingPlan,
    bool clearSaving = false,

    bool? planSaved,

    bool? planSaveAttempted,

    // ======================================================
    // General typed failure and legacy error.
    // ======================================================

    NutriAiFailure? failure,

    String? errorMessage,

    bool clearError = false,

    // ======================================================
    // Dedicated meal plan operation failure.
    // ======================================================

    NutriAiFailure? planOperationFailure,

    String? planOperationError,

    bool clearPlanOperationError = false,

    // ======================================================
    // Dedicated recommendation operation failure.
    // ======================================================

    NutriAiFailure? recommendationOperationFailure,

    bool clearRecommendationOperationError = false,
  }) {
    // ========================================================
    // Resolve plan removal and operation resets.
    // ========================================================

    final nextPlan = clearPlan
        ? null
        : (plan ?? this.plan);

    final removingPlan = clearPlan;

    final resetSwap =
        clearSwapping ||
            removingPlan ||
            swappingMeal == false;

    final resetSave =
        clearSaving ||
            removingPlan;

    final resetPlanError =
        clearPlanOperationError ||
            removingPlan;

    // ========================================================
    // Resolve general typed failure.
    //
    // An explicitly supplied legacy message replaces
    // an older typed failure when no new failure is supplied.
    // ========================================================

    final nextFailure = clearError
        ? null
        : failure ??
        (errorMessage != null
            ? null
            : this.failure);

    // ========================================================
    // Resolve general legacy error.
    //
    // Never retain an old legacy message when replacing
    // it with a new typed failure.
    // ========================================================

    final nextErrorMessage = clearError
        ? null
        : failure != null
        ? null
        : errorMessage ?? _errorMessage;

    // ========================================================
    // Resolve typed meal plan operation failure.
    // ========================================================

    final nextPlanOperationFailure = resetPlanError
        ? null
        : planOperationFailure ??
        (planOperationError != null
            ? null
            : this.planOperationFailure);

    // ========================================================
    // Resolve legacy meal plan operation error.
    // ========================================================

    final nextPlanOperationError = resetPlanError
        ? null
        : planOperationFailure != null
        ? null
        : planOperationError ??
        _planOperationError;

    // ========================================================
    // Resolve recommendation operation failure.
    // ========================================================

    final nextRecommendationOperationFailure =
    clearRecommendationOperationError
        ? null
        : recommendationOperationFailure ??
        this.recommendationOperationFailure;

    // ========================================================
    // Build the next immutable state.
    // ========================================================

    return NutriAiState(
      status: status ?? this.status,

      messages: messages == null
          ? this.messages
          : List<ChatMessage>.unmodifiable(
        messages,
      ),

      plan: nextPlan,

      recommendations: recommendations == null
          ? this.recommendations
          : List<RecipeEntity>.unmodifiable(
        recommendations,
      ),

      // ======================================================
      // Recommendation operation state.
      // ======================================================

      addingRecipeId: clearAdding
          ? null
          : addingRecipeId ??
          this.addingRecipeId,

      swappingRecipeId: clearSwappingRecipe
          ? null
          : swappingRecipeId ??
          this.swappingRecipeId,

      addedRecipeIds: addedRecipeIds == null
          ? this.addedRecipeIds
          : Set<String>.unmodifiable(
        addedRecipeIds,
      ),

      plannedRecipesStatus:
      plannedRecipesStatus ??
          this.plannedRecipesStatus,

      // ======================================================
      // Planned meal swap state.
      // ======================================================

      swappingMeal: resetSwap
          ? false
          : swappingMeal ??
          this.swappingMeal,

      swappingDayNumber: resetSwap
          ? null
          : swappingDayNumber ??
          this.swappingDayNumber,

      swappingMealType: resetSwap
          ? null
          : swappingMealType == null
          ? this.swappingMealType
          : normalizeMealType(
        swappingMealType,
      ),

      // ======================================================
      // Plan persistence state.
      // ======================================================

      savingPlan: resetSave
          ? false
          : savingPlan ??
          this.savingPlan,

      planSaved: removingPlan
          ? false
          : planSaved ??
          this.planSaved,

      planSaveAttempted: removingPlan
          ? false
          : planSaveAttempted ??
          this.planSaveAttempted,

      // ======================================================
      // Typed failures.
      // ======================================================

      failure: nextFailure,

      planOperationFailure:
      nextPlanOperationFailure,

      recommendationOperationFailure:
      nextRecommendationOperationFailure,

      // ======================================================
      // Legacy compatibility messages.
      // ======================================================

      errorMessage: nextErrorMessage,

      planOperationError:
      nextPlanOperationError,
    );
  }
}
