
import 'dart:async';

import 'package:nutrivision/core/services/auth_session_service.dart';

import 'package:nutrivision/features/ai/domain/failures/nutri_ai_failure.dart';

import 'package:nutrivision/features/food_analysis/domain/entities/food_item_entity.dart';

import 'package:nutrivision/features/meal_tracking/domain/entities/meal_entity.dart';
import 'package:nutrivision/features/meal_tracking/domain/repositories/meal_repository.dart';

import 'package:nutrivision/features/recommendations/domain/entities/recipe_entity.dart';

class UpdateMealUseCase {
  final MealRepository repository;

  final AuthSessionService? authSessionService;

  const UpdateMealUseCase(
      this.repository, {
        this.authSessionService,
      });

  // ==========================================================
  // Central authentication session protection.
  //
  // Preserve the original central and legacy sessions
  // throughout the complete operation.
  //
  // AI operations use typed failures.
  // Ordinary meal operations preserve existing exceptions.
  // ==========================================================

  Future<T> _runWithSession<T>(
      Future<T> Function(
          void Function() checkSession,
          ) execute, {
        NutriAiOperation? operation,
      }) async {
    final service = authSessionService;

    final repo = repository;

    final guard = repo is MealSessionGuard
        ? repo as MealSessionGuard
        : null;

    AuthSessionSnapshot? centralSession;

    String? expectedUid;

    bool sessionCaptured = false;

    void checkSession() {
      final captured = centralSession;

      if (service != null && captured != null) {
        service.ensureCurrent(captured);
      }

      if (sessionCaptured) {
        guard?.ensureSession(expectedUid);

        if (captured != null &&
            expectedUid != null &&
            captured.uid != expectedUid) {
          throw const AuthSessionChangedException();
        }
      }
    }

    try {
      // ======================================================
      // Capture the original central authentication session.
      // ======================================================

      if (service != null) {
        final captured = service.capture();

        centralSession = captured;

        service.ensureCurrent(captured);

        if (operation != null &&
            !captured.isAuthenticated) {
          throw const AuthSessionRequiredException();
        }
      }

      // ======================================================
      // Capture the legacy repository session.
      // ======================================================

      expectedUid = guard?.captureSession();

      sessionCaptured = true;

      checkSession();

      // ======================================================
      // Execute the complete protected operation.
      // ======================================================

      final result = await execute(checkSession);

      // ======================================================
      // Reject results from outdated sessions.
      // ======================================================

      checkSession();

      return result;
    } catch (error, stackTrace) {
      Object effectiveError = error;

      StackTrace effectiveStackTrace = stackTrace;

      // Authentication failures take precedence over
      // ordinary operation failures.

      try {
        checkSession();
      } catch (sessionError, sessionStackTrace) {
        effectiveError = sessionError;

        effectiveStackTrace = sessionStackTrace;
      }

      // Preserve ordinary meal tracking exception behavior.

      if (operation == null) {
        Error.throwWithStackTrace(
          effectiveError,
          effectiveStackTrace,
        );
      }

      // Preserve typed AI failures from the repository.
      //
      // The domain layer must not depend directly on
      // infrastructure exception mappers.

      final failure = NutriAiFailureMapper.fromError(
        effectiveError,
        operation: operation,
      );

      Error.throwWithStackTrace(
        failure,
        effectiveStackTrace,
      );
    }
  }

  // ==========================================================
  // Planned recipe status capability.
  // ==========================================================

  bool get supportsPlannedRecipeStatus =>
      repository is PlannedRecipeStatusReader;

  // ==========================================================
  // Reactive planned recipe status.
  //
  // Recoverable stream errors must not permanently
  // terminate observation.
  //
  // Never publish an artificial empty set after an error.
  // ==========================================================

