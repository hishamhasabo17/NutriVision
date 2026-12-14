import 'dart:convert';
import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:nutrivision/features/ai/data/models/meal_plan_firestore_mapper.dart';
import 'package:nutrivision/features/ai/domain/entities/meal_plan_entity.dart';
import 'package:nutrivision/features/recommendations/domain/entities/recipe_entity.dart';
import 'package:flutter/foundation.dart' show debugPrint, kDebugMode;
import 'package:nutrivision/features/ai/data/models/meal_plan_model.dart';
import 'package:nutrivision/core/services/auth_session_service.dart';
import 'package:nutrivision/features/ai/data/mappers/nutri_ai_exception_mapper.dart';
import 'package:nutrivision/features/ai/domain/failures/nutri_ai_failure.dart';
class MealPlanRemoteDataSource {
  static const String plansCollection = 'meal_plans';

  final FirebaseFirestore firestore;
  final FirebaseAuth auth;

  final AuthSessionService? authSessionService;

  MealPlanRemoteDataSource({
    required this.firestore,
    required this.auth,
    this.authSessionService,
  });

  // ==============================
  // Authentication
  // ==============================

  String? get uid => auth.currentUser?.uid;
  AuthSessionSnapshot? _captureSession(
      String expectedUid,
      ) {
    _ensureSession(expectedUid);

    final service = authSessionService;

    if (service == null) {
      return null;
    }

    final session = service.capture();

    if (session.uid != expectedUid) {
      throw const AuthSessionChangedException();
    }

    service.ensureCurrent(session);

    return session;
  }

  void _ensureSession(
      String expectedUid, {
        AuthSessionSnapshot? session,
      }) {
    if (expectedUid.trim().isEmpty ||
        uid != expectedUid) {
      throw const AuthSessionChangedException();
    }

    final service = authSessionService;

    if (service != null && session != null) {
      service.ensureCurrent(session);

      if (session.uid != expectedUid) {
        throw const AuthSessionChangedException();
      }
    }
  }


  static void _log(String message) {
    if (kDebugMode) {
      debugPrint('[MealPlan] $message');
    }
  }

// ==========================================================
// Central persistence failure classification.
// ==========================================================

  static NutriAiFailure _classifyFailure(
      Object error, {
        required NutriAiOperation operation,
      }) {
    return NutriAiExceptionMapper.fromError(
      error,
      operation: operation,
    );
  }

// ==========================================================
// Complete persistence operation protection.
//
// Keep validation, transactions, response processing
// and final verification associated with the original
// authentication session.
// ==========================================================

  Future<T> _runPersistenceOperation<T>({
    required String expectedUid,
    required NutriAiOperation operation,
    required Future<T> Function(
        AuthSessionSnapshot? session,
        ) execute,
  }) async {
    AuthSessionSnapshot? session;

    bool sessionCaptured = false;

    try {
      // ======================================================
      // Capture the original authentication session.
      // ======================================================

      session = _captureSession(
        expectedUid,
      );

      sessionCaptured = true;

      _ensureSession(
        expectedUid,
        session: session,
      );

      // ======================================================
      // Execute the complete operation.
      // ======================================================

      final result = await execute(
        session,
      );

      // ======================================================
      // Reject successful results from outdated sessions.
      // ======================================================

      _ensureSession(
        expectedUid,
        session: session,
      );

      return result;
    } catch (error, stackTrace) {
      Object effectiveError = error;

      StackTrace effectiveStackTrace =
          stackTrace;

      // ======================================================
      // Session failures take precedence over ordinary
      // persistence and infrastructure failures.
      // ======================================================

      if (sessionCaptured) {
        try {
          _ensureSession(
            expectedUid,
            session: session,
          );
        } catch (
        sessionError,
        sessionStackTrace
        ) {
          effectiveError = sessionError;

          effectiveStackTrace =
              sessionStackTrace;
        }
      }

      final failure = _classifyFailure(
        effectiveError,
        operation: operation,
      );

      // Never expose account IDs, document paths,
      // stored payloads or raw Firebase error messages.

      _log(
        '${operation.name} failed: '
            '${failure.type.name}',
      );

      Error.throwWithStackTrace(
        failure,
        effectiveStackTrace,
      );
    }
  }


