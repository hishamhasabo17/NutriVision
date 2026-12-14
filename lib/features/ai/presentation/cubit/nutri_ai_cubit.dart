// ignore_for_file: prefer_initializing_formals
import 'dart:async';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'package:nutrivision/core/services/auth_session_service.dart';
import 'package:nutrivision/features/ai/data/models/meal_plan_model.dart';
import 'package:nutrivision/features/ai/domain/entities/meal_plan_entity.dart';
import 'package:nutrivision/features/ai/domain/failures/nutri_ai_failure.dart';
import 'package:nutrivision/features/ai/domain/repositories/meal_plan_repository.dart';
import 'package:nutrivision/features/meal_tracking/domain/entities/meal_entity.dart';
import 'package:nutrivision/features/meal_tracking/domain/repositories/meal_repository.dart';
import 'package:nutrivision/features/meal_tracking/domain/usecases/update_meal_usecase.dart';
import 'package:nutrivision/features/recommendations/domain/entities/recipe_entity.dart';

import '../../domain/repositories/ai_repository.dart';
import 'nutri_ai_state.dart';

class NutriAiCubit extends Cubit<NutriAiState> {
  final AiRepository _repository;
  final UpdateMealUseCase _updateMealUseCase;
  final MealPlanRepository _mealPlanRepository;

  // Authentication session protection.

  final AuthSessionService? _authSessionService;

  AuthSessionSnapshot? _authSession;

  StreamSubscription<AuthSessionSnapshot>?
  _authSessionSubscription;

  bool _sessionInvalidated = false;

  // Operation lifecycle.

  int _swapCursor = 0;
  int _requestId = 0;

  static final Random _planRandom = Random.secure();

  bool _isClosing = false;

  // Chat and recommendation context.

  String? _failedChatMessage;
  String? _activeRecommendationPrompt;

  // Meal plan context.

  String? _activePlanPrompt;

  bool _hasCapturedPlanSession = false;
  String? _planSession;

  // Planned recipe synchronization.

  StreamSubscription<Set<String>>?
  _plannedRecipesSubscription;

  Timer? _plannedRecipesCheckTimer;

  int _plannedRecipesWatchId = 0;

  bool _hasStartedPlannedRecipesWatch = false;

  bool _hasCapturedMealSession = false;
  String? _mealSession;



  NutriAiCubit(
      this._repository,
      this._updateMealUseCase,
      this._mealPlanRepository, {
        AuthSessionService? authSessionService,
      })  : _authSessionService = authSessionService,
        super(const NutriAiState()) {
    _initializeAuthSession();
  }



  // ==========================================================
  // Initialize central authentication session tracking.
  // ==========================================================

  void _initializeAuthSession() {
    final service = _authSessionService;

    if (service == null) {
      return;
    }

    try {
      _authSession = service.capture();

      _authSessionSubscription = service.changes.listen(
            (_) {
          if (!_isAvailable || _sessionInvalidated) {
            return;
          }

          _checkCentralSession();
        },
        onError: (
            Object error,
            StackTrace stackTrace,
            ) {
          _invalidateCentralSession();
        },
        onDone: () {
          _invalidateCentralSession();
        },
      );

      _checkCentralSession();
    } catch (error) {
      final failure = _classifyFailure(
        error,
        operation: NutriAiOperation.authentication,
      );

      _invalidateCentralSession(
        failure: failure.invalidatesSession
            ? failure
            : null,
      );
    }
  }

  // ==========================================================
  // Validate the originally captured session.
  // ==========================================================

  bool _checkCentralSession() {
    if (!_isAvailable || _sessionInvalidated) {
      return false;
    }

    final service = _authSessionService;

    if (service == null) {
      return true;
    }

    final session = _authSession;

    try {
      if (session != null &&
          service.isCurrent(session)) {
        return true;
      }
    } catch (_) {
      // Treat tracking failures as invalid sessions.
    }

    _invalidateCentralSession();

    return false;
  }

  // ==========================================================
  // Central typed failure classification.
  // ==========================================================

  NutriAiFailure _classifyFailure(
      Object error, {
        required NutriAiOperation operation,
      }) {
    return NutriAiFailureMapper.fromError(
      error,
      operation: operation,
    );
  }

  bool _handleSessionFailure(
      NutriAiFailure failure,
      ) {
    if (!failure.invalidatesSession) {
      return false;
    }

    _invalidateCentralSession(
      failure: failure,
    );

    return true;
  }

  // ==========================================================
  // Safe subscription cancellation.
  // ==========================================================

  Future<void> _cancelDetachedSubscription(
      StreamSubscription<dynamic>? subscription,
      ) async {
    try {
      await subscription?.cancel();
    } catch (_) {
      debugPrint(
        '[NutriAI] Subscription cancellation failed',
      );
    }
  }

  // ==========================================================
  // Invalidate all data owned by the original session.
  //
  // A Cubit must never adopt a different authentication
  // session after invalidation.
  // ==========================================================

  void _invalidateCentralSession({
    NutriAiFailure? failure,
  }) {
    if (!_isAvailable || _sessionInvalidated) {
      return;
    }

    final sessionFailure =
    failure != null && failure.invalidatesSession
        ? failure
        : const NutriAiFailure(
      type: NutriAiFailureType.sessionChanged,
      operation:
      NutriAiOperation.authentication,
    );

    // Permanently invalidate this Cubit.

    _sessionInvalidated = true;

    // Reject outstanding operation results.

    _requestId++;
    _plannedRecipesWatchId++;

    // Clear session identity and operation context.

    _authSession = null;

    _failedChatMessage = null;
    _activeRecommendationPrompt = null;
    _activePlanPrompt = null;

    _hasCapturedPlanSession = false;
    _planSession = null;

    _hasCapturedMealSession = false;
    _mealSession = null;

    _hasStartedPlannedRecipesWatch = false;

    _swapCursor = 0;

    // Cancel synchronization timer.

    _plannedRecipesCheckTimer?.cancel();
    _plannedRecipesCheckTimer = null;

    // Detach subscriptions.

    final plannedSubscription =
        _plannedRecipesSubscription;

    final authSubscription =
        _authSessionSubscription;

    _plannedRecipesSubscription = null;
    _authSessionSubscription = null;

    // Replace the entire session-owned state.

    emit(
      NutriAiState(
        status: NutriAiStatus.failure,
        plannedRecipesStatus:
        PlannedRecipesStatus.unknown,
        failure: sessionFailure,
      ),
    );

    unawaited(
      _cancelDetachedSubscription(
        plannedSubscription,
      ),
    );

    unawaited(
      _cancelDetachedSubscription(
        authSubscription,
      ),
    );
  }

