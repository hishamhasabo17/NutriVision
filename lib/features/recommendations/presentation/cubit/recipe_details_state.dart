
import 'package:nutrivision/features/ai/domain/failures/nutri_ai_failure.dart';
import 'package:nutrivision/features/recommendations/domain/entities/recipe_entity.dart';

// ==========================================================
// Planned recipe synchronization status.
// ==========================================================

enum PlannedRecipeCheckStatus {
  checking,
  confirmed,
  unknown,
}

// ==========================================================
// Favorite synchronization status.
// ==========================================================

enum RecipeFavoriteCheckStatus {
  checking,
  confirmed,
  unknown,
}

// ==========================================================
// Recipe details presentation state.
// ==========================================================

class RecipeDetailsState {
  // ========================================================
  // Recipe loading.
  // ========================================================

  final bool isLoading;

  final RecipeEntity? recipe;

  final bool isRecipeUnavailable;

  // ========================================================
  // Authentication session protection.
  // ========================================================

  final bool sessionInvalidated;

  // ========================================================
  // Meal plan operations.
  // ========================================================

  final bool isAddingToMealPlan;

  final bool isAddedToMealPlan;

  final PlannedRecipeCheckStatus plannedRecipeStatus;

  // ========================================================
  // Favorite operations.
  // ========================================================

  final bool isSaved;

  final bool isTogglingFavorite;

  final RecipeFavoriteCheckStatus favoriteStatus;

  // ========================================================
  // Independent typed failure channels.
  // ========================================================

  final NutriAiFailure? failure;

  final NutriAiFailure? favoriteFailure;

  final NutriAiFailure? mealPlanFailure;

  // ========================================================
  // Legacy compatibility.
  //
  // Preserve existing callers until Cubit and UI migration
  // have been completed.
  // ========================================================

  final String? legacyErrorMessage;

  const RecipeDetailsState({
    this.isLoading = false,

    this.recipe,

    this.isRecipeUnavailable = false,

    this.sessionInvalidated = false,

    this.isAddingToMealPlan = false,

    this.isAddedToMealPlan = false,

    this.plannedRecipeStatus =
        PlannedRecipeCheckStatus.confirmed,

    this.isSaved = false,

    this.isTogglingFavorite = false,

    this.favoriteStatus =
        RecipeFavoriteCheckStatus.confirmed,

    this.failure,

    this.favoriteFailure,

    this.mealPlanFailure,

    String? errorMessage,

    this.legacyErrorMessage,
  }) : assert(
  errorMessage == null ||
      legacyErrorMessage == null,
  ),
        _compatibilityErrorMessage = errorMessage;

  final String? _compatibilityErrorMessage;

  // ==========================================================
  // Compatibility error message.
  //
  // Typed failures take precedence over legacy messages.
  // ==========================================================

  String? get errorMessage =>
      failure?.message ??
          mealPlanFailure?.message ??
          favoriteFailure?.message ??
          legacyErrorMessage ??
          _compatibilityErrorMessage;

  // ==========================================================
  // Authentication and session availability.
  // ==========================================================

  bool get isSessionInvalid =>
      sessionInvalidated ||
          (failure?.invalidatesSession ?? false) ||
          (favoriteFailure?.invalidatesSession ?? false) ||
          (mealPlanFailure?.invalidatesSession ?? false);

  bool get requiresAuthentication =>
      isSessionInvalid;

  // ==========================================================
  // Recipe availability.
  // ==========================================================

  bool get hasRecipe =>
      recipe != null &&
          !isSessionInvalid;

  bool get hasValidRecipe =>
      hasRecipe &&
          !isRecipeUnavailable &&
          recipe!.id.trim().isNotEmpty;

  // ==========================================================
  // Combined operation status.
  // ==========================================================

  bool get isBusy =>
      isLoading ||
          isAddingToMealPlan ||
          isTogglingFavorite;

  // ==========================================================
  // General recipe loading failure.
  // ==========================================================

  bool get hasFailure =>
      failure != null;

  bool get canRetryRecipe {
    if (isSessionInvalid || isBusy) {
      return false;
    }

    final currentFailure = failure;

    if (currentFailure == null) {
      return true;
    }

    return currentFailure.operation ==
        NutriAiOperation.recipeDetails &&
        currentFailure.isRetryable;
  }

  // ==========================================================
  // Planned recipe synchronization.
  // ==========================================================