  CollectionReference<Map<String, dynamic>> _plans(
      String uid,
      ) {
    return firestore
        .collection('users')
        .doc(uid)
        .collection(plansCollection);
  }

  // ==============================
  // Save Meal Plan
  // ==============================



  Future<void> savePlan({
    required String uid,
    required MealPlanEntity plan,
  }) async {
    // ========================================================
    // Capture the original authentication session.
    // ========================================================

    final session = _captureSession(uid);

    // ========================================================
    // Validate and freeze the complete plan.
    // ========================================================

    final snapshot = MealPlanModel.snapshot(plan);

    _validatePlanDocumentId(snapshot.id);

    // ========================================================
    // Prepare the canonical Firestore payload.
    // ========================================================

    final start = _startOfDay(
      snapshot.createdAt,
    );

    final end = start.add(
      Duration(
        days: snapshot.dayCount - 1,
      ),
    );

    final days =
    MealPlanFirestoreMapper.daysToFirestore(
      snapshot.days,
    );

    final payload = <String, dynamic>{
      'schemaVersion': 1,
      'kind': 'plan',
      'name': snapshot.title,
      'startDate': Timestamp.fromDate(start),
      'endDate': Timestamp.fromDate(end),
      'days': days,
    };

    final ref = _plans(uid).doc(
      snapshot.id,
    );

    // ========================================================
    // Atomic and idempotent persistence.
    //
    // Every transaction retry must belong to the original
    // authentication session.
    // ========================================================

    _ensureSession(
      uid,
      session: session,
    );

    try {
      await firestore.runTransaction<void>(
            (transaction) async {
          _ensureSession(
            uid,
            session: session,
          );

          final existing =
          await transaction.get(ref);

          _ensureSession(
            uid,
            session: session,
          );

          // ==================================================
          // Existing document.
          // ==================================================

          if (existing.exists) {
            final existingData = existing.data();

            if (existingData == null) {
              throw StateError(
                'Invalid existing meal plan.',
              );
            }

            final matches = _matchesPlanPayload(
              existingData,
              plan: snapshot,
              start: start,
              end: end,
            );

            if (!matches) {
              throw StateError(
                'Meal plan identity conflict.',
              );
            }

            // Confirm the original session before
            // accepting an idempotent save.

            _ensureSession(
              uid,
              session: session,
            );

            return;
          }

          // ==================================================
          // Create a new document.
          // ==================================================

          _ensureSession(
            uid,
            session: session,
          );

          transaction.set(
            ref,
            {
              ...payload,
              'createdAt':
              FieldValue.serverTimestamp(),
              'updatedAt':
              FieldValue.serverTimestamp(),
            },
          );
        },
      );
    } catch (_) {
      // Session failures take precedence over
      // ordinary persistence failures.

      _ensureSession(
        uid,
        session: session,
      );

      rethrow;
    }

    // ========================================================
    // Reject completion from an outdated session.
    // ========================================================

    _ensureSession(
      uid,
      session: session,
    );
  }



// ==========================================================
// Validate Firestore meal plan document identity.
// ==========================================================

  static void _validatePlanDocumentId(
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
        'Invalid meal plan document identity.',
      );
    }
  }

