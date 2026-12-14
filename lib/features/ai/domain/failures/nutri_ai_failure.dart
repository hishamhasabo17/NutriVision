
import 'dart:async';

import 'package:nutrivision/core/services/auth_session_service.dart';

// ==========================================================
// NutriAI failure categories.
//
// Classification remains independent of display messages
// and localization.
// ==========================================================

enum NutriAiFailureType {
  sessionChanged,
  authenticationRequired,
  network,
  timeout,
  invalidInput,
  invalidResponse,
  noAlternatives,
  unsupportedOperation,
  persistence,
  unknown,
}

// ==========================================================
// NutriAI operation categories.
//
// Preserve all existing enum values for compatibility
// with presentation-layer exhaustive switches.
// ==========================================================

enum NutriAiOperation {
  authentication,
  chat,
  generatePlan,
  loadRecommendations,
  swapRecommendation,
  addRecommendation,
  swapPlannedMeal,
  savePlan,
  syncPlannedRecipes,
  recipeDetails,
  syncRecipeFavorite,
  toggleRecipeFavorite,
  loadSavedPlans,
}

// ==========================================================
// Failure recovery policy.
//
// Recovery does not always mean repeating the failed
// operation. Some operations require reconciliation
// before another mutation is allowed.
// ==========================================================

enum NutriAiRecoveryPolicy {
  retryOperation,
  reconcilePersistence,
  correctInput,
  changeRequest,
  reauthenticate,
  unavailable,
}

// ==========================================================
// Central operation classification.
//
// Keep operation classification in one place instead of
// duplicating operation lists across failure mappers.
// ==========================================================

extension NutriAiOperationClassification on NutriAiOperation {
  // ========================================================
  // Operations that may modify persisted account data.
  // ========================================================

  bool get isPersistenceOperation =>
      this == NutriAiOperation.savePlan ||
          this == NutriAiOperation.addRecommendation ||
          this == NutriAiOperation.toggleRecipeFavorite;

  // ========================================================
  // Operations that synchronize persisted account status.
  //
  // These operations do not intentionally repeat a
  // previous persistence mutation.
  // ========================================================

  bool get isSynchronizationOperation =>
      this == NutriAiOperation.syncPlannedRecipes ||
          this == NutriAiOperation.syncRecipeFavorite;

  // ========================================================
  // Storage-related operations.
  //
  // Reading saved meal plans is a storage operation,
  // but it is not a persistence mutation.
  // ========================================================

  bool get isStorageOperation =>
      isPersistenceOperation ||
          isSynchronizationOperation ||
          this == NutriAiOperation.loadSavedPlans;

  // ========================================================
  // Meal plan operations.
  // ========================================================

  bool get isPlanOperation =>
      this == NutriAiOperation.generatePlan ||
          this == NutriAiOperation.swapPlannedMeal ||
          this == NutriAiOperation.savePlan ||
          this == NutriAiOperation.loadSavedPlans;

  // ========================================================
  // Recommendation operations.
  // ========================================================

  bool get isRecommendationOperation =>
      this == NutriAiOperation.loadRecommendations ||
          this == NutriAiOperation.swapRecommendation ||
          this == NutriAiOperation.addRecommendation;

  // ========================================================
  // Recipe details and favorite operations.
  // ========================================================

  bool get isRecipeOperation =>
      this == NutriAiOperation.recipeDetails ||
          this == NutriAiOperation.syncRecipeFavorite ||
          this == NutriAiOperation.toggleRecipeFavorite;

  bool get isFavoriteOperation =>
      this == NutriAiOperation.syncRecipeFavorite ||
          this == NutriAiOperation.toggleRecipeFavorite;

  // ========================================================
  // Favorite toggling is not an idempotent mutation.
  //
  // Repeating it may reverse the effect of an earlier
  // successfully committed toggle.
  // ========================================================

  bool get isNonIdempotentToggle =>
      this == NutriAiOperation.toggleRecipeFavorite;
}

// ==========================================================
// Immutable typed NutriAI failure.
//
// Never expose raw exceptions, prompts, generated
// responses, user identifiers or stack traces to the UI.
// ==========================================================

class NutriAiFailure implements Exception {
  final NutriAiFailureType type;

  final NutriAiOperation operation;

  const NutriAiFailure({
    required this.type,
    required this.operation,
  });

  // ========================================================
  // Session protection.
  // ========================================================

  bool get invalidatesSession =>
      type == NutriAiFailureType.sessionChanged ||
          type == NutriAiFailureType.authenticationRequired;

  // Preserve existing compatibility behavior.

  bool get requiresAuthentication =>
      invalidatesSession;

  bool get isSessionChanged =>
      type == NutriAiFailureType.sessionChanged;

