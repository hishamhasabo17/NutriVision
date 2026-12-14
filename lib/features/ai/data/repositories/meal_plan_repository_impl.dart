
import 'dart:convert';

import 'package:nutrivision/core/services/auth_session_service.dart';

import 'package:nutrivision/features/ai/data/datasources/meal_plan_remote_datasource.dart';
import 'package:nutrivision/features/ai/data/mappers/nutri_ai_exception_mapper.dart';
import 'package:nutrivision/features/ai/data/models/meal_plan_model.dart';

import 'package:nutrivision/features/ai/domain/entities/meal_plan_entity.dart';
import 'package:nutrivision/features/ai/domain/failures/nutri_ai_failure.dart';
import 'package:nutrivision/features/ai/domain/repositories/meal_plan_repository.dart';

import 'package:nutrivision/features/meal_tracking/data/datasources/meal_mock_datasource.dart';


class MealPlanRepositoryImpl
    implements
        MealPlanRepository,
        MealPlanSessionGuard,
        SavedMealPlanDeletionRepository {
  final MealPlanRemoteDataSource? remote;

  final MealMockDataSource localMeals;

  final AuthSessionService? authSessionService;

  const MealPlanRepositoryImpl({
    required this.remote,
    required this.localMeals,
    this.authSessionService,
  });

  // ==========================================================
  // Central authentication and persistence error protection.
  //
  // Protect the complete repository operation:
  //
  // - Capture the original authentication session.
  // - Validate input.
  // - Execute persistence or retrieval.
  // - Validate the returned result.
  // - Reject outdated session results.
  // - Preserve typed failures and stack traces.
  // ==========================================================

  Future<T> _runWithSession<T>(
      Future<T> Function(
          String? expectedUid,
          ) execute, {
        required NutriAiOperation operation,
      }) async {
    final service = authSessionService;

    AuthSessionSnapshot? session;

    String? expectedUid;

    bool uidCaptured = false;

    try {
      // ======================================================
      // Capture the original central authentication session.
      // ======================================================

      if (service != null) {
        final capturedSession =
        service.capture();

        session = capturedSession;

        service.ensureCurrent(
          capturedSession,
        );

        if (!capturedSession.isAuthenticated) {
          throw const AuthSessionRequiredException();
        }
      }

      // ======================================================
      // Capture the existing UID-based session.
      //
      // Mock mode intentionally returns null.
      // ======================================================

      expectedUid = captureSession();

      uidCaptured = true;

      ensureSession(
        expectedUid,
      );

      // ======================================================
      // Verify consistency between the central session
      // and the remote account.
      // ======================================================

      if (remote != null &&
          session != null &&
          session.uid != expectedUid) {
        throw const AuthSessionChangedException();
      }

      if (service != null && session != null) {
        service.ensureCurrent(
          session,
        );
      }

      // ======================================================
      // Execute the complete persistence operation.
      // ======================================================

      final result = await execute(
        expectedUid,
      );

      // ======================================================
      // Verify the original UID after completion.
      // ======================================================

      ensureSession(
        expectedUid,
      );

      // ======================================================
      // Verify the original central session generation.
      // ======================================================

      if (service != null && session != null) {
        service.ensureCurrent(
          session,
        );
      }

      return result;
    } catch (error, stackTrace) {
      Object effectiveError = error;

      StackTrace effectiveStackTrace =
          stackTrace;

      // ======================================================
      // Authentication failures take precedence over
      // ordinary persistence or infrastructure failures.
      // ======================================================

      try {
        if (service != null && session != null) {
          service.ensureCurrent(
            session,
          );
        }

        if (uidCaptured) {
          ensureSession(
            expectedUid,
          );
        }
      } catch (
      sessionError,
      sessionStackTrace
      ) {
        effectiveError =
            sessionError;

        effectiveStackTrace =
            sessionStackTrace;
      }

      // ======================================================
      // Preserve existing typed failures.
      //
      // Classify infrastructure exceptions using the
      // correct persistence or retrieval context.
      // ======================================================

      final failure =
      NutriAiExceptionMapper.fromError(
        effectiveError,

        operation: operation,
      );

      // ======================================================
      // Preserve the effective stack trace.
      //
      // Never expose raw Firebase exceptions, account IDs,
      // document paths or stored payloads to the UI.
      // ======================================================

      Error.throwWithStackTrace(
        failure,

        effectiveStackTrace,
      );
    }
  }

  // ==========================================================
  // Repository operating mode.
  // ==========================================================

  @override
  bool get isRemote =>
      remote != null;

  // ==========================================================
  // Authentication session protection.
  //
  // Preserve the existing MealPlanSessionGuard interface
  // while replacing raw StateErrors with typed exceptions.
  // ==========================================================

  @override
  String? captureSession() {
    final remoteDataSource =
        remote;

    // ========================================================
    // Mock mode does not require Firebase authentication.
    // ========================================================

    if (remoteDataSource == null) {
      return null;
    }

    final uid =
        remoteDataSource.uid;

    if (uid == null ||
        uid.trim().isEmpty) {
      throw const AuthSessionRequiredException();
    }

    return uid;
  }

  @override
  void ensureSession(
      String? expectedUid,
      ) {
    final remoteDataSource =
        remote;

    // ========================================================
    // Mock mode uses local in-memory storage.
    // ========================================================

    if (remoteDataSource == null) {
      return;
    }

    // ========================================================
    // A valid original account identity is required.
    // ========================================================

    if (expectedUid == null ||
        expectedUid.trim().isEmpty) {
      throw const AuthSessionRequiredException();
    }

    // ========================================================
    // Reject operations belonging to a different account.
    // ========================================================

    if (remoteDataSource.uid != expectedUid) {
      throw const AuthSessionChangedException();
    }
  }

  // ==========================================================
  // Public meal plan persistence entry point.
  //
  // All persistence operations use the savePlan context.
  // ==========================================================

  @override
  Future<int> savePlan(
      MealPlanEntity plan,
      ) {
    return _runWithSession<int>(
          (expectedUid) => _savePlanInternal(
        plan,

        expectedUid: expectedUid,
      ),

      operation:
      NutriAiOperation.savePlan,
    );
  }

  // ==========================================================
  // Save a complete validated meal plan.
  //
  // Preserve atomic and idempotent persistence in both
  // live and mock operating modes.
  // ==========================================================

  Future<int> _savePlanInternal(
      MealPlanEntity plan, {
        required String? expectedUid,
      }) async {
    // ========================================================
    // Verify the original account before processing input.
    // ========================================================

    ensureSession(
      expectedUid,
    );

    // ========================================================
    // Validate original input before persistence begins.
    // ========================================================

    if (!plan.isValid) {
      throw const NutriAiFailure(
        type:
        NutriAiFailureType.invalidInput,

        operation:
        NutriAiOperation.savePlan,
      );
    }

    _validatePlanIdentity(
      plan.id,
    );

    // ========================================================
    // Validate and freeze the complete meal plan.
    //
    // A known snapshot validation failure at this stage
    // represents invalid input, not an uncertain write.
    // ========================================================

    final MealPlanEntity snapshot;

    try {
      snapshot =
          MealPlanModel.snapshot(
            plan,
          );
    } on FormatException catch (_, stackTrace) {
      Error.throwWithStackTrace(
        const NutriAiFailure(
          type:
          NutriAiFailureType.invalidInput,

          operation:
          NutriAiOperation.savePlan,
        ),

        stackTrace,
      );
    }

    _validatePlanIdentity(
      snapshot.id,
    );

    // ========================================================
    // Verify the final immutable plan.
    // ========================================================

    if (!snapshot.isValid) {
      throw const NutriAiFailure(
        type:
        NutriAiFailureType.invalidInput,

        operation:
        NutriAiOperation.savePlan,
      );
    }

    final expectedMealCount =
        snapshot.mealCount;

    if (expectedMealCount <= 0) {
      throw const NutriAiFailure(
        type:
        NutriAiFailureType.invalidInput,

        operation:
        NutriAiOperation.savePlan,
      );
    }

    final remoteDataSource =
        remote;

    // ========================================================
    // Live mode.
    // ========================================================

    if (remoteDataSource != null) {
      final uid =
          expectedUid;

      if (uid == null) {
        throw const AuthSessionRequiredException();
      }

      // ======================================================
      // Verify ownership immediately before persistence.
      // ======================================================

      ensureSession(
        uid,
      );

      // ======================================================
      // Remote persistence is atomic and idempotent.
      //
      // Repeated identical saves do not create another
      // document or modify existing timestamps.
      //
      // Never automatically repeat a failed write.
      // ======================================================

      await remoteDataSource.savePlan(
        uid: uid,

        plan: snapshot,
      );

      // ======================================================
      // Accept completion only for the original account.
      // ======================================================

      ensureSession(
        uid,
      );

      return expectedMealCount;
    }

    // ========================================================
    // Mock mode.
    //
    // The local data source owns the complete plan and
    // all related planned meal snapshots.
    //
    // Never save individual meals as a fallback.
    // ========================================================

    final savedMealCount =
    await localMeals.saveMealPlan(
      snapshot,
    );

    ensureSession(
      expectedUid,
    );

    // ========================================================
    // Verify the persistence result.
    //
    // An unexpected count does not establish whether
    // some or all of the mutation was committed.
    // ========================================================

    if (savedMealCount != expectedMealCount) {
      throw const NutriAiFailure(
        type:
        NutriAiFailureType.persistence,

        operation:
        NutriAiOperation.savePlan,
      );
    }

    return savedMealCount;
  }



// ============================================================
// Delete a saved meal plan within the original session.
// ============================================================

  @override
  Future<void> deleteSavedPlan(
      String planId,
      ) {
    return _runWithSession<void>(
          (expectedUid) async {
        ensureSession(expectedUid);

        _validatePlanIdentity(planId);

        final remoteDataSource = remote;

        if (remoteDataSource != null) {
          final uid = expectedUid;

          if (uid == null) {
            throw const AuthSessionRequiredException();
          }

          await remoteDataSource.deleteSavedPlan(
            uid: uid,
            planId: planId,
          );

          ensureSession(uid);

          return;
        }

        // Mock mode only.

        await localMeals.deleteSavedMealPlan(
          planId,
        );

        ensureSession(expectedUid);
      },

      operation: NutriAiOperation.savePlan,
    );
  }


  // ==========================================================
  // Public saved plans retrieval entry point.
  //
  // Loading saved plans is a storage-related read,
  // not a persistence mutation.
  // ==========================================================

  @override
  Future<List<MealPlanEntity>> getSavedPlans() {
    return _runWithSession<List<MealPlanEntity>>(
          (expectedUid) => _getSavedPlansInternal(
        expectedUid: expectedUid,
      ),

      operation:
      NutriAiOperation.loadSavedPlans,
    );
  }

  // ==========================================================
  // Retrieve saved meal plans.
  //
  // Never replace a failed authoritative retrieval
  // with mock data or an artificial empty list.
  // ==========================================================

  Future<List<MealPlanEntity>>
  _getSavedPlansInternal({
    required String? expectedUid,
  }) async {
    // ========================================================
    // Verify the original account.
    // ========================================================

    ensureSession(
      expectedUid,
    );

    final remoteDataSource =
        remote;

    final List<MealPlanEntity> plans;

    // ========================================================
    // Live mode.
    // ========================================================

    if (remoteDataSource != null) {
      final uid =
          expectedUid;

      if (uid == null) {
        throw const AuthSessionRequiredException();
      }

      plans =
      await remoteDataSource.getSavedPlans(
        uid: uid,
      );

      ensureSession(
        uid,
      );
    } else {
      // ======================================================
      // Mock mode.
      // ======================================================

      plans =
      await localMeals.getSavedMealPlans();

      ensureSession(
        expectedUid,
      );
    }

    // ========================================================
    // Validate and freeze returned plans.
    //
    // A malformed persisted plan represents a storage
    // failure rather than invalid user input.
    // ========================================================

    final snapshots =
    <MealPlanEntity>[];

    final seenIds =
    <String>{};

    for (final plan in plans) {
      try {
        // ====================================================
        // Validate the returned plan before snapshot creation.
        // ====================================================

        if (!plan.isValid) {
          throw const FormatException(
            'Invalid stored meal plan.',
          );
        }

        _validatePlanIdentity(
          plan.id,
        );

        // ====================================================
        // Create an immutable detached snapshot.
        // ====================================================

        final snapshot =
        MealPlanModel.snapshot(
          plan,
        );

        // ====================================================
        // Validate the final snapshot.
        // ====================================================

        if (!snapshot.isValid ||
            snapshot.mealCount <= 0) {
          throw const FormatException(
            'Invalid stored meal plan snapshot.',
          );
        }

        _validatePlanIdentity(
          snapshot.id,
        );

        // ====================================================
        // Reject duplicate stored identities.
        //
        // Do not silently discard malformed or duplicate
        // plans and publish an incomplete result.
        // ====================================================

        if (!seenIds.add(snapshot.id)) {
          throw const FormatException(
            'Duplicate saved meal plan identity.',
          );
        }

        snapshots.add(
          snapshot,
        );
      } on ArgumentError catch (_, stackTrace) {
        // ====================================================
        // Invalid stored identities must not be classified
        // as invalid user input.
        // ====================================================

        Error.throwWithStackTrace(
          const NutriAiFailure(
            type:
            NutriAiFailureType.persistence,

            operation:
            NutriAiOperation.loadSavedPlans,
          ),

          stackTrace,
        );
      } on FormatException catch (_, stackTrace) {
        // ====================================================
        // Stored data could not be verified.
        // ====================================================

        Error.throwWithStackTrace(
          const NutriAiFailure(
            type:
            NutriAiFailureType.persistence,

            operation:
            NutriAiOperation.loadSavedPlans,
          ),

          stackTrace,
        );
      }
    }

    // ========================================================
    // Deterministic ordering.
    //
    // Newest planned dates first.
    // Use plan identity as a deterministic tie-breaker.
    // ========================================================

    snapshots.sort((first, second) {
      final firstDate =
      DateTime.utc(
        first.createdAt.year,

        first.createdAt.month,

        first.createdAt.day,
      );

      final secondDate =
      DateTime.utc(
        second.createdAt.year,

        second.createdAt.month,

        second.createdAt.day,
      );

      final dateComparison =
      secondDate.compareTo(
        firstDate,
      );

      if (dateComparison != 0) {
        return dateComparison;
      }

      return first.id.compareTo(
        second.id,
      );
    });

    // ========================================================
    // Final original-account verification.
    //
    // The public operation wrapper independently checks
    // the original central authentication session.
    // ========================================================

    ensureSession(
      expectedUid,
    );

    // ========================================================
    // A genuinely empty successful retrieval remains valid.
    //
    // Never substitute an empty collection for a failure.
    // ========================================================

    return List<MealPlanEntity>.unmodifiable(
      snapshots,
    );
  }

  // ==========================================================
  // Shared persistence identity validation.
  //
  // Preserve Firestore document identity restrictions.
  // ==========================================================

  static void _validatePlanIdentity(
      String planId,
      ) {
    if (planId.trim().isEmpty ||
        planId != planId.trim() ||
        planId.contains('/') ||
        planId == '.' ||
        planId == '..' ||
        planId.startsWith('recipe_') ||
        (planId.startsWith('__') &&
            planId.endsWith('__')) ||
        utf8.encode(planId).length > 1500) {
      throw ArgumentError(
        'Invalid meal plan identity.',
      );
    }
  }
}