// ==========================================================
// Compare an existing plan with the requested plan.
//
// Compare canonical content rather than server-generated
// creation and update timestamps.
// ==========================================================

  static bool _matchesPlanPayload(
      Map<String, dynamic> existing, {
        required MealPlanEntity plan,
        required DateTime start,
        required DateTime end,
      }) {
    // ========================================================
    // Validate document schema and kind.
    // ========================================================

    if (existing['schemaVersion'] != 1 ||
        existing['kind'] != 'plan') {
      return false;
    }

    // ========================================================
    // Compare plan title.
    // ========================================================

    if (existing['name'] != plan.title) {
      return false;
    }

    // ========================================================
    // Compare the planned date range.
    // ========================================================

    final existingStart = _date(
      existing['startDate'],
    );

    final existingEnd = _date(
      existing['endDate'],
    );

    if (existingStart == null ||
        existingEnd == null) {
      return false;
    }

    if (!existingStart.isAtSameMomentAs(start) ||
        !existingEnd.isAtSameMomentAs(end)) {
      return false;
    }

    // ========================================================
    // Compare complete nested meal plan content.
    // ========================================================

    return MealPlanFirestoreMapper.matchesStoredDays(
      existing['days'],

      plan.days,
    );
  }



  // ==============================
  // Save Planned Recipe
  // ==============================




  Future<void> savePlannedRecipe({
    required String uid,
    required RecipeEntity recipe,
  }) {
    return _runPersistenceOperation<void>(
      expectedUid: uid,

      operation:
      NutriAiOperation.addRecommendation,

      execute: (session) async {
        // ====================================================
        // Validate the recipe identity.
        // ====================================================

        if (recipe.id.trim().isEmpty ||
            recipe.id != recipe.id.trim() ||
            recipe.title.trim().isEmpty) {
          throw ArgumentError(
            'Invalid planned recipe identity.',
          );
        }

        // ====================================================
        // Validate nutrition and rating.
        // ====================================================

        if (!recipe.calories.isFinite ||
            !recipe.proteinGrams.isFinite ||
            !recipe.carbsGrams.isFinite ||
            !recipe.fatGrams.isFinite ||
            recipe.calories < 0 ||
            recipe.proteinGrams < 0 ||
            recipe.carbsGrams < 0 ||
            recipe.fatGrams < 0 ||
            !recipe.rating.isFinite ||
            recipe.rating < 0 ||
            recipe.rating > 5) {
          throw ArgumentError(
            'Invalid planned recipe nutrition '
                'or rating.',
          );
        }

        // ====================================================
        // Validate complete recipe content.
        // ====================================================

        if (recipe.ingredients.isEmpty ||
            recipe.steps.isEmpty ||
            recipe.ingredients.any(
                  (ingredient) =>
              ingredient.trim().isEmpty,
            ) ||
            recipe.steps.any(
                  (step) =>
              step.trim().isEmpty,
            )) {
          throw ArgumentError(
            'Invalid planned recipe content.',
          );
        }

        // ====================================================
        // Preserve the deterministic document identity.
        // ====================================================

        final encodedId = base64Url
            .encode(
          utf8.encode(recipe.id),
        )
            .replaceAll('=', '');

        final documentId =
            'recipe_$encodedId';

        if (utf8.encode(documentId).length >
            1500) {
          throw ArgumentError(
            'Recipe ID exceeds the '
                'Firestore document ID limit.',
          );
        }

        final ref =
        _plans(uid).doc(documentId);

        // ====================================================
        // Capture the complete detached recipe payload.
        // ====================================================

        final payload = <String, dynamic>{
          'schemaVersion': 1,

          'kind': 'recipe',

          'name': recipe.title,

          'recipeId': recipe.id,

          'description':
          recipe.description,

          'emoji': recipe.emoji,

          'isAiGenerated':
          recipe.isAiGenerated,

          'rating': recipe.rating,

          'calories': recipe.calories,

          'proteinGrams':
          recipe.proteinGrams,

          'carbsGrams':
          recipe.carbsGrams,

          'fatGrams':
          recipe.fatGrams,

          'prepTimeLabel':
          recipe.prepTimeLabel,

          'difficulty':
          recipe.difficulty,

          'ingredients':
          List<String>.unmodifiable(
            recipe.ingredients,
          ),

          'steps':
          List<String>.unmodifiable(
            recipe.steps,
          ),
        };

        // ====================================================
        // Verify ownership before persistence.
        // ====================================================

        _ensureSession(
          uid,

          session: session,
        );

        // ====================================================
        // Atomic and idempotent planned recipe persistence.
        // ====================================================

        await firestore.runTransaction<void>(
              (transaction) async {
            _ensureSession(
              uid,

              session: session,
            );

            final existing =
            await transaction.get(ref);

            _ensureSession(
              uid,

              session: session,
            );

            if (existing.exists) {
              final existingData =
              existing.data();

              if (existingData == null) {
                throw const NutriAiFailure(
                  type:
                  NutriAiFailureType.persistence,

                  operation:
                  NutriAiOperation.addRecommendation,
                );
              }

              if (!_matchesRecipePayload(
                existingData,

                payload,
              )) {
                _log(
                  'Planned recipe identity conflict.',
                );

                throw const NutriAiFailure(
                  type:
                  NutriAiFailureType.persistence,

                  operation:
                  NutriAiOperation.addRecommendation,
                );
              }

              // Identical recipe already persisted.

              _ensureSession(
                uid,

                session: session,
              );

              return;
            }

            // ==================================================
            // Create only when the document does not exist.
            // ==================================================

            _ensureSession(
              uid,

              session: session,
            );

            transaction.set(
              ref,

              {
                ...payload,

                'createdAt':
                FieldValue.serverTimestamp(),

                'updatedAt':
                FieldValue.serverTimestamp(),
              },
            );
          },
        );

        // ====================================================
        // Verify the original session after completion.
        // ====================================================

        _ensureSession(
          uid,

          session: session,
        );
      },
    );
  }





  static bool _matchesRecipePayload(
      Map<String, dynamic> existing,
      Map<String, dynamic> expected,
      ) {
    for (final entry in expected.entries) {
      if (!existing.containsKey(entry.key)) {
        return false;
      }

      final actualValue = existing[entry.key];
      final expectedValue = entry.value;

      if (expectedValue is List) {
        if (!_sameList(
          actualValue,
          expectedValue,
        )) {
          return false;
        }
      } else if (actualValue != expectedValue) {
        return false;
      }
    }

    return true;
  }

  static bool _sameList(
      Object? actual,
      List<dynamic> expected,
      ) {
    if (actual is! List ||
        actual.length != expected.length) {
      return false;
    }

    for (var i = 0; i < expected.length; i++) {
      if (actual[i] != expected[i]) {
        return false;
      }
    }

    return true;
  }