  // ==========================================================
  // Lifecycle and operation protection.
  // ==========================================================

  bool get _isAvailable =>
      !isClosed && !_isClosing;

  bool get _canStartOperation =>
      _isAvailable &&
          _checkCentralSession() &&
          !state.isSessionInvalid &&
          !state.isBusy;

  bool _isCurrentRequest(int requestId) {
    return _isAvailable &&
        requestId == _requestId &&
        _checkCentralSession();
  }

  // ==========================================================
  // Recommendation session protection.
  // ==========================================================

  MealSessionGuard? get _mealSessionGuard {
    final repo = _updateMealUseCase.repository;

    return repo is MealSessionGuard
        ? repo as MealSessionGuard
        : null;
  }

  void _captureMealSession() {
    if (_hasCapturedMealSession) {
      return;
    }

    _mealSession =
        _mealSessionGuard?.captureSession();

    _hasCapturedMealSession = true;
  }

  void _ensureMealSession() {
    _mealSessionGuard?.ensureSession(
      _mealSession,
    );
  }

  bool _hasValidRecommendationSession() {
    if (!_hasCapturedMealSession) {
      return false;
    }

    try {
      _ensureMealSession();

      return true;
    } catch (_) {
      return false;
    }
  }

  // ==========================================================
  // Smart recommendation swap capability.
  // ==========================================================

  bool get supportsRecommendationSwap {
    final repository = _repository;

    return repository is AiRecommendationSwapRepository &&
        (repository as AiRecommendationSwapRepository)
            .supportsRecommendationSwap;
  }

  // ==========================================================
  // Targeted meal swap capability.
  // ==========================================================

  bool get supportsTargetedMealSwap {
    final repository = _repository;

    return repository is AiTargetedMealSwapRepository &&
        (repository as AiTargetedMealSwapRepository)
            .supportsTargetedMealSwap;
  }

  // ==========================================================
  // Meal plan session protection.
  // ==========================================================

  MealPlanSessionGuard? get _planSessionGuard {
    final repository = _mealPlanRepository;

    return repository is MealPlanSessionGuard
        ? repository as MealPlanSessionGuard
        : null;
  }

  void _capturePlanSession() {
    if (_hasCapturedPlanSession) {
      return;
    }

    final session =
    _planSessionGuard?.captureSession();

    _planSessionGuard?.ensureSession(
      session,
    );

    _planSession = session;
    _hasCapturedPlanSession = true;
  }

  void _ensurePlanSession() {
    if (!_hasCapturedPlanSession) {
      throw StateError(
        'Meal plan session has not been captured.',
      );
    }

    _planSessionGuard?.ensureSession(
      _planSession,
    );
  }

  bool _hasValidPlanSession() {
    if (!_hasCapturedPlanSession) {
      return false;
    }

    try {
      _ensurePlanSession();

      return true;
    } catch (_) {
      return false;
    }
  }

  // Preserve the existing meal plan invalidation entry point.


  void _invalidatePlanSession({
    NutriAiFailure? failure,
  }) {
    _invalidateCentralSession(
      failure: failure,
    );
  }


  // ==========================================================
  // AI chat.
  // ==========================================================

  Future<void> sendMessage(String text) async {
    final trimmed = text.trim();

    if (!_canStartOperation || trimmed.isEmpty) {
      return;
    }

    final requestId = ++_requestId;

    _failedChatMessage = null;

    final messages = List<ChatMessage>.unmodifiable([
      ...state.messages,
      ChatMessage(
        text: trimmed,
        isUser: true,
      ),
    ]);

    emit(
      state.copyWith(
        status: NutriAiStatus.loading,
        messages: messages,
        clearError: true,
      ),
    );

    await _requestChatReply(
      message: trimmed,
      requestId: requestId,
    );
  }

  // ==========================================================
  // Protected chat request with typed failure handling.
  // ==========================================================

  Future<void> _requestChatReply({
    required String message,
    required int requestId,
  }) async {
    try {
      if (!_isCurrentRequest(requestId)) {
        return;
      }

      final reply = await _repository.sendMessage(
        message: message,
      );

      if (!_isCurrentRequest(requestId)) {
        return;
      }

      final trimmedReply = reply.trim();

      if (trimmedReply.isEmpty) {
        throw const FormatException(
          'Empty AI response.',
        );
      }

      _failedChatMessage = null;

      emit(
        state.copyWith(
          status: NutriAiStatus.success,
          messages: List<ChatMessage>.unmodifiable([
            ...state.messages,
            ChatMessage(
              text: trimmedReply,
              isUser: false,
            ),
          ]),
          clearError: true,
        ),
      );
    } catch (error) {
      if (!_isCurrentRequest(requestId)) {
        return;
      }

      final failure = _classifyFailure(
        error,
        operation: NutriAiOperation.chat,
      );

      if (_handleSessionFailure(failure)) {
        return;
      }

      _failedChatMessage =
      failure.isRetryable ? message : null;

      debugPrint(
        '[NutriAI] Chat request failed: '
            '${failure.type.name}',
      );

      emit(
        state.copyWith(
          status: NutriAiStatus.failure,
          failure: failure,
        ),
      );
    }
  }

  // ==========================================================
  // Retry failed chat request.
  // ==========================================================

  Future<void> retry() async {
    if (!_canStartOperation || !state.canRetryChat) {
      return;
    }

    final failure = state.failure;

    if (failure != null &&
        (failure.operation != NutriAiOperation.chat ||
            !failure.isRetryable)) {
      return;
    }

    final message = _failedChatMessage;

    if (message == null ||
        message.trim().isEmpty ||
        state.messages.isEmpty ||
        !state.messages.last.isUser ||
        state.messages.last.text != message) {
      return;
    }

    final requestId = ++_requestId;

    emit(
      state.copyWith(
        status: NutriAiStatus.loading,
        clearError: true,
      ),
    );

    await _requestChatReply(
      message: message,
      requestId: requestId,
    );
  }

  // ==========================================================
  // Validate generated meal plan structure and nutrition.
  // ==========================================================

  static void _validateGeneratedPlan(
      MealPlanEntity plan,
      ) {
    if (!plan.isValid ||
        plan.dayCount != 2 ||
        plan.mealCount != 6) {
      throw const FormatException(
        'Invalid generated meal plan.',
      );
    }

    const requiredMealTypes = <String>{
      'breakfast',
      'lunch',
      'dinner',
    };

    for (final day in plan.days) {
      final actualMealTypes = day.meals
          .map(
            (meal) => meal.normalizedType,
      )
          .toSet();

      if (day.mealCount != 3 ||
          actualMealTypes.length !=
              requiredMealTypes.length ||
          !actualMealTypes.containsAll(
            requiredMealTypes,
          )) {
        throw const FormatException(
          'Incomplete generated meal plan day.',
        );
      }

      for (final meal in day.meals) {
        _validatePlannedMealNutrition(meal);
      }
    }
  }