  bool get isCheckingMealPlan =>
      plannedRecipeStatus ==
          PlannedRecipeCheckStatus.checking;

  bool get isMealPlanStatusUnknown =>
      plannedRecipeStatus ==
          PlannedRecipeCheckStatus.unknown;

  bool get hasConfirmedMealPlanStatus =>
      plannedRecipeStatus ==
          PlannedRecipeCheckStatus.confirmed;

  bool get hasConfirmedMealPlanAddition =>
      !isSessionInvalid &&
          hasConfirmedMealPlanStatus &&
          isAddedToMealPlan;

  bool get hasMealPlanFailure =>
      mealPlanFailure != null;

  // ==========================================================
  // Meal plan operation availability.
  // ==========================================================

  bool get canAddToMealPlan =>
      !isSessionInvalid &&
          !isBusy &&
          hasValidRecipe &&
          !isAddedToMealPlan &&
          hasConfirmedMealPlanStatus;

  bool get canRefreshMealPlanStatus {
    if (isSessionInvalid ||
        isBusy ||
        !hasValidRecipe ||
        !isMealPlanStatusUnknown) {
      return false;
    }

    final currentFailure = mealPlanFailure;

    if (currentFailure?.operation ==
        NutriAiOperation.syncPlannedRecipes) {
      return currentFailure!.isRetryable;
    }

    return true;
  }

  // ==========================================================
  // Favorite synchronization.
  // ==========================================================

  bool get isCheckingFavorite =>
      favoriteStatus ==
          RecipeFavoriteCheckStatus.checking;

  bool get isFavoriteStatusUnknown =>
      favoriteStatus ==
          RecipeFavoriteCheckStatus.unknown;

  bool get hasConfirmedFavoriteStatus =>
      favoriteStatus ==
          RecipeFavoriteCheckStatus.confirmed;

  bool get isConfirmedSaved =>
      !isSessionInvalid &&
          hasConfirmedFavoriteStatus &&
          isSaved;

  bool get hasFavoriteFailure =>
      favoriteFailure != null;

  // ==========================================================
  // Favorite operation availability.
  // ==========================================================

  bool get canToggleFavorite =>
      !isSessionInvalid &&
          !isBusy &&
          hasValidRecipe &&
          hasConfirmedFavoriteStatus;

  bool get canRefreshFavoriteStatus =>
      !isSessionInvalid &&
          !isBusy &&
          hasValidRecipe &&
          isFavoriteStatusUnknown;

  // ==========================================================
  // Create an invalidated state without retaining
  // any recipe or account-owned information.
  // ==========================================================

  factory RecipeDetailsState.invalidated({
    NutriAiFailure? failure,
  }) {
    final sessionFailure =
    failure != null &&
        failure.invalidatesSession
        ? failure
        : const NutriAiFailure(
      type: NutriAiFailureType.sessionChanged,
      operation: NutriAiOperation.recipeDetails,
    );

    return RecipeDetailsState(
      sessionInvalidated: true,

      isLoading: false,

      recipe: null,

      isRecipeUnavailable: false,

      isAddingToMealPlan: false,

      isAddedToMealPlan: false,

      plannedRecipeStatus:
      PlannedRecipeCheckStatus.unknown,

      isSaved: false,

      isTogglingFavorite: false,

      favoriteStatus:
      RecipeFavoriteCheckStatus.unknown,

      failure: sessionFailure,
    );
  }

  // ==========================================================
  // Copy state.
  //
  // Keep failure channels independent.
  // Never accidentally erase unrelated operation failures.
  // ==========================================================