// ============================================================
// Delete a saved meal plan.
//
// Only full meal plans belonging to the original account
// may be deleted. Planned recipes are never affected.
// ============================================================

  Future<void> deleteSavedPlan({
    required String uid,
    required String planId,
  }) async {
    final session = _captureSession(uid);

    _validatePlanDocumentId(planId);

    final reference = _plans(uid).doc(planId);

    try {
      _ensureSession(
        uid,
        session: session,
      );

      await firestore.runTransaction<void>(
            (transaction) async {
          _ensureSession(
            uid,
            session: session,
          );

          final document = await transaction.get(
            reference,
          );

          _ensureSession(
            uid,
            session: session,
          );

          // Deleting a missing plan is idempotent.

          if (!document.exists) {
            return;
          }

          final data = document.data();

          if (data == null) {
            throw const FormatException(
              'Invalid stored meal plan.',
            );
          }

          final kind = data['kind'];

          final schemaVersion =
          data['schemaVersion'];

          // Support recognized full plans and
          // compatible legacy plan documents.

          if ((kind != null && kind != 'plan') ||
              (schemaVersion != null &&
                  schemaVersion != 1)) {
            throw const FormatException(
              'Unsupported meal plan document.',
            );
          }

          // Reject unrelated or ambiguous documents.

          final name = data['name'];

          if (name is! String ||
              name.trim().isEmpty ||
              data.containsKey('recipeId')) {
            throw const FormatException(
              'Invalid meal plan identity.',
            );
          }

          MealPlanFirestoreMapper.daysFromFirestore(
            data['days'],
          );

          _ensureSession(
            uid,
            session: session,
          );

          transaction.delete(reference);
        },
      );

      _ensureSession(
        uid,
        session: session,
      );
    } catch (_) {
      // Session failures take precedence over
      // ordinary persistence failures.

      _ensureSession(
        uid,
        session: session,
      );

      rethrow;
    }
  }