  // ==========================================================
  // Validate individual planned meal nutrition.
  // ==========================================================

  static void _validatePlannedMealNutrition(
      PlannedMeal meal, {
        String? expectedMealType,
      }) {
    if (!meal.isValid ||
        meal.foodCount < 1 ||
        meal.foodCount > 3) {
      throw const FormatException(
        'Invalid planned meal structure.',
      );
    }

    if (expectedMealType != null &&
        meal.normalizedType != expectedMealType) {
      throw const FormatException(
        'Unexpected planned meal type.',
      );
    }

    if (meal.calories < 300 ||
        meal.calories > 700) {
      throw const FormatException(
        'Planned meal calories are outside '
            'the supported range.',
      );
    }

    for (final food in meal.foods) {
      if (!food.isValid ||
          food.grams > 1500 ||
          food.calories > 1500 ||
          food.proteinGrams > food.grams ||
          food.carbsGrams > food.grams ||
          food.fatGrams > food.grams) {
        throw const FormatException(
          'Invalid planned food nutrition.',
        );
      }

      final totalMacros =
          food.proteinGrams +
              food.carbsGrams +
              food.fatGrams;

      if (totalMacros > food.grams * 1.05) {
        throw const FormatException(
          'Macronutrients exceed serving weight.',
        );
      }

      final estimatedCalories =
          food.proteinGrams * 4 +
              food.carbsGrams * 4 +
              food.fatGrams * 9;

      final percentageTolerance =
          food.calories * 0.25;

      final tolerance =
      percentageTolerance > 50.0
          ? percentageTolerance
          : 50.0;

      if ((estimatedCalories - food.calories)
          .abs() >
          tolerance) {
        throw const FormatException(
          'Inconsistent planned food nutrition.',
        );
      }
    }
  }

  // ==========================================================
  // Generate a validated meal plan.
  // ==========================================================


  // ==========================================================
  // Generate a validated meal plan with typed failure handling.
  // ==========================================================

  Future<void> generatePlan(
      String prompt,
      ) async {
    final request = prompt.trim();

    if (!_canStartOperation ||
        !state.canGeneratePlan ||
        request.isEmpty) {
      return;
    }

    final requestId = ++_requestId;

    _failedChatMessage = null;

    // Preserve the currently accepted meal plan.

    emit(
      state.copyWith(
        status: NutriAiStatus.loading,
        clearError: true,
        clearPlanOperationError: true,
      ),
    );

    try {
      // ======================================================
      // Capture and verify the original session.
      // ======================================================

      _capturePlanSession();

      _ensurePlanSession();

      // ======================================================
      // Request a new meal plan.
      // ======================================================

      final generatedPlan =
      await _repository.generateMealPlan(
        prompt: request,
      );

      if (!_isCurrentRequest(requestId)) {
        return;
      }

      _ensurePlanSession();

      // ======================================================
      // Freeze and validate the generated plan.
      // ======================================================

      final snapshot = MealPlanModel.snapshot(
        generatedPlan,
      );

      _validateGeneratedPlan(snapshot);

      // A newly generated plan must have a fresh identity.

      final previousPlan = state.plan;

      if (previousPlan != null &&
          previousPlan.id == snapshot.id) {
        throw const FormatException(
          'Generated meal plan reused '
              'the previous plan identity.',
        );
      }

      // ======================================================
      // Final operation and session verification.
      // ======================================================

      _ensurePlanSession();

      if (!_isCurrentRequest(requestId)) {
        return;
      }

      // ======================================================
      // Commit the accepted plan context.
      // ======================================================

      _activePlanPrompt = request;

      _swapCursor = 0;

      emit(
        state.copyWith(
          status: NutriAiStatus.success,
          plan: snapshot,
          planSaved: false,
          planSaveAttempted: false,
          clearSwapping: true,
          clearSaving: true,
          clearPlanOperationError: true,
          clearError: true,
        ),
      );
    } catch (error) {
      // Ignore failures from outdated requests.

      if (!_isCurrentRequest(requestId)) {
        return;
      }

      // ======================================================
      // Classify the actual generation failure.
      // ======================================================

      final failure = _classifyFailure(
        error,
        operation: NutriAiOperation.generatePlan,
      );

      // Typed authentication failures invalidate
      // all data owned by the original session.

      if (_handleSessionFailure(failure)) {
        return;
      }

      // Preserve compatibility with legacy session guards.

      if (!_hasValidPlanSession()) {
        _invalidatePlanSession(
          failure: const NutriAiFailure(
            type: NutriAiFailureType.sessionChanged,
            operation: NutriAiOperation.generatePlan,
          ),
        );

        return;
      }

      debugPrint(
        '[NutriAI] generatePlan failed: '
            '${failure.type.name}',
      );

      // ======================================================
      // Preserve the previous plan on ordinary failures.
      //
      // Do not change its identity, original prompt,
      // saved status or save-attempt status.
      // ======================================================

      emit(
        state.copyWith(
          status: NutriAiStatus.failure,
          failure: failure,
          planOperationFailure: failure,
        ),
      );
    }
  }


  // ==========================================================
  // Reactive planned recipe synchronization.
  // ==========================================================

  Future<void> refreshPlannedRecipeStatus() async {
    if (!_isAvailable ||
        !_checkCentralSession() ||
        state.isSessionInvalid ||
        state.isBusy ||
        state.isCheckingPlannedRecipes) {
      return;
    }

    await _watchPlannedRecipeStatus();
  }


