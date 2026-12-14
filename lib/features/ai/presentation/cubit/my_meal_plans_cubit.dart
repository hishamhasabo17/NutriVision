
import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';

import 'package:nutrivision/core/services/auth_session_service.dart';

import 'package:nutrivision/features/ai/domain/entities/meal_plan_entity.dart';
import 'package:nutrivision/features/ai/domain/repositories/meal_plan_repository.dart';

import 'my_meal_plans_state.dart';

class MyMealPlansCubit extends Cubit<MyMealPlansState> {
  final MealPlanRepository repository;

  final AuthSessionService authSessionService;

  AuthSessionSnapshot? _session;

  StreamSubscription<AuthSessionSnapshot>?
  _sessionSubscription;

  int _requestRevision = 0;

  bool _closing = false;

  static const Duration _readTimeout =
  Duration(seconds: 20);

  MyMealPlansCubit({
    required this.repository,
    required this.authSessionService,
  }) : super(const MyMealPlansState()) {
    _initializeSession();
  }

  // ==========================================================
  // Original authentication session.
  // ==========================================================

  void _initializeSession() {
    try {
      final session = authSessionService.capture();

      authSessionService.ensureCurrent(session);

      if (!session.isAuthenticated) {
        _invalidateSession(
          MyMealPlansError.authenticationRequired,
        );

        return;
      }

      _session = session;

      _sessionSubscription =
          authSessionService.changes.listen(
                (_) {
              if (!_hasCurrentSession()) {
                _invalidateSession(
                  MyMealPlansError.sessionChanged,
                );
              }
            },
            onError: (Object error, StackTrace stackTrace) {
              _invalidateSession(
                MyMealPlansError.sessionChanged,
              );
            },
            onDone: () {
              _invalidateSession(
                MyMealPlansError.sessionChanged,
              );
            },
          );

      if (!_hasCurrentSession()) {
        _invalidateSession(
          MyMealPlansError.sessionChanged,
        );
      }
    } on AuthSessionRequiredException {
      _invalidateSession(
        MyMealPlansError.authenticationRequired,
      );
    } catch (_) {
      _invalidateSession(
        MyMealPlansError.sessionChanged,
      );
    }
  }

  bool _hasCurrentSession() {
    final session = _session;

    if (_closing ||
        isClosed ||
        state.isSessionInvalid ||
        session == null ||
        !session.isAuthenticated) {
      return false;
    }

    try {
      return authSessionService.isCurrent(session);
    } catch (_) {
      return false;
    }
  }

  bool get hasCurrentSession =>
      _hasCurrentSession();

  void _invalidateSession(
      MyMealPlansError error,
      ) {
    if (_closing ||
        isClosed ||
        state.isSessionInvalid) {
      return;
    }

    _requestRevision++;

    _session = null;

    emit(
      MyMealPlansState(
        status: MyMealPlansStatus.sessionInvalid,
        error: error,
      ),
    );
  }

  bool _ensureSession() {
    if (_closing || isClosed) {
      return false;
    }

    if (!_hasCurrentSession()) {
      _invalidateSession(
        MyMealPlansError.sessionChanged,
      );

      return false;
    }

    return true;
  }

  // ==========================================================
  // Request lifecycle protection.
  // ==========================================================

  bool _acceptResult(int revision) {
    if (_closing ||
        isClosed ||
        revision != _requestRevision) {
      return false;
    }

    return _ensureSession();
  }

  // ==========================================================
  // Validate and freeze returned plans.
  // ==========================================================