// ==========================================================
// Retrieve saved meal plans safely.
// ==========================================================



  Future<List<MealPlanEntity>> getSavedPlans({
    required String uid,
  }) {
    return _runPersistenceOperation<
        List<MealPlanEntity>>(
      expectedUid: uid,

      operation:
      NutriAiOperation.loadSavedPlans,

      execute: (session) async {
        // ====================================================
        // Read authoritative server data.
        // ====================================================

        final snapshot =
        await _plans(uid).get(
          const GetOptions(
            source: Source.server,
          ),
        );

        _ensureSession(
          uid,

          session: session,
        );

        // ====================================================
        // Do not treat cached data or pending local writes
        // as an authoritative saved-plan response.
        // ====================================================

        if (snapshot.metadata.isFromCache ||
            snapshot.metadata.hasPendingWrites) {
          throw const NutriAiFailure(
            type:
            NutriAiFailureType.persistence,

            operation:
            NutriAiOperation.loadSavedPlans,
          );
        }

        final plans =
        <MealPlanEntity>[];

        final seenIds =
        <String>{};

        for (final doc in snapshot.docs) {
          final data = doc.data();

          final kind = data['kind'];

          // Planned recipes are handled separately.

          if (kind == 'recipe') {
            continue;
          }

          // Preserve compatibility with other
          // document kinds in this collection.

          if (kind != null &&
              kind != 'plan') {
            continue;
          }

          // ==================================================
          // Strictly validate every saved plan.
          //
          // Do not silently publish incomplete results
          // when a recognized plan document is malformed.
          // ==================================================

          try {
            final plan =
            _planFromDoc(doc);

            if (!seenIds.add(plan.id)) {
              throw const FormatException(
                'Duplicate saved meal plan identity.',
              );
            }

            plans.add(plan);
          } on ArgumentError {
            // A malformed stored document ID is
            // invalid persisted data, not user input.

            throw const FormatException(
              'Invalid stored meal plan identity.',
            );
          }
        }

        // ====================================================
        // Deterministic ordering.
        // ====================================================

        plans.sort((first, second) {
          final dateComparison =
          second.createdAt.compareTo(
            first.createdAt,
          );

          if (dateComparison != 0) {
            return dateComparison;
          }

          return first.id.compareTo(
            second.id,
          );
        });

        // ====================================================
        // Final original-session verification.
        // ====================================================

        _ensureSession(
          uid,

          session: session,
        );

        return List<MealPlanEntity>.unmodifiable(
          plans,
        );
      },
    );
  }







  Stream<Set<String>> watchPlannedRecipeIds() {
    return Stream<Set<String>>.multi(
          (controller) {
        const operation =
            NutriAiOperation.syncPlannedRecipes;

        final expectedUid = uid;

        // ====================================================
        // An authenticated account is required.
        // ====================================================

        if (expectedUid == null ||
            expectedUid.trim().isEmpty) {
          controller.addError(
            const NutriAiFailure(
              type:
              NutriAiFailureType.authenticationRequired,

              operation:
              NutriAiOperation.syncPlannedRecipes,
            ),
          );

          controller.close();

          return;
        }

        StreamSubscription<User?>?
        authSubscription;

        StreamSubscription<AuthSessionSnapshot>?
        sessionSubscription;

        StreamSubscription<
            QuerySnapshot<Map<String, dynamic>>>?
        plansSubscription;

        bool stopped = false;

        bool uncertaintyReported = false;

        Future<void>? stopFuture;

        // ====================================================
        // Safe subscription cancellation.
        // ====================================================

        Future<void> cancelSubscription(
            StreamSubscription<dynamic>?
            subscription,
            ) async {
          try {
            await subscription?.cancel();
          } catch (_) {
            _log(
              'Subscription cancellation failed.',
            );
          }
        }

        // ====================================================
        // Stop all subscriptions exactly once.
        // ====================================================

        Future<void> stop() {
          stopped = true;

          return stopFuture ??=
              Future.wait<void>([
                cancelSubscription(
                  authSubscription,
                ),

                cancelSubscription(
                  sessionSubscription,
                ),

                cancelSubscription(
                  plansSubscription,
                ),
              ]).then<void>((_) {});
        }

        controller.onCancel = stop;

        // ====================================================
        // Close the stream with a terminal typed failure.
        // ====================================================

        void terminateWithFailure(
            NutriAiFailure failure, {
              StackTrace? stackTrace,
            }) {
          if (stopped) {
            return;
          }

          stopped = true;

          controller.addError(
            failure,

            stackTrace,
          );

          controller.close();

          unawaited(stop());
        }

        // ====================================================
        // Permanently invalidate the original session.
        // ====================================================

        void invalidateSession() {
          terminateWithFailure(
            const NutriAiFailure(
              type:
              NutriAiFailureType.sessionChanged,

              operation:
              NutriAiOperation.syncPlannedRecipes,
            ),
          );
        }

        // ====================================================
        // Report an unconfirmed persistence status once
        // during each period of uncertainty.
        //
        // Never publish an empty set as a substitute for
        // an unavailable authoritative result.
        // ====================================================

        void reportUncertainty(
            NutriAiFailure failure, {
              StackTrace? stackTrace,
            }) {
          if (stopped) {
            return;
          }

          if (failure.invalidatesSession) {
            terminateWithFailure(
              failure,

              stackTrace: stackTrace,
            );

            return;
          }

          if (uncertaintyReported) {
            return;
          }

          uncertaintyReported = true;

          controller.addError(
            failure,

            stackTrace,
          );
        }

        try {
          // ==================================================
          // Capture the original authentication session.
          // ==================================================

          final session =
          _captureSession(expectedUid);

          bool hasValidSession() {
            if (stopped) {
              return false;
            }

            try {
              _ensureSession(
                expectedUid,

                session: session,
              );

              return true;
            } catch (_) {
              invalidateSession();

              return false;
            }
          }

          final service =
              authSessionService;

          // ==================================================
          // Observe central authentication transitions.
          // ==================================================

          if (service != null) {
            final subscription =
            service.changes.listen(
                  (_) {
                hasValidSession();
              },

              onError: (
                  Object error,

                  StackTrace stackTrace,
                  ) {
                invalidateSession();
              },

              onDone: invalidateSession,
            );

            sessionSubscription =
                subscription;

            // Handle synchronous invalidation during
            // subscription registration.

            if (stopped) {
              unawaited(
                cancelSubscription(
                  subscription,
                ),
              );

              return;
            }
          } else {
            // ================================================
            // Legacy authentication observation.
            // ================================================

            final subscription =
            auth.authStateChanges().listen(
                  (user) {
                if (stopped) {
                  return;
                }

                if (user?.uid != expectedUid) {
                  invalidateSession();
                }
              },

              onError: (
                  Object error,

                  StackTrace stackTrace,
                  ) {
                invalidateSession();
              },

              onDone: invalidateSession,
            );

            authSubscription =
                subscription;

            if (stopped) {
              unawaited(
                cancelSubscription(
                  subscription,
                ),
              );

              return;
            }
          }

          if (!hasValidSession()) {
            return;
          }

          // ==================================================
          // Observe the original account's planned recipes.
          // ==================================================

          final subscription =
          _plans(expectedUid)
              .where(
            'kind',

            isEqualTo: 'recipe',
          )
              .snapshots(
            includeMetadataChanges: true,
          )
              .listen(
                (snapshot) {
              if (!hasValidSession()) {
                return;
              }

              // ==============================================
              // Pending local writes are not confirmed.
              // ==============================================

              if (snapshot.metadata.hasPendingWrites) {
                reportUncertainty(
                  const NutriAiFailure(
                    type:
                    NutriAiFailureType.persistence,

                    operation:
                    NutriAiOperation.syncPlannedRecipes,
                  ),
                );

                return;
              }

              // ==============================================
              // Cached data is not authoritative.
              // ==============================================

              if (snapshot.metadata.isFromCache) {
                reportUncertainty(
                  const NutriAiFailure(
                    type:
                    NutriAiFailureType.persistence,

                    operation:
                    NutriAiOperation.syncPlannedRecipes,
                  ),
                );

                return;
              }

              try {
                final recipeIds =
                <String>{};

                // ============================================
                // Strict stored recipe identity validation.
                // ============================================

                for (final doc in snapshot.docs) {
                  final data = doc.data();

                  final schemaVersion =
                  data['schemaVersion'];

                  if (schemaVersion != null &&
                      schemaVersion != 1) {
                    throw const FormatException(
                      'Unsupported planned recipe schema.',
                    );
                  }

                  final recipeId =
                  data['recipeId'];

                  if (data['kind'] != 'recipe' ||
                      recipeId is! String ||
                      recipeId.trim().isEmpty ||
                      recipeId != recipeId.trim()) {
                    throw const FormatException(
                      'Invalid planned recipe identity.',
                    );
                  }

                  final encodedId = base64Url
                      .encode(
                    utf8.encode(recipeId),
                  )
                      .replaceAll('=', '');

                  if (doc.id != 'recipe_$encodedId') {
                    throw const FormatException(
                      'Planned recipe document '
                          'identity mismatch.',
                    );
                  }

                  if (!recipeIds.add(recipeId)) {
                    throw const FormatException(
                      'Duplicate planned recipe identity.',
                    );
                  }
                }

                // ============================================
                // Verify the original session before
                // publishing an authoritative result.
                // ============================================

                if (!hasValidSession()) {
                  return;
                }

                uncertaintyReported = false;

                controller.add(
                  Set<String>.unmodifiable(
                    recipeIds,
                  ),
                );
              } catch (error, stackTrace) {
                if (!hasValidSession()) {
                  return;
                }

                final failure =
                _classifyFailure(
                  error,

                  operation: operation,
                );

                reportUncertainty(
                  failure,

                  stackTrace: stackTrace,
                );
              }
            },

            // ================================================
            // Propagate structured infrastructure failures.
            // ================================================

            onError: (
                Object error,

                StackTrace stackTrace,
                ) {
              if (!hasValidSession()) {
                return;
              }

              final failure =
              _classifyFailure(
                error,

                operation: operation,
              );

              // Preserve terminal authentication and
              // unsupported-operation failures.

              if (failure.invalidatesSession ||
                  failure.type ==
                      NutriAiFailureType.unsupportedOperation) {
                terminateWithFailure(
                  failure,

                  stackTrace: stackTrace,
                );

                return;
              }

              // Do not suppress an actual listener error
              // simply because a cached snapshot was
              // previously reported.

              uncertaintyReported = true;

              controller.addError(
                failure,

                stackTrace,
              );
            },

            // ================================================
            // An unexpected listener closure means
            // authoritative status can no longer be observed.
            // ================================================

            onDone: () {
              if (stopped) {
                return;
              }

              if (!hasValidSession()) {
                return;
              }

              terminateWithFailure(
                const NutriAiFailure(
                  type:
                  NutriAiFailureType.persistence,

                  operation:
                  NutriAiOperation.syncPlannedRecipes,
                ),
              );
            },
          );

          plansSubscription =
              subscription;

          if (stopped) {
            unawaited(
              cancelSubscription(
                subscription,
              ),
            );
          }
        } catch (error, stackTrace) {
          if (stopped) {
            return;
          }

          final failure =
          _classifyFailure(
            error,

            operation: operation,
          );

          terminateWithFailure(
            failure,

            stackTrace: stackTrace,
          );
        }
      },
    );
  }




  // ==============================
  // Firestore Mapping
  // ==============================