  Future<void> _watchPlannedRecipeStatus() async {
    if (!_isAvailable ||
        !_checkCentralSession() ||
        state.isSessionInvalid ||
        !_updateMealUseCase.supportsPlannedRecipeStatus) {
      return;
    }

    _hasStartedPlannedRecipesWatch = true;

    final watchId = ++_plannedRecipesWatchId;

    // ========================================================
    // Validate ownership of the current synchronization.
    // ========================================================

    bool isCurrentWatch() {
      return _isAvailable &&
          watchId == _plannedRecipesWatchId &&
          _checkCentralSession();
    }

    // ========================================================
    // Mark storage status as unknown.
    //
    // Preserve unrelated recommendation operation failures.
    // ========================================================

    void markUnknown(NutriAiFailure failure) {
      if (!isCurrentWatch()) {
        return;
      }

      if (_handleSessionFailure(failure)) {
        return;
      }

      _plannedRecipesCheckTimer?.cancel();

      _plannedRecipesCheckTimer = null;

      final existingFailure =
          state.recommendationOperationFailure;

      final canReplaceFailure =
          existingFailure == null ||
              existingFailure.operation ==
                  NutriAiOperation.syncPlannedRecipes;

      emit(
        state.copyWith(
          addedRecipeIds: const <String>{},
          plannedRecipesStatus:
          PlannedRecipesStatus.unknown,
          recommendationOperationFailure:
          canReplaceFailure ? failure : null,
        ),
      );
    }

    // ========================================================
    // Handle synchronization errors.
    // ========================================================

    void handleWatchError(Object error) {
      if (!isCurrentWatch()) {
        return;
      }

      final failure = _classifyFailure(
        error,
        operation:
        NutriAiOperation.syncPlannedRecipes,
      );

      if (_handleSessionFailure(failure)) {
        return;
      }

      // If a legacy session guard detects a change,
      // invalidate the complete Cubit.

      if (_hasCapturedMealSession &&
          !_hasValidRecommendationSession()) {
        _invalidateCentralSession(
          failure: const NutriAiFailure(
            type: NutriAiFailureType.sessionChanged,
            operation:
            NutriAiOperation.syncPlannedRecipes,
          ),
        );

        return;
      }

      debugPrint(
        '[NutriAI] Planned recipe sync failed: '
            '${failure.type.name}',
      );

      markUnknown(failure);
    }

    // ========================================================
    // Reset previous synchronization state.
    // ========================================================

    _plannedRecipesCheckTimer?.cancel();

    _plannedRecipesCheckTimer = null;

    final existingFailure =
        state.recommendationOperationFailure;

    emit(
      state.copyWith(
        addedRecipeIds: const <String>{},
        plannedRecipesStatus:
        PlannedRecipesStatus.checking,
        clearRecommendationOperationError:
        existingFailure?.operation ==
            NutriAiOperation.syncPlannedRecipes,
      ),
    );

    try {
      final previous =
          _plannedRecipesSubscription;

      _plannedRecipesSubscription = null;

      await previous?.cancel();

      if (!isCurrentWatch()) {
        return;
      }

      // Capture and validate the original session.

      try {
        _captureMealSession();

        _ensureMealSession();
      } catch (error) {
        if (!isCurrentWatch()) {
          return;
        }

        final failure = _classifyFailure(
          error,
          operation:
          NutriAiOperation.syncPlannedRecipes,
        );

        if (!_handleSessionFailure(failure)) {
          _invalidateCentralSession(
            failure: const NutriAiFailure(
              type: NutriAiFailureType.sessionChanged,
              operation:
              NutriAiOperation.syncPlannedRecipes,
            ),
          );
        }

        return;
      }

      // ======================================================
      // Initial storage confirmation timeout.
      // ======================================================

      _plannedRecipesCheckTimer = Timer(
        const Duration(seconds: 10),
            () {
          markUnknown(
            const NutriAiFailure(
              type: NutriAiFailureType.timeout,
              operation:
              NutriAiOperation.syncPlannedRecipes,
            ),
          );
        },
      );

      // ======================================================
      // Observe authoritative planned recipe status.
      // ======================================================

      _plannedRecipesSubscription =
          _updateMealUseCase
              .watchPlannedRecipeIds()
              .listen(
                (recipeIds) {
              if (!isCurrentWatch()) {
                return;
              }

              try {
                _ensureMealSession();
              } catch (error) {
                final failure = _classifyFailure(
                  error,
                  operation:
                  NutriAiOperation.syncPlannedRecipes,
                );

                if (!_handleSessionFailure(failure)) {
                  _invalidateCentralSession(
                    failure: const NutriAiFailure(
                      type: NutriAiFailureType.sessionChanged,
                      operation:
                      NutriAiOperation.syncPlannedRecipes,
                    ),
                  );
                }

                return;
              }

              _plannedRecipesCheckTimer?.cancel();

              _plannedRecipesCheckTimer = null;

              final currentFailure =
                  state.recommendationOperationFailure;

              // Clear only synchronization errors.
              //
              // Do not erase an unrelated swap or add failure.

              final clearSyncFailure =
                  currentFailure?.operation ==
                      NutriAiOperation.syncPlannedRecipes;

              emit(
                state.copyWith(
                  addedRecipeIds:
                  Set<String>.unmodifiable(
                    recipeIds,
                  ),
                  plannedRecipesStatus:
                  PlannedRecipesStatus.confirmed,
                  clearRecommendationOperationError:
                  clearSyncFailure,
                ),
              );
            },
            onError: (
                Object error,
                StackTrace stackTrace,
                ) {
              handleWatchError(error);
            },
            onDone: () {
              markUnknown(
                const NutriAiFailure(
                  type: NutriAiFailureType.persistence,
                  operation:
                  NutriAiOperation.syncPlannedRecipes,
                ),
              );
            },
          );
    } catch (error) {
      handleWatchError(error);
    }
  }


  // ==========================================================
  // Load recommendations.
  // ==========================================================


  Future<void> loadRecommendations(
      String prompt,
      ) async {
    final trimmed = prompt.trim();

    if (!_canStartOperation || trimmed.isEmpty) {
      return;
    }

    final requestId = ++_requestId;

    _failedChatMessage = null;

    // Preserve previously accepted recommendations.

    emit(
      state.copyWith(
        status: NutriAiStatus.loading,
        clearError: true,
        clearRecommendationOperationError: true,
      ),
    );

    try {
      _captureMealSession();

      _ensureMealSession();

      if (!_hasStartedPlannedRecipesWatch &&
          _updateMealUseCase.supportsPlannedRecipeStatus) {
        unawaited(
          _watchPlannedRecipeStatus(),
        );
      }

      final items =
      await _repository.getRecommendations(
        prompt: trimmed,
      );

      // Ignore outdated asynchronous responses.

      if (!_isCurrentRequest(requestId)) {
        return;
      }

      _ensureMealSession();

      // Preserve only unique recipe identities.

      final seenIds = <String>{};

      final validItems = <RecipeEntity>[
        for (final recipe in items)
          if (recipe.id.trim().isNotEmpty &&
              seenIds.add(recipe.id))
            recipe,
      ];

      // Final session verification.

      _ensureMealSession();

      if (!_isCurrentRequest(requestId)) {
        return;
      }

      // Commit the nutrition goal only after
      // accepting the generated recommendations.

      _activeRecommendationPrompt = trimmed;

      emit(
        state.copyWith(
          status: NutriAiStatus.success,
          recommendations:
          List<RecipeEntity>.unmodifiable(
            validItems,
          ),
          clearError: true,
        ),
      );
    } catch (error) {
      if (!_isCurrentRequest(requestId)) {
        return;
      }

      final failure = _classifyFailure(
        error,
        operation:
        NutriAiOperation.loadRecommendations,
      );

      // Typed authentication failures invalidate
      // the entire session-owned state.

      if (_handleSessionFailure(failure)) {
        return;
      }

      // Preserve compatibility with legacy UID guards.

      if (!_hasValidRecommendationSession()) {
        _invalidateCentralSession(
          failure: const NutriAiFailure(
            type: NutriAiFailureType.sessionChanged,
            operation:
            NutriAiOperation.loadRecommendations,
          ),
        );

        return;
      }

      debugPrint(
        '[NutriAI] loadRecommendations failed: '
            '${failure.type.name}',
      );

      // Preserve the previously accepted recipes
      // and their original nutrition goal.

      emit(
        state.copyWith(
          status: NutriAiStatus.failure,
          failure: failure,
        ),
      );
    }
  }