  List<MealPlanEntity> _validatePlans(
      List<MealPlanEntity> plans,
      ) {
    final ids = <String>{};

    final snapshots = <MealPlanEntity>[];

    for (final plan in plans) {
      if (!plan.isValid ||
          !ids.add(plan.id)) {
        throw const FormatException(
          'Invalid saved meal plans.',
        );
      }

      snapshots.add(
        MealPlanEntity(
          id: plan.id,
          title: plan.title,
          createdAt: plan.createdAt,
          days: List<PlannedDay>.unmodifiable(
            plan.days.map(
                  (day) => PlannedDay(
                dayNumber: day.dayNumber,
                meals: List<PlannedMeal>.unmodifiable(
                  day.meals.map(
                        (meal) => PlannedMeal(
                      type: meal.type,
                      foods:
                      List<PlannedFood>.unmodifiable(
                        meal.foods,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
    }

    snapshots.sort((first, second) {
      final dateComparison =
      second.createdAt.compareTo(
        first.createdAt,
      );

      if (dateComparison != 0) {
        return dateComparison;
      }

      return first.id.compareTo(second.id);
    });

    return List<MealPlanEntity>.unmodifiable(
      snapshots,
    );
  }

  // ==========================================================
  // Load saved plans.
  // ==========================================================

  Future<void> loadPlans() async {
    if (!_ensureSession() ||
        !state.canRefresh) {
      return;
    }

    final revision = ++_requestRevision;

    emit(
      const MyMealPlansState(
        status: MyMealPlansStatus.loading,
      ),
    );

    try {
      final plans = await repository
          .getSavedPlans()
          .timeout(_readTimeout);

      if (!_acceptResult(revision)) {
        return;
      }

      final validated = _validatePlans(plans);

      emit(
        MyMealPlansState(
          status: MyMealPlansStatus.loaded,
          plans: validated,
        ),
      );
    } catch (_) {
      if (!_acceptResult(revision)) {
        return;
      }

      emit(
        const MyMealPlansState(
          status: MyMealPlansStatus.failure,
          error: MyMealPlansError.loadFailed,
        ),
      );
    }
  }

  Future<void> refresh() => loadPlans();

  // ==========================================================
  // Delete one exact saved meal plan.
  // ==========================================================

  Future<bool> deletePlan(String planId) async {
    if (!_ensureSession() ||
        !state.canDelete ||
        state.planById(planId) == null) {
      return false;
    }

    final deletionRepository = repository;

    if (deletionRepository
    is! SavedMealPlanDeletionRepository) {
      emit(
        MyMealPlansState(
          status: MyMealPlansStatus.loaded,
          plans: state.plans,
          error: MyMealPlansError.unsupportedDeletion,
        ),
      );

      return false;
    }

    final revision = ++_requestRevision;

    final previousPlans = state.plans;

    emit(
      MyMealPlansState(
        status: MyMealPlansStatus.loaded,
        plans: previousPlans,
        deletingPlanId: planId,
      ),
    );

    bool deletionCompleted = false;

    try {
      // Never automatically repeat a delete request.

      await (deletionRepository
      as SavedMealPlanDeletionRepository)
          .deleteSavedPlan(planId);

      deletionCompleted = true;

      if (!_acceptResult(revision)) {
        return false;
      }

      // Confirm the final persisted state.

      final plans = await repository
          .getSavedPlans()
          .timeout(_readTimeout);

      if (!_acceptResult(revision)) {
        return false;
      }

      final validated = _validatePlans(plans);

      final stillExists = validated.any(
            (plan) => plan.id == planId,
      );

      emit(
        MyMealPlansState(
          status: MyMealPlansStatus.loaded,
          plans: validated,
          error: stillExists
              ? MyMealPlansError.deletionUnconfirmed
              : null,
        ),
      );

      return !stillExists;
    } catch (_) {
      if (!_acceptResult(revision)) {
        return false;
      }

      // A failed write may have reached the server.
      // Reconcile using a read, not another write.

      try {
        final plans = await repository
            .getSavedPlans()
            .timeout(_readTimeout);

        if (!_acceptResult(revision)) {
          return false;
        }

        final validated = _validatePlans(plans);

        final stillExists = validated.any(
              (plan) => plan.id == planId,
        );

        emit(
          MyMealPlansState(
            status: MyMealPlansStatus.loaded,
            plans: validated,
            error: stillExists
                ? MyMealPlansError.deleteFailed
                : null,
          ),
        );

        return !stillExists;
      } catch (_) {
        if (!_acceptResult(revision)) {
          return false;
        }

        // Do not expose stale plans when their current
        // persistence state cannot be confirmed.

        emit(
          MyMealPlansState(
            status: MyMealPlansStatus.failure,
            error: deletionCompleted
                ? MyMealPlansError.deletionUnconfirmed
                : MyMealPlansError.deleteFailed,
          ),
        );

        return false;
      }
    }
  }

  // ==========================================================
  // Lifecycle cleanup.
  // ==========================================================

  @override
  Future<void> close() async {
    if (_closing || isClosed) {
      return;
    }

    _closing = true;

    _requestRevision++;

    _session = null;

    try {
      await _sessionSubscription?.cancel();
    } finally {
      _sessionSubscription = null;

      await super.close();
    }
  }
}