  bool get isAuthenticationRequired =>
      type == NutriAiFailureType.authenticationRequired;

  // ========================================================
  // Operation classification.
  //
  // Delegate classification to the operation extension.
  // ========================================================

  bool get isPersistenceOperation =>
      operation.isPersistenceOperation;

  bool get isSynchronizationOperation =>
      operation.isSynchronizationOperation;

  bool get isStorageOperation =>
      operation.isStorageOperation;

  bool get isPlanOperation =>
      operation.isPlanOperation;

  bool get isRecommendationOperation =>
      operation.isRecommendationOperation;

  bool get isRecipeOperation =>
      operation.isRecipeOperation;

  bool get isFavoriteOperation =>
      operation.isFavoriteOperation;

  // ========================================================
  // Failure classification helpers.
  // ========================================================

  bool get isConnectivityFailure =>
      type == NutriAiFailureType.network ||
          type == NutriAiFailureType.timeout;

  bool get isValidationFailure =>
      type == NutriAiFailureType.invalidInput ||
          type == NutriAiFailureType.invalidResponse;

  bool get isPersistenceFailure =>
      type == NutriAiFailureType.persistence;

  bool get hasNoAlternatives =>
      type == NutriAiFailureType.noAlternatives;

  // ========================================================
  // Potentially uncertain persistence results.
  //
  // These failure categories do not establish whether
  // an attempted mutation was committed.
  //
  // The caller must additionally track whether the
  // persistence operation was actually started.
  // ========================================================

  bool get mayHaveUncertainPersistence {
    if (!isPersistenceOperation) {
      return false;
    }

    switch (type) {
      case NutriAiFailureType.network:
      case NutriAiFailureType.timeout:
      case NutriAiFailureType.invalidResponse:
      case NutriAiFailureType.persistence:
      case NutriAiFailureType.unknown:
        return true;

      case NutriAiFailureType.sessionChanged:
      case NutriAiFailureType.authenticationRequired:
      case NutriAiFailureType.invalidInput:
      case NutriAiFailureType.noAlternatives:
      case NutriAiFailureType.unsupportedOperation:
        return false;
    }
  }

  // ========================================================
  // Determine the appropriate recovery policy.
  //
  // Recovery depends on both the failure category
  // and the affected operation.
  // ========================================================

  NutriAiRecoveryPolicy get recoveryPolicy {
    if (invalidatesSession) {
      return NutriAiRecoveryPolicy.reauthenticate;
    }

    switch (type) {
      case NutriAiFailureType.sessionChanged:
      case NutriAiFailureType.authenticationRequired:
        return NutriAiRecoveryPolicy.reauthenticate;

      case NutriAiFailureType.invalidInput:
        return NutriAiRecoveryPolicy.correctInput;

      case NutriAiFailureType.noAlternatives:
        return NutriAiRecoveryPolicy.changeRequest;

      case NutriAiFailureType.unsupportedOperation:
        return NutriAiRecoveryPolicy.unavailable;

      case NutriAiFailureType.network:
      case NutriAiFailureType.timeout:
      case NutriAiFailureType.invalidResponse:
      case NutriAiFailureType.persistence:
      case NutriAiFailureType.unknown:
        if (mayHaveUncertainPersistence) {
          return NutriAiRecoveryPolicy.reconcilePersistence;
        }

        return NutriAiRecoveryPolicy.retryOperation;
    }
  }

  // ========================================================
  // Direct retry availability.
  //
  // This property preserves the existing public API,
  // but now represents direct operation retry rather
  // than every possible recovery action.
  //
  // A retry must still satisfy session, request,
  // operation and presentation-layer guards.
  // ========================================================

  bool get isRetryable =>
      recoveryPolicy ==
          NutriAiRecoveryPolicy.retryOperation;

  // ========================================================
  // Persistence reconciliation availability.
  // ========================================================

  bool get requiresPersistenceReconciliation =>
      recoveryPolicy ==
          NutriAiRecoveryPolicy.reconcilePersistence;

  // ========================================================
  // Input and request recovery.
  // ========================================================

  bool get requiresInputCorrection =>
      recoveryPolicy ==
          NutriAiRecoveryPolicy.correctInput;

  bool get requiresRequestChange =>
      recoveryPolicy ==
          NutriAiRecoveryPolicy.changeRequest;

  // ========================================================
  // Safe default English messages.
  //
  // These messages remain independent of raw
  // platform-specific exception details.
  // ========================================================