  // ==========================================================
  // Smart recommendation replacement.
  // ==========================================================


  Future<RecipeEntity?> swapRecommendation(
      String recipeId,
      ) async {
    final prompt = _activeRecommendationPrompt;

    final repository = _repository;

    // Validate operation availability.

    if (!_canStartOperation ||
        !state.canSwapRecipe(recipeId) ||
        prompt == null ||
        prompt.isEmpty ||
        !supportsRecommendationSwap ||
        repository is! AiRecommendationSwapRepository) {
      return null;
    }

    final swapRepository =
    repository as AiRecommendationSwapRepository;

    // Capture the original recommendation list.

    final original =
    List<RecipeEntity>.unmodifiable(
      state.recommendations,
    );

    final index = original.indexWhere(
          (recipe) => recipe.id == recipeId,
    );

    if (index < 0) {
      return null;
    }

    final target = original[index];

    final requestId = ++_requestId;

    // Keep the original recipe visible while loading.

    emit(
      state.copyWith(
        swappingRecipeId: recipeId,
        clearRecommendationOperationError: true,
      ),
    );

    try {
      _ensureMealSession();

      final replacement =
      await swapRepository.swapRecommendation(
        prompt: prompt,
        currentRecipe: target,
        excludedRecipes: original,
      );

      // Ignore outdated asynchronous responses.

      if (!_isCurrentRequest(requestId)) {
        return null;
      }

      _ensureMealSession();

      // Validate the generated replacement.

      if (!_isValidReplacement(
        replacement,
        original,
        prompt,
      )) {
        throw const FormatException(
          'Invalid or duplicate recommendation replacement.',
        );
      }

      // Reject outdated recommendation cards.

      final currentRecommendations =
          state.recommendations;

      if (currentRecommendations.length !=
          original.length ||
          index >= currentRecommendations.length ||
          !identical(
            currentRecommendations[index],
            target,
          )) {
        return null;
      }

      // Replace exactly one recipe at the same index.

      final updated =
      List<RecipeEntity>.from(
        currentRecommendations,
      )..[index] = replacement;

      // Final request and session verification.

      _ensureMealSession();

      if (!_isCurrentRequest(requestId)) {
        return null;
      }

      // Commit the accepted replacement.

      emit(
        state.copyWith(
          recommendations:
          List<RecipeEntity>.unmodifiable(
            updated,
          ),
          clearSwappingRecipe: true,
          clearRecommendationOperationError: true,
        ),
      );

      return replacement;
    } catch (error) {
      if (!_isCurrentRequest(requestId)) {
        return null;
      }

      final failure = _classifyFailure(
        error,
        operation:
        NutriAiOperation.swapRecommendation,
      );

      // Authentication failures take precedence.

      if (_handleSessionFailure(failure)) {
        return null;
      }

      if (!_hasValidRecommendationSession()) {
        _invalidateCentralSession(
          failure: const NutriAiFailure(
            type: NutriAiFailureType.sessionChanged,
            operation:
            NutriAiOperation.swapRecommendation,
          ),
        );

        return null;
      }

      debugPrint(
        '[NutriAI] swapRecommendation failed: '
            '${failure.type.name}',
      );

      // Preserve all existing recommendations.
      // Store only the operation-specific failure.

      emit(
        state.copyWith(
          recommendationOperationFailure: failure,
          clearSwappingRecipe: true,
        ),
      );

      return null;
    } finally {
      // Release loading only for the current request.

      if (_isCurrentRequest(requestId) &&
          state.isSwappingRecommendation) {
        emit(
          state.copyWith(
            clearSwappingRecipe: true,
          ),
        );
      }
    }
  }


  // ==========================================================
  // Recipe text normalization.
  // ==========================================================

  static String _normalizeRecipeText(
      String value,
      ) {
    return value
        .trim()
        .toLowerCase()
        .replaceAll(
      RegExp(r'\s+'),
      ' ',
    );
  }

  // ==========================================================
  // Validate replacement recipes.
  // ==========================================================

  static bool _isValidReplacement(
      RecipeEntity recipe,
      List<RecipeEntity> excluded,
      String prompt,
      ) {
    if (recipe.id.trim().isEmpty ||
        recipe.id != recipe.id.trim() ||
        recipe.title.trim().isEmpty ||
        !recipe.isAiGenerated ||
        !recipe.rating.isFinite ||
        recipe.rating < 0 ||
        recipe.rating > 5 ||
        recipe.calories < 300 ||
        recipe.calories > 700 ||
        recipe.proteinGrams < 0 ||
        recipe.carbsGrams < 0 ||
        recipe.fatGrams < 0 ||
        recipe.ingredients.isEmpty ||
        recipe.steps.length != 3 ||
        recipe.ingredients.any(
              (item) => item.trim().isEmpty,
        ) ||
        recipe.steps.any(
              (item) => item.trim().isEmpty,
        )) {
      return false;
    }

    final goal = prompt.toLowerCase();

    if (goal.contains('low-calorie') &&
        recipe.calories > 400) {
      return false;
    }

    if (goal.contains('muscle gain')) {
      if (recipe.calories < 450 ||
          recipe.proteinGrams < 35) {
        return false;
      }
    } else if (
    (goal.contains('high-protein') ||
        goal.contains('high protein')) &&
        recipe.proteinGrams < 30) {
      return false;
    }

    final ingredients = recipe.ingredients
        .map(_normalizeRecipeText)
        .toSet();

    for (final existing in excluded) {
      if (recipe.id == existing.id ||
          _normalizeRecipeText(recipe.title) ==
              _normalizeRecipeText(existing.title)) {
        return false;
      }

      final other = existing.ingredients
          .map(_normalizeRecipeText)
          .where(
            (item) => item.isNotEmpty,
      )
          .toSet();

      if (ingredients.length == other.length &&
          ingredients.containsAll(other)) {
        return false;
      }
    }

    return true;
  }