  Stream<Set<String>> watchPlannedRecipeIds() {
    return Stream<Set<String>>.multi(
          (controller) {
        const operation =
            NutriAiOperation.syncPlannedRecipes;

        final repo = repository;

        final guard = repo is MealSessionGuard
            ? repo as MealSessionGuard
            : null;

        final service = authSessionService;

        AuthSessionSnapshot? centralSession;

        String? expectedUid;

        bool sessionCaptured = false;

        bool stopped = false;

        bool sourceFailureReported = false;

        StreamSubscription<Set<String>>?
        statusSubscription;

        StreamSubscription<AuthSessionSnapshot>?
        sessionSubscription;

        Future<void>? stopFuture;

        // ====================================================
        // Safe subscription cancellation.
        // ====================================================

        Future<void> cancelSubscription(
            StreamSubscription<dynamic>? subscription,
            ) async {
          try {
            await subscription?.cancel();
          } catch (_) {
            // Cancellation must not expose raw errors.
          }
        }

        Future<void> stop() {
          stopped = true;

          return stopFuture ??=
              Future.wait<void>([
                cancelSubscription(statusSubscription),
                cancelSubscription(sessionSubscription),
              ]).then<void>((_) {});
        }

        controller.onCancel = stop;

        // ====================================================
        // Terminal failure handling.
        // ====================================================

        void terminate(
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
        // Close an already failed source without publishing
        // an additional generic error.
        // ====================================================

        void closeSource() {
          if (stopped) {
            return;
          }

          stopped = true;

          controller.close();

          unawaited(stop());
        }

        // ====================================================
        // Original authentication session verification.
        // ====================================================

        void checkSession() {
          final captured = centralSession;

          if (service != null && captured != null) {
            service.ensureCurrent(captured);
          }

          if (sessionCaptured) {
            guard?.ensureSession(expectedUid);

            if (captured != null &&
                expectedUid != null &&
                captured.uid != expectedUid) {
              throw const AuthSessionChangedException();
            }
          }
        }

        bool hasValidSession() {
          if (stopped) {
            return false;
          }

          try {
            checkSession();

            return true;
          } catch (error, stackTrace) {
            terminate(
              NutriAiFailureMapper.fromError(
                error,
                operation: operation,
              ),
              stackTrace: stackTrace,
            );

            return false;
          }
        }

        // ====================================================
        // Forward recoverable failures without closing
        // the active status subscription.
        // ====================================================

        void publishFailure(
            Object error,
            StackTrace stackTrace,
            ) {
          if (!hasValidSession()) {
            return;
          }

          final failure =
          NutriAiFailureMapper.fromError(
            error,
            operation: operation,
          );

          if (failure.invalidatesSession ||
              failure.type ==
                  NutriAiFailureType.unsupportedOperation) {
            terminate(
              failure,
              stackTrace: stackTrace,
            );

            return;
          }

          sourceFailureReported = true;

          controller.addError(
            failure,
            stackTrace,
          );
        }

        try {
          // ==================================================
          // Capture the original central session.
          // ==================================================

          if (service != null) {
            final captured = service.capture();

            centralSession = captured;

            service.ensureCurrent(captured);

            if (!captured.isAuthenticated) {
              throw const AuthSessionRequiredException();
            }
          }

          // ==================================================
          // Capture the original legacy session.
          // ==================================================

          expectedUid = guard?.captureSession();

          sessionCaptured = true;

          checkSession();

          // ==================================================
          // Validate repository capability.
          // ==================================================

          if (repo is! PlannedRecipeStatusReader) {
            throw const NutriAiFailure(
              type:
              NutriAiFailureType.unsupportedOperation,
              operation: operation,
            );
          }

          final reader =
          repo as PlannedRecipeStatusReader;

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
                terminate(
                  const NutriAiFailure(
                    type:
                    NutriAiFailureType.sessionChanged,
                    operation: operation,
                  ),
                  stackTrace: stackTrace,
                );
              },
              onDone: () {
                terminate(
                  const NutriAiFailure(
                    type:
                    NutriAiFailureType.sessionChanged,
                    operation: operation,
                  ),
                );
              },
            );

            sessionSubscription = subscription;

            if (stopped) {
              unawaited(
                cancelSubscription(subscription),
              );

              return;
            }
          }

          if (!hasValidSession()) {
            return;
          }

          // ==================================================
          // Observe repository status without terminating
          // on recoverable error events.
          // ==================================================

          final subscription =
          reader.watchPlannedRecipeIds().listen(
                (recipeIds) {
              if (!hasValidSession()) {
                return;
              }

              try {
                final snapshot = <String>{};

                for (final recipeId in recipeIds) {
                  if (recipeId.trim().isEmpty ||
                      recipeId != recipeId.trim()) {
                    throw const FormatException(
                      'Invalid planned recipe identity.',
                    );
                  }

                  snapshot.add(recipeId);
                }

                if (!hasValidSession()) {
                  return;
                }

                sourceFailureReported = false;

                controller.add(
                  Set<String>.unmodifiable(
                    snapshot,
                  ),
                );
              } catch (error, stackTrace) {
                publishFailure(
                  error,
                  stackTrace,
                );
              }
            },
            onError: (
                Object error,
                StackTrace stackTrace,
                ) {
              publishFailure(
                error,
                stackTrace,
              );
            },
            onDone: () {
              if (!hasValidSession()) {
                return;
              }

              if (sourceFailureReported) {
                closeSource();

                return;
              }

              terminate(
                const NutriAiFailure(
                  type:
                  NutriAiFailureType.persistence,
                  operation: operation,
                ),
              );
            },
            cancelOnError: false,
          );

          statusSubscription = subscription;

          if (stopped) {
            unawaited(
              cancelSubscription(subscription),
            );
          }
        } catch (error, stackTrace) {
          if (stopped) {
            return;
          }

          if (!hasValidSession()) {
            return;
          }

          terminate(
            NutriAiFailureMapper.fromError(
              error,
              operation: operation,
            ),
            stackTrace: stackTrace,
          );
        }
      },
    );
  }

  // ==========================================================
  // Add food to an existing or automatically selected meal.
  //
  // Preserve the existing meal-selection behavior.
  //
  // Check the original session after every asynchronous
  // read and before every persistence mutation.
  // ==========================================================

  Future<MealEntity> addFood({
    required String mealId,
    required FoodItemEntity food,
    required double servingGrams,
  }) {
    return _runWithSession<MealEntity>(
          (checkSession) async {
        if (!servingGrams.isFinite ||
            servingGrams <= 0) {
          throw ArgumentError.value(
            servingGrams,
            'servingGrams',
            'Serving amount must be finite and positive.',
          );
        }

        // ====================================================
        // Check the requested meal.
        // ====================================================

        checkSession();

        final existing =
        await repository.getMealById(mealId);

        checkSession();

        if (existing != null) {
          if (existing.id != mealId) {
            throw const FormatException(
              'The returned meal identity is invalid.',
            );
          }

          final updated =
          await repository.addFoodToMeal(
            mealId: mealId,
            food: food,
            servingGrams: servingGrams,
          );

          checkSession();

          if (updated.id != mealId) {
            throw StateError(
              'Unexpected updated meal identity.',
            );
          }

          return updated;
        }

        // ====================================================
        // Determine today's automatic meal type.
        // ====================================================

        final now = DateTime.now();

        final type = _typeFor(now);

        final start = DateTime(
          now.year,
          now.month,
          now.day,
        ).toUtc();

        final end = DateTime(
          now.year,
          now.month,
          now.day + 1,
        ).toUtc();

        // ====================================================
        // Retrieve today's meals.
        // ====================================================

        final today =
        await repository.getMealsByDateRange(
          start,
          end,
        );

        checkSession();

        final sameType = today.where(
              (meal) => meal.mealType == type,
        );

        // ====================================================
        // Add food to an existing meal of the same type.
        // ====================================================

        if (sameType.isNotEmpty) {
          final target = sameType.first;

          if (target.id.trim().isEmpty ||
              target.id != target.id.trim()) {
            throw const FormatException(
              'Invalid existing meal identity.',
            );
          }

          checkSession();

          final updated =
          await repository.addFoodToMeal(
            mealId: target.id,
            food: food,
            servingGrams: servingGrams,
          );

          checkSession();

          if (updated.id != target.id) {
            throw StateError(
              'Unexpected updated meal identity.',
            );
          }

          return updated;
        }

        // ====================================================
        // Create a new meal using the original behavior.
        // ====================================================

        checkSession();

        final created =
        await repository.createMeal(
          MealEntity(
            id: '',
            name: type,
            mealType: type,
            timeLabel: _label(now),
            emoji: _emoji(type),
            items: [
              MealFoodItemEntity(
                food: food,
                servingGrams: servingGrams,
              ),
            ],
            loggedAt: now.toUtc(),
          ),
        );

        checkSession();

        if (created.id.trim().isEmpty) {
          throw StateError(
            'Invalid created meal identity.',
          );
        }

        return created;
      },
    );
  }

  // ==========================================================
  // Existing automatic meal-type helpers.
  // ==========================================================

  static String _typeFor(DateTime t) =>
      t.hour < 11
          ? 'Breakfast'
          : t.hour < 16
          ? 'Lunch'
          : t.hour < 21
          ? 'Dinner'
          : 'Snacks';

  static String _label(DateTime t) {
    final h = t.hour % 12 == 0
        ? 12
        : t.hour % 12;

    final m = t.minute
        .toString()
        .padLeft(2, '0');

    return '$h:$m ${t.hour < 12 ? 'AM' : 'PM'}';
  }

  static String _emoji(String type) => switch (type) {
    'Breakfast' => '🥣',
    'Lunch' => '🍗',
    'Dinner' => '🍽️',
    _ => '🍎',
  };

  // ==========================================================
  // Remove food.
  // ==========================================================

  Future<MealEntity> removeFood({
    required String mealId,
    required String foodId,
  }) {
    return _runWithSession<MealEntity>(
          (checkSession) async {
        checkSession();

        final result =
        await repository.removeFoodFromMeal(
          mealId: mealId,
          foodId: foodId,
        );

        checkSession();

        return result;
      },
    );
  }

  // ==========================================================
  // Update meal information.
  // ==========================================================

  Future<MealEntity> updateInfo({
    required String mealId,
    required String name,
    required String mealType,
    required String timeLabel,
  }) {
    return _runWithSession<MealEntity>(
          (checkSession) async {
        checkSession();

        final result =
        await repository.updateMealInfo(
          mealId: mealId,
          name: name,
          mealType: mealType,
          timeLabel: timeLabel,
        );

        checkSession();

        return result;
      },
    );
  }

  // ==========================================================
  // Scale meal servings.
  // ==========================================================

  Future<MealEntity> scaleServings({
    required String mealId,
    required double multiplier,
  }) {
    return _runWithSession<MealEntity>(
          (checkSession) async {
        if (!multiplier.isFinite ||
            multiplier <= 0) {
          throw ArgumentError.value(
            multiplier,
            'multiplier',
            'Serving multiplier must be finite and positive.',
          );
        }

        checkSession();

        final result =
        await repository.scaleMealServings(
          mealId: mealId,
          multiplier: multiplier,
        );

        checkSession();

        return result;
      },
    );
  }

  // ==========================================================
  // Protected planned recipe persistence.
  //
  // Preserve the original authentication session and
  // classify failures using the addRecommendation context.
  // ==========================================================

  Future<MealEntity> addRecipeToMealPlan(
      RecipeEntity recipe,
      ) {
    return _runWithSession<MealEntity>(
          (checkSession) async {
        // ====================================================
        // Validate the original recipe identity.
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
            'Invalid planned recipe nutrition or rating.',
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
                  (step) => step.trim().isEmpty,
            )) {
          throw ArgumentError(
            'Invalid planned recipe content.',
          );
        }

        // ====================================================
        // Preserve a detached recipe snapshot.
        // ====================================================

        final snapshot = RecipeEntity(
          id: recipe.id,
          title: recipe.title,
          description: recipe.description,
          emoji: recipe.emoji,
          isAiGenerated: recipe.isAiGenerated,
          rating: recipe.rating,
          calories: recipe.calories,
          proteinGrams: recipe.proteinGrams,
          carbsGrams: recipe.carbsGrams,
          fatGrams: recipe.fatGrams,
          prepTimeLabel: recipe.prepTimeLabel,
          difficulty: recipe.difficulty,
          ingredients: List<String>.unmodifiable(
            recipe.ingredients,
          ),
          steps: List<String>.unmodifiable(
            recipe.steps,
          ),
        );

        // ====================================================
        // Verify ownership immediately before persistence.
        // ====================================================

        checkSession();

        // ====================================================
        // Persist the planned recipe.
        //
        // Never automatically repeat a failed mutation.
        // ====================================================

        final result =
        await repository.addRecipeToMealPlan(
          snapshot,
        );

        // ====================================================
        // Reject completion from an outdated session.
        // ====================================================

        checkSession();

        // ====================================================
        // Validate the persistence result.
        //
        // An invalid result does not prove that the
        // underlying persistence operation failed.
        // ====================================================

        if (result.id.trim().isEmpty ||
            result.id != result.id.trim()) {
          throw const NutriAiFailure(
            type:
            NutriAiFailureType.persistence,
            operation:
            NutriAiOperation.addRecommendation,
          );
        }

        return result;
      },
      operation:
      NutriAiOperation.addRecommendation,
    );
  }

  // ==========================================================
  // Legacy planned meal creation.
  //
  // Preserve the repository's existing operating-mode
  // restrictions and exception behavior.
  // ==========================================================

  Future<MealEntity> addPlannedMeal({
    required String id,
    required String name,
    required String mealType,
    required String emoji,
    required List<MealFoodItemEntity> items,
  }) {
    return _runWithSession<MealEntity>(
          (checkSession) async {
        final snapshot =
        List<MealFoodItemEntity>.unmodifiable(
          items,
        );

        checkSession();

        final result =
        await repository.addPlannedMeal(
          id: id,
          name: name,
          mealType: mealType,
          emoji: emoji,
          items: snapshot,
        );

        checkSession();

        return result;
      },
    );
  }

  // ==========================================================
  // Delete meal.
  //
  // Never automatically repeat an uncertain deletion.
  // ==========================================================

  Future<void> deleteMeal(String mealId) {
    return _runWithSession<void>(
          (checkSession) async {
        final normalizedId = mealId.trim();

        if (normalizedId.isEmpty) {
          throw ArgumentError.value(
            mealId,
            'mealId',
            'Meal ID must not be empty.',
          );
        }

        checkSession();

        await repository.deleteMeal(
          normalizedId,
        );

        checkSession();
      },
    );
  }
}