  String get message {
    switch (type) {
      case NutriAiFailureType.sessionChanged:
        return 'Authentication session changed.';

      case NutriAiFailureType.authenticationRequired:
        return 'An authenticated session is required.';

    // ====================================================
    // Network failures.
    // ====================================================

      case NutriAiFailureType.network:
        if (requiresPersistenceReconciliation) {
          return _persistenceMessage();
        }

        if (isSynchronizationOperation) {
          return _synchronizationMessage();
        }

        return 'Check your internet connection '
            'and try again.';

    // ====================================================
    // Timeout failures.
    // ====================================================

      case NutriAiFailureType.timeout:
        if (requiresPersistenceReconciliation) {
          return _persistenceMessage();
        }

        if (isSynchronizationOperation) {
          return _synchronizationMessage();
        }

        return 'The request timed out. Try again.';

    // ====================================================
    // Invalid user input.
    // ====================================================

      case NutriAiFailureType.invalidInput:
        return 'Invalid request. Check your input.';

    // ====================================================
    // Invalid generated or retrieved response.
    // ====================================================

      case NutriAiFailureType.invalidResponse:
        if (requiresPersistenceReconciliation) {
          return _persistenceMessage();
        }

        if (isSynchronizationOperation) {
          return _synchronizationMessage();
        }

        if (operation == NutriAiOperation.recipeDetails) {
          return 'Recipe details could not be verified. '
              'Try again.';
        }

        if (operation == NutriAiOperation.loadSavedPlans) {
          return 'Saved meal plan data could not be verified. '
              'Try loading it again.';
        }

        return 'NutriAI returned an invalid response. '
            'Try again.';

    // ====================================================
    // No suitable alternatives.
    // ====================================================

      case NutriAiFailureType.noAlternatives:
        return _noAlternativesMessage();

    // ====================================================
    // Unsupported operation.
    // ====================================================

      case NutriAiFailureType.unsupportedOperation:
        return 'This operation is not available.';

    // ====================================================
    // Persistence failures.
    // ====================================================

      case NutriAiFailureType.persistence:
        if (isSynchronizationOperation) {
          return _synchronizationMessage();
        }

        return _persistenceMessage();

    // ====================================================
    // Unknown failures.
    // ====================================================

      case NutriAiFailureType.unknown:
        if (requiresPersistenceReconciliation) {
          return _persistenceMessage();
        }

        if (isSynchronizationOperation) {
          return _synchronizationMessage();
        }

        return _operationMessage();
    }
  }

  // ========================================================
  // Safe alternative availability messages.
  //
  // Do not encourage repeating an unchanged request
  // when the operation explicitly reports that no
  // alternatives are available.
  // ========================================================

  String _noAlternativesMessage() {
    switch (operation) {
      case NutriAiOperation.swapRecommendation:
        return 'No alternative recipe is available '
            'for this nutrition goal.';

      case NutriAiOperation.swapPlannedMeal:
        return 'No alternative meal is available.';

      case NutriAiOperation.loadRecommendations:
        return 'No recipes match this nutrition goal.';

      default:
        return 'No alternatives are available.';
    }
  }

  // ========================================================
  // Safe persistence failure messages.
  //
  // Never assume a write failed simply because its
  // result could not be confirmed.
  //
  // Never recommend blindly repeating an uncertain
  // persistence mutation.
  // ========================================================

  String _persistenceMessage() {
    switch (operation) {
      case NutriAiOperation.savePlan:
        return 'Could not confirm saving the meal plan. '
            'Check its saved status before trying again.';

      case NutriAiOperation.addRecommendation:
        return 'Could not confirm adding the recipe. '
            'Check its status before trying again.';

      case NutriAiOperation.toggleRecipeFavorite:
        return 'Could not confirm updating the favorite. '
            'Check its status before trying again.';

      case NutriAiOperation.syncPlannedRecipes:
      case NutriAiOperation.syncRecipeFavorite:
        return _synchronizationMessage();

      case NutriAiOperation.loadSavedPlans:
        return 'Could not verify saved meal plans. '
            'Try loading them again.';

      default:
        return 'Could not confirm saving the changes. '
            'Check their status before trying again.';
    }
  }

  // ========================================================
  // Safe synchronization failure messages.
  //
  // A failed synchronization does not establish that
  // an item is absent from persistent storage.
  // ========================================================

  String _synchronizationMessage() {
    switch (operation) {
      case NutriAiOperation.syncPlannedRecipes:
        return 'Could not confirm planned recipe status.';

      case NutriAiOperation.syncRecipeFavorite:
        return 'Could not confirm favorite status.';

      default:
        return 'Could not confirm the current status.';
    }
  }

  // ========================================================
  // Safe operation-specific fallback messages.
  // ========================================================