// ==========================================================
// Deserialize and validate a saved meal plan.
// ==========================================================

  MealPlanEntity _planFromDoc(
      QueryDocumentSnapshot<Map<String, dynamic>> doc,
      ) {
    final data = doc.data();

    // ========================================================
    // Validate the stored document identity.
    // ========================================================

    _validatePlanDocumentId(doc.id);

    // ========================================================
    // Validate schema compatibility.
    //
    // Missing schemaVersion is accepted for legacy documents.
    // Unknown explicit versions are rejected.
    // ========================================================

    final schemaVersion = data['schemaVersion'];

    if (schemaVersion != null &&
        schemaVersion != 1) {
      throw const FormatException(
        'Unsupported meal plan schema version.',
      );
    }

    final kind = data['kind'];

    if (kind != null && kind != 'plan') {
      throw const FormatException(
        'Invalid meal plan document kind.',
      );
    }

    // ========================================================
    // Validate the stored plan title.
    // ========================================================

    final rawName = data['name'];

    if (rawName is! String ||
        rawName.trim().isEmpty) {
      throw const FormatException(
        'Missing or invalid meal plan title.',
      );
    }

    // ========================================================
    // Parse the complete day structure.
    // ========================================================

    final days =
    MealPlanFirestoreMapper.daysFromFirestore(
      data['days'],
    );

    // ========================================================
    // Validate the planned date range.
    // ========================================================

    final start = _date(
      data['startDate'],
    );

    if (start == null) {
      throw const FormatException(
        'Missing or invalid meal plan start date.',
      );
    }

    final expectedStart = _startOfDay(
      start.toUtc(),
    );

    if (!start.isAtSameMomentAs(expectedStart)) {
      throw const FormatException(
        'Invalid meal plan start date boundary.',
      );
    }

    final expectedEnd = expectedStart.add(
      Duration(days: days.length - 1),
    );

    final rawEnd = data['endDate'];

    final end = _date(rawEnd);

    if (rawEnd != null && end == null) {
      throw const FormatException(
        'Invalid meal plan end date.',
      );
    }

    if (end != null &&
        !end.isAtSameMomentAs(expectedEnd)) {
      throw const FormatException(
        'Inconsistent meal plan date range.',
      );
    }

    // Current versioned documents must have
    // a complete planned date range.

    if (schemaVersion == 1 && end == null) {
      throw const FormatException(
        'Missing meal plan end date.',
      );
    }

    // ========================================================
    // Construct the domain entity.
    // ========================================================

    final plan = MealPlanEntity(
      id: doc.id,

      title: rawName,

      days: days,

      createdAt: expectedStart,
    );

    // ========================================================
    // Return a validated immutable snapshot.
    // ========================================================

    return MealPlanModel.snapshot(plan);
  }


  static DateTime _startOfDay(DateTime value) {
    return DateTime.utc(
      value.year,
      value.month,
      value.day,
    );
  }

  static DateTime? _date(Object? value) {
    if (value is Timestamp) {
      return value.toDate();
    }

    if (value is DateTime) {
      return value;
    }

    return null;
  }
}