  RecipeDetailsState copyWith({
    // ======================================================
    // Recipe data.
    // ======================================================

    bool? isLoading,

    RecipeEntity? recipe,

    bool clearRecipe = false,

    bool? isRecipeUnavailable,

    // ======================================================
    // Authentication session.
    // ======================================================

    bool? sessionInvalidated,

    // ======================================================
    // Meal plan operations.
    // ======================================================

    bool? isAddingToMealPlan,

    bool? isAddedToMealPlan,

    PlannedRecipeCheckStatus? plannedRecipeStatus,

    // ======================================================
    // Favorite operations.
    // ======================================================

    bool? isSaved,

    bool? isTogglingFavorite,

    RecipeFavoriteCheckStatus? favoriteStatus,

    // ======================================================
    // General failure.
    // ======================================================

    NutriAiFailure? failure,

    String? errorMessage,

    bool clearError = false,

    // ======================================================
    // Favorite operation failure.
    // ======================================================

    NutriAiFailure? favoriteFailure,

    bool clearFavoriteFailure = false,

    // ======================================================
    // Meal plan operation failure.
    // ======================================================

    NutriAiFailure? mealPlanFailure,

    bool clearMealPlanFailure = false,
  }) {
    // ========================================================
    // Session invalidation is permanent for this state.
    //
    // Never allow an invalidated state to adopt
    // another session through copyWith.
    // ========================================================

    NutriAiFailure? sessionFailure;

    for (final candidate in [
      this.failure,
      this.favoriteFailure,
      this.mealPlanFailure,
      failure,
      favoriteFailure,
      mealPlanFailure,
    ]) {
      if (candidate?.invalidatesSession ?? false) {
        sessionFailure = candidate;

        break;
      }
    }

    if (isSessionInvalid ||
        sessionInvalidated == true ||
        sessionFailure != null) {
      return RecipeDetailsState.invalidated(
        failure: sessionFailure,
      );
    }

    // ========================================================
    // Resolve recipe ownership.
    //
    // Removing or replacing a recipe must reset
    // operation state associated with the old recipe.
    // ========================================================

    final nextRecipe = clearRecipe
        ? null
        : recipe ?? this.recipe;

    final recipeChanged =
        clearRecipe ||
            (recipe != null &&
                recipe.id != this.recipe?.id);

    // ========================================================
    // Resolve the general typed failure.
    // ========================================================

    final nextFailure = clearError
        ? null
        : failure ??
        (errorMessage != null
            ? null
            : this.failure);

    // ========================================================
    // Resolve legacy compatibility error.
    // ========================================================

    final nextLegacyError = clearError
        ? null
        : failure != null
        ? null
        : errorMessage ??
        legacyErrorMessage ??
        _compatibilityErrorMessage;

    // ========================================================
    // Resolve favorite-specific failure.
    // ========================================================

    final nextFavoriteFailure =
    clearFavoriteFailure
        ? null
        : favoriteFailure ??
        (recipeChanged
            ? null
            : this.favoriteFailure);

    // ========================================================
    // Resolve meal plan-specific failure.
    // ========================================================

    final nextMealPlanFailure =
    clearMealPlanFailure
        ? null
        : mealPlanFailure ??
        (recipeChanged
            ? null
            : this.mealPlanFailure);

    // ========================================================
    // Build the next state.
    // ========================================================

    return RecipeDetailsState(
      // ======================================================
      // Recipe data.
      // ======================================================

      isLoading:
      isLoading ?? this.isLoading,

      recipe: nextRecipe,

      isRecipeUnavailable:
      isRecipeUnavailable ??
          (recipeChanged
              ? false
              : this.isRecipeUnavailable),

      sessionInvalidated: false,

      // ======================================================
      // Meal plan status.
      // ======================================================

      isAddingToMealPlan: clearRecipe
          ? false
          : isAddingToMealPlan ??
          (recipeChanged
              ? false
              : this.isAddingToMealPlan),

      isAddedToMealPlan: clearRecipe
          ? false
          : isAddedToMealPlan ??
          (recipeChanged
              ? false
              : this.isAddedToMealPlan),

      plannedRecipeStatus: clearRecipe
          ? PlannedRecipeCheckStatus.unknown
          : plannedRecipeStatus ??
          (recipeChanged
              ? PlannedRecipeCheckStatus.checking
              : this.plannedRecipeStatus),

      // ======================================================
      // Favorite status.
      // ======================================================

      isSaved: clearRecipe
          ? false
          : isSaved ??
          (recipeChanged
              ? false
              : this.isSaved),

      isTogglingFavorite: clearRecipe
          ? false
          : isTogglingFavorite ??
          (recipeChanged
              ? false
              : this.isTogglingFavorite),

      favoriteStatus: clearRecipe
          ? RecipeFavoriteCheckStatus.unknown
          : favoriteStatus ??
          (recipeChanged
              ? RecipeFavoriteCheckStatus.checking
              : this.favoriteStatus),

      // ======================================================
      // Independent typed failures.
      // ======================================================

      failure: nextFailure,

      favoriteFailure: nextFavoriteFailure,

      mealPlanFailure: nextMealPlanFailure,

      legacyErrorMessage: nextLegacyError,
    );
  }
}