  String _operationMessage() {
    switch (operation) {
      case NutriAiOperation.authentication:
        return 'Could not verify the authentication session.';

      case NutriAiOperation.chat:
        return 'Could not get a reply. Try again.';

      case NutriAiOperation.generatePlan:
        return 'Could not generate a plan. Try again.';

      case NutriAiOperation.loadRecommendations:
        return 'Could not load recommendations. Try again.';

      case NutriAiOperation.swapRecommendation:
        return 'Could not replace this recipe. Try again.';

      case NutriAiOperation.swapPlannedMeal:
        return 'Could not replace this meal. Try again.';

      case NutriAiOperation.recipeDetails:
        return 'Could not load recipe details. Try again.';

      case NutriAiOperation.addRecommendation:
      case NutriAiOperation.savePlan:
      case NutriAiOperation.toggleRecipeFavorite:
        return _persistenceMessage();

      case NutriAiOperation.syncPlannedRecipes:
      case NutriAiOperation.syncRecipeFavorite:
        return _synchronizationMessage();

      case NutriAiOperation.loadSavedPlans:
        return 'Could not load saved meal plans. '
            'Try again.';
    }
  }

  // ========================================================
  // Preserve the failure category while assigning
  // another operation context.
  //
  // Recovery is recalculated for the new operation.
  // ========================================================

  NutriAiFailure forOperation(
      NutriAiOperation operation,
      ) {
    if (this.operation == operation) {
      return this;
    }

    return NutriAiFailure(
      type: type,
      operation: operation,
    );
  }

  // ========================================================
  // Value equality.
  //
  // Derived recovery and classification properties
  // depend entirely on type and operation.
  // ========================================================

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        other is NutriAiFailure &&
            other.type == type &&
            other.operation == operation;
  }

  @override
  int get hashCode =>
      Object.hash(type, operation);

  @override
  String toString() => message;
}

// ==========================================================
// Central typed failure classifier.
//
// Preserve existing typed authentication failures.
//
// Do not expose original exception messages or perform
// unsafe message-based exception classification.
// ==========================================================

class NutriAiFailureMapper {
  const NutriAiFailureMapper._();

  // ========================================================
  // Create a consistently classified failure.
  // ========================================================

  static NutriAiFailure _failure(
      NutriAiFailureType type,
      NutriAiOperation operation,
      ) {
    return NutriAiFailure(
      type: type,
      operation: operation,
    );
  }

  // ========================================================
  // Convert an exception into a typed NutriAI failure.
  // ========================================================

  static NutriAiFailure fromError(
      Object error, {
        required NutriAiOperation operation,
      }) {
    // ======================================================
    // Preserve existing typed failures.
    // ======================================================

    if (error is NutriAiFailure) {
      return error.forOperation(operation);
    }

    // ======================================================
    // Authentication session failures.
    //
    // Authentication failures take precedence over
    // ordinary operation failures.
    // ======================================================

    if (error is AuthSessionChangedException) {
      return _failure(
        NutriAiFailureType.sessionChanged,
        operation,
      );
    }

    if (error is AuthSessionRequiredException) {
      return _failure(
        NutriAiFailureType.authenticationRequired,
        operation,
      );
    }

    // ======================================================
    // Timeout failures.
    // ======================================================

    if (error is TimeoutException) {
      return _failure(
        NutriAiFailureType.timeout,
        operation,
      );
    }

    // ======================================================
    // Explicit invalid input.
    // ======================================================

    if (error is ArgumentError) {
      return _failure(
        NutriAiFailureType.invalidInput,
        operation,
      );
    }

    // ======================================================
    // Unsupported operations.
    // ======================================================

    if (error is UnsupportedError) {
      return _failure(
        NutriAiFailureType.unsupportedOperation,
        operation,
      );
    }

    // ======================================================
    // Invalid generated or parsed responses.
    //
    // Storage-related format failures are classified
    // separately from ordinary AI response failures.
    //
    // Known pre-persistence input validation failures
    // should be classified explicitly by their caller.
    // ======================================================

    if (error is FormatException) {
      return _failure(
        operation.isStorageOperation
            ? NutriAiFailureType.persistence
            : NutriAiFailureType.invalidResponse,
        operation,
      );
    }

    // ======================================================
    // Storage-related fallback.
    //
    // Do not assume an unexpected persistence failure
    // means that the original write was rejected.
    // ======================================================

    if (operation.isStorageOperation) {
      return _failure(
        NutriAiFailureType.persistence,
        operation,
      );
    }

    // ======================================================
    // Safe unknown failure.
    // ======================================================

    return _failure(
      NutriAiFailureType.unknown,
      operation,
    );
  }

  // ========================================================
  // Check whether an exception explicitly invalidates
  // the original authentication session.
  // ========================================================

  static bool isSessionFailure(
      Object error,
      ) {
    if (error is AuthSessionChangedException ||
        error is AuthSessionRequiredException) {
      return true;
    }

    return error is NutriAiFailure &&
        error.invalidatesSession;
  }
}