  // ==========================================================
  // Add recommendation to meal plan.
  // ==========================================================


  Future<MealEntity?> addRecommendationToMealPlan(
      RecipeEntity recipe,
      ) async {
    if (!_canStartOperation ||
        !state.canAddRecipe(recipe.id)) {
      return null;
    }

    // Verify that this exact recipe belongs to
    // the currently accepted recommendations.

    final belongsToRecommendations =
    state.recommendations.any(
          (item) =>
      item.id == recipe.id &&
          identical(item, recipe),
    );

    if (!belongsToRecommendations) {
      return null;
    }

    final requestId = ++_requestId;

    bool persistenceAttempted = false;

    emit(
      state.copyWith(
        addingRecipeId: recipe.id,
        clearRecommendationOperationError: true,
      ),
    );

    try {
      _captureMealSession();

      _ensureMealSession();

      if (!_isCurrentRequest(requestId)) {
        return null;
      }

      // Mark the persistence attempt before writing.
      //
      // A remote write may succeed even if the
      // client does not receive confirmation.

      persistenceAttempted = true;

      final meal =
      await _updateMealUseCase.addRecipeToMealPlan(
        recipe,
      );

      if (!_isCurrentRequest(requestId)) {
        return null;
      }

      _ensureMealSession();

      if (_updateMealUseCase.supportsPlannedRecipeStatus) {
        // The storage stream remains authoritative.

        if (!state.isRecipeAdded(recipe.id)) {
          await _watchPlannedRecipeStatus();

          if (!_isCurrentRequest(requestId)) {
            return null;
          }

          _ensureMealSession();
        }

        emit(
          state.copyWith(
            clearAdding: true,
          ),
        );
      } else {
        // Compatibility with repositories that do
        // not provide reactive planned recipe status.

        emit(
          state.copyWith(
            addedRecipeIds: {
              ...state.addedRecipeIds,
              recipe.id,
            },
            clearAdding: true,
            clearRecommendationOperationError: true,
          ),
        );
      }

      return meal;
    } catch (error) {
      if (!_isCurrentRequest(requestId)) {
        return null;
      }

      final failure = _classifyFailure(
        error,
        operation:
        NutriAiOperation.addRecommendation,
      );

      // Never retain data belonging to an invalid session.

      if (_handleSessionFailure(failure)) {
        return null;
      }

      if (!_hasValidRecommendationSession()) {
        _invalidateCentralSession(
          failure: const NutriAiFailure(
            type: NutriAiFailureType.sessionChanged,
            operation:
            NutriAiOperation.addRecommendation,
          ),
        );

        return null;
      }

      debugPrint(
        '[NutriAI] addRecommendationToMealPlan failed: '
            '${failure.type.name}',
      );

      // If persistence was attempted, the outcome
      // may be unknown rather than definitely failed.

      if (persistenceAttempted) {
        emit(
          state.copyWith(
            addedRecipeIds: const <String>{},
            plannedRecipesStatus:
            PlannedRecipesStatus.unknown,
            recommendationOperationFailure: failure,
          ),
        );

        // Request authoritative storage status again
        // before allowing another add operation.

        if (_updateMealUseCase.supportsPlannedRecipeStatus) {
          await _watchPlannedRecipeStatus();

          if (!_isCurrentRequest(requestId)) {
            return null;
          }
        }
      } else {
        // No persistence attempt has been made.

        emit(
          state.copyWith(
            recommendationOperationFailure: failure,
          ),
        );
      }

      return null;
    } finally {
      // Always release the loading state belonging
      // to this specific request.

      if (_isCurrentRequest(requestId) &&
          state.isAddingRecommendation) {
        emit(
          state.copyWith(
            clearAdding: true,
          ),
        );
      }
    }
  }


  // ==========================================================
  // Legacy sequential meal swap.
  // ==========================================================


  // ==========================================================
  // Protected legacy sequential meal swap.
  // ==========================================================

  Future<PlannedMeal?> swapNextMeal() async {
    final plan = state.plan;

    if (!_canStartOperation ||
        !state.canSwapMeal ||
        !supportsTargetedMealSwap ||
        plan == null) {
      return null;
    }

    final day = plan.days.first;

    final index =
        _swapCursor % day.meals.length;

    final target = day.meals[index];

    // Capture the expected operation identity.

    final expectedRequestId = _requestId + 1;

    final replacement = await swapPlannedMeal(
      dayNumber: day.dayNumber,
      mealType: target.normalizedType,
      expectedPlanId: plan.id,
      expectedMeal: target,
    );

    // Reject results belonging to outdated operations.

    if (!_isCurrentRequest(expectedRequestId) ||
        replacement == null) {
      return null;
    }

    final committedMeal = state.getPlannedMeal(
      dayNumber: day.dayNumber,
      mealType: target.normalizedType,
    );

    // Increment the cursor only when the exact
    // replacement remains committed to the current plan.

    if (!identical(committedMeal, replacement)) {
      return null;
    }

    _swapCursor++;

    return replacement;
  }



  // ==========================================================
  // Replace exactly one meal in the selected plan day.
  //
  // Preserve plan identity, immutable snapshots and
  // previously attempted persistence operations.
  // ==========================================================

  Future<PlannedMeal?> swapPlannedMeal({
    required int dayNumber,
    required String mealType,
    String? expectedPlanId,
    PlannedMeal? expectedMeal,
  }) async {
    final plan = state.plan;

    final prompt = _activePlanPrompt;

    final repository = _repository;

    final normalizedType =
    NutriAiState.normalizeMealType(
      mealType,
    );

    // ========================================================
    // Validate operation availability.
    // ========================================================

    if (!_canStartOperation ||
        plan == null ||
        prompt == null ||
        prompt.trim().isEmpty ||
        !supportsTargetedMealSwap ||
        repository is! AiTargetedMealSwapRepository ||
        !state.canSwapPlannedMeal(
          dayNumber: dayNumber,
          mealType: normalizedType,
        )) {
      return null;
    }

    // ========================================================
    // Reject actions from an outdated plan.
    // ========================================================

    if (expectedPlanId != null &&
        expectedPlanId != plan.id) {
      return null;
    }

    final dayIndex = plan.days.indexWhere(
          (day) => day.dayNumber == dayNumber,
    );

    if (dayIndex < 0) {
      return null;
    }

    final day = plan.days[dayIndex];

    final mealIndex = day.meals.indexWhere(
          (meal) =>
      meal.normalizedType == normalizedType,
    );

    if (mealIndex < 0) {
      return null;
    }

    final target = day.meals[mealIndex];

    // Reject stale meal cards.

    if (expectedMeal != null &&
        !identical(expectedMeal, target)) {
      return null;
    }

    // ========================================================
    // Capture every meal currently included in the plan.
    // ========================================================

    final exclusions =
    List<PlannedMeal>.unmodifiable([
      for (final plannedDay in plan.days)
        ...plannedDay.meals,
    ]);

    // A previously saved or potentially saved plan
    // must never be overwritten with modified content.

    final requiresRevision =
        state.requiresNewPlanIdentity;

    final swapRepository =
    repository as AiTargetedMealSwapRepository;

    final requestId = ++_requestId;

    // ========================================================
    // Begin targeted loading.
    // ========================================================

    emit(
      state.copyWith(
        swappingMeal: true,
        swappingDayNumber: dayNumber,
        swappingMealType: normalizedType,
        clearError: true,
        clearPlanOperationError: true,
      ),
    );

    try {
      // ======================================================
      // Verify the original authentication session.
      // ======================================================

      _ensurePlanSession();

      final replacement =
      await swapRepository.swapTargetedMeal(
        planId: plan.id,
        prompt: prompt,
        dayNumber: dayNumber,
        currentMeal: target,
        excludedMeals: exclusions,
      );

      if (!_isCurrentRequest(requestId)) {
        return null;
      }

      _ensurePlanSession();

      if (!identical(state.plan, plan)) {
        return null;
      }

      // ======================================================
      // Independently validate the replacement.
      // ======================================================

      _validatePlannedMealNutrition(
        replacement,
        expectedMealType: normalizedType,
      );

      // Reject duplicate meal content.

      for (final excluded in exclusions) {
        if (_hasDuplicatePlannedMeal(
          replacement,
          excluded,
        )) {
          throw const FormatException(
            'The replacement duplicates '
                'an existing planned meal.',
          );
        }
      }

      // ======================================================
      // Freeze the replacement.
      // ======================================================

      final replacementSnapshot = PlannedMeal(
        type: normalizedType,
        foods: List<PlannedFood>.unmodifiable([
          for (final food in replacement.foods)
            PlannedFood(
              name: food.name,
              grams: food.grams,
              calories: food.calories,
              proteinGrams: food.proteinGrams,
              carbsGrams: food.carbsGrams,
              fatGrams: food.fatGrams,
            ),
        ]),
      );

      // ======================================================
      // Replace exactly one meal.
      // ======================================================

      final updatedMeals =
      List<PlannedMeal>.from(
        day.meals,
      );

      updatedMeals[mealIndex] =
          replacementSnapshot;

      final updatedDay = PlannedDay(
        dayNumber: day.dayNumber,
        meals: List<PlannedMeal>.unmodifiable(
          updatedMeals,
        ),
      );

      // Preserve all other days.

      final updatedDays =
      List<PlannedDay>.from(
        plan.days,
      );

      updatedDays[dayIndex] = updatedDay;

      // ======================================================
      // Resolve the plan identity.
      // ======================================================

      var updatedPlanId = plan.id;

      if (requiresRevision) {
        do {
          updatedPlanId =
              _generatePlanRevisionId();
        } while (updatedPlanId == plan.id);
      }

      // ======================================================
      // Create a complete immutable updated plan.
      // ======================================================

      final updatedPlan =
      MealPlanModel.snapshot(
        MealPlanEntity(
          id: updatedPlanId,
          title: plan.title,
          days: List<PlannedDay>.unmodifiable(
            updatedDays,
          ),
          createdAt: plan.createdAt,
        ),
      );

      // ======================================================
      // Validate the entire updated plan.
      // ======================================================

      _validateGeneratedPlan(updatedPlan);

      if (updatedPlan.dayCount != plan.dayCount ||
          updatedPlan.mealCount != plan.mealCount) {
        throw const FormatException(
          'The replacement changed '
              'the meal plan structure.',
        );
      }

      // ======================================================
      // Final request and session verification.
      // ======================================================

      _ensurePlanSession();

      if (!_isCurrentRequest(requestId) ||
          !identical(state.plan, plan)) {
        return null;
      }

      final committedMeal =
      updatedPlan.days[dayIndex].meals[mealIndex];

      // ======================================================
      // Commit the successful replacement.
      // ======================================================

      emit(
        state.copyWith(
          status: NutriAiStatus.success,
          plan: updatedPlan,
          planSaved: false,
          planSaveAttempted: false,
          clearSwapping: true,
          clearPlanOperationError: true,
          clearError: true,
        ),
      );

      return committedMeal;
    } catch (error) {
      if (!_isCurrentRequest(requestId)) {
        return null;
      }

      // ======================================================
      // Classify the actual replacement failure.
      // ======================================================

      final failure = _classifyFailure(
        error,
        operation:
        NutriAiOperation.swapPlannedMeal,
      );

      if (_handleSessionFailure(failure)) {
        return null;
      }

      if (!_hasValidPlanSession()) {
        _invalidatePlanSession(
          failure: const NutriAiFailure(
            type: NutriAiFailureType.sessionChanged,
            operation:
            NutriAiOperation.swapPlannedMeal,
          ),
        );

        return null;
      }

      debugPrint(
        '[NutriAI] swapPlannedMeal failed: '
            '${failure.type.name}',
      );

      // ======================================================
      // Preserve the original plan on ordinary failures.
      //
      // Do not change its identity, saved status,
      // original prompt or save-attempt status.
      // ======================================================

      emit(
        state.copyWith(
          clearSwapping: true,
          planOperationFailure: failure,
        ),
      );

      return null;
    } finally {
      // Release loading only for the current request.

      if (_isCurrentRequest(requestId) &&
          state.isSwappingPlannedMealOperation) {
        emit(
          state.copyWith(
            clearSwapping: true,
          ),
        );
      }
    }
  }


  // ==========================================================
  // Detect duplicate planned meal content.
  // ==========================================================

  static bool _hasDuplicatePlannedMeal(
      PlannedMeal first,
      PlannedMeal second,
      ) {
    final firstNames = first.foods
        .map(
          (food) => _normalizeRecipeText(
        food.name,
      ),
    )
        .where(
          (name) => name.isNotEmpty,
    )
        .toSet();

    final secondNames = second.foods
        .map(
          (food) => _normalizeRecipeText(
        food.name,
      ),
    )
        .where(
          (name) => name.isNotEmpty,
    )
        .toSet();

    if (firstNames.isEmpty ||
        secondNames.isEmpty) {
      return false;
    }

    return firstNames.length ==
        secondNames.length &&
        firstNames.containsAll(
          secondNames,
        );
  }


  // ==========================================================
  // Save the current meal plan with typed failure handling.
  //
  // Preserve idempotent retries and uncertain remote writes.
  // ==========================================================

  Future<int> savePlan({
    String? expectedPlanId,
    MealPlanEntity? expectedPlan,
  }) async {
    final plan = state.plan;

    // ========================================================
    // Validate operation availability.
    // ========================================================

    if (!_canStartOperation ||
        !state.canSavePlan ||
        plan == null) {
      return 0;
    }

    // ========================================================
    // Reject outdated plan actions.
    // ========================================================

    if (expectedPlanId != null &&
        expectedPlanId != plan.id) {
      return 0;
    }

    if (expectedPlan != null &&
        !identical(expectedPlan, plan)) {
      return 0;
    }

    final requestId = ++_requestId;

    bool persistenceAttempted = false;

    // ========================================================
    // Begin saving without removing the original plan.
    // ========================================================

    emit(
      state.copyWith(
        savingPlan: true,
        clearPlanOperationError: true,
        clearError: true,
      ),
    );

    try {
      // ======================================================
      // Verify the original authentication session.
      // ======================================================

      _ensurePlanSession();

      // ======================================================
      // Capture and validate an immutable plan snapshot.
      // ======================================================

      final snapshot =
      MealPlanModel.snapshot(plan);

      _validateGeneratedPlan(snapshot);

      final expectedMealCount =
          snapshot.mealCount;

      if (expectedMealCount <= 0) {
        throw const FormatException(
          'Cannot save an empty meal plan.',
        );
      }

      // ======================================================
      // Verify request ownership and plan identity.
      // ======================================================

      if (!_isCurrentRequest(requestId) ||
          !identical(state.plan, plan)) {
        return 0;
      }

      _ensurePlanSession();

      // ======================================================
      // Mark the save attempt BEFORE persistence.
      //
      // The server may complete the write without returning
      // a confirmed result to the application.
      // ======================================================

      persistenceAttempted = true;

      emit(
        state.copyWith(
          planSaveAttempted: true,
        ),
      );

      // ======================================================
      // Persist the complete plan.
      // ======================================================

      final savedMealCount =
      await _mealPlanRepository.savePlan(
        snapshot,
      );

      if (!_isCurrentRequest(requestId)) {
        return 0;
      }

      _ensurePlanSession();

      if (!identical(state.plan, plan)) {
        return 0;
      }

      // ======================================================
      // Validate the confirmed persistence result.
      // ======================================================

      if (savedMealCount != expectedMealCount) {
        throw const NutriAiFailure(
          type: NutriAiFailureType.persistence,
          operation: NutriAiOperation.savePlan,
        );
      }

      // ======================================================
      // Confirm the successful save.
      // ======================================================

      emit(
        state.copyWith(
          status: NutriAiStatus.success,
          planSaved: true,
          planSaveAttempted: true,
          clearSaving: true,
          clearPlanOperationError: true,
          clearError: true,
        ),
      );

      return savedMealCount;
    } catch (error) {
      if (!_isCurrentRequest(requestId)) {
        return 0;
      }

      // ======================================================
      // Classify the actual persistence failure.
      // ======================================================

      final classifiedFailure = _classifyFailure(
        error,
        operation: NutriAiOperation.savePlan,
      );

      // Authentication failures take precedence.

      if (_handleSessionFailure(classifiedFailure)) {
        return 0;
      }

      if (!_hasValidPlanSession()) {
        _invalidatePlanSession(
          failure: const NutriAiFailure(
            type: NutriAiFailureType.sessionChanged,
            operation: NutriAiOperation.savePlan,
          ),
        );

        return 0;
      }

      // ======================================================
      // Distinguish local validation failures from
      // unconfirmed persistence operations.
      // ======================================================

      final failure =
      !persistenceAttempted &&
          error is FormatException
          ? const NutriAiFailure(
        type: NutriAiFailureType.invalidInput,
        operation:
        NutriAiOperation.savePlan,
      )
          : classifiedFailure;

      debugPrint(
        '[NutriAI] savePlan failed: '
            '${failure.type.name}',
      );

      // ======================================================
      // Preserve the original plan and its identity.
      //
      // Never reset planSaveAttempted after an uncertain
      // write, including earlier save attempts.
      // ======================================================

      emit(
        state.copyWith(
          planSaved: false,
          planSaveAttempted:
          state.planSaveAttempted ||
              persistenceAttempted,
          clearSaving: true,
          planOperationFailure: failure,
        ),
      );

      return 0;
    } finally {
      // Always release saving for the current operation.

      if (_isCurrentRequest(requestId) &&
          state.savingPlan) {
        emit(
          state.copyWith(
            clearSaving: true,
          ),
        );
      }
    }
  }


  // ==========================================================
  // Generate an independent plan revision identity.
  // ==========================================================

  static String _generatePlanRevisionId() {
    final bytes = List<int>.generate(
      16,
          (_) => _planRandom.nextInt(256),
    );

    final token = bytes
        .map(
          (byte) => byte
          .toRadixString(16)
          .padLeft(2, '0'),
    )
        .join();

    return 'ai_plan_revision_$token';
  }

  // ==========================================================
  // Dispose subscriptions and pending requests.
  // ==========================================================

  @override
  Future<void> close() async {
    _isClosing = true;

    _sessionInvalidated = true;

    _activeRecommendationPrompt = null;
    _activePlanPrompt = null;

    _hasCapturedPlanSession = false;
    _planSession = null;

    _hasCapturedMealSession = false;
    _mealSession = null;

    _authSession = null;

    _swapCursor = 0;

    _requestId++;
    _plannedRecipesWatchId++;

    _failedChatMessage = null;

    _hasStartedPlannedRecipesWatch = false;

    _plannedRecipesCheckTimer?.cancel();
    _plannedRecipesCheckTimer = null;

    final plannedSubscription =
        _plannedRecipesSubscription;

    final authSubscription =
        _authSessionSubscription;

    _plannedRecipesSubscription = null;
    _authSessionSubscription = null;

    try {
      await Future.wait<void>([
        _cancelDetachedSubscription(
          plannedSubscription,
        ),
        _cancelDetachedSubscription(
          authSubscription,
        ),
      ]);
    } finally {
      await super.close();
    }
  }
}
