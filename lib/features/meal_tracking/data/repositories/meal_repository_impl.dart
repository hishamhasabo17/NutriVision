import 'dart:async';

import 'package:nutrivision/core/services/auth_session_service.dart';

import 'package:nutrivision/features/ai/data/datasources/meal_plan_remote_datasource.dart';
import 'package:nutrivision/features/ai/data/mappers/nutri_ai_exception_mapper.dart';
import 'package:nutrivision/features/ai/domain/failures/nutri_ai_failure.dart';

import 'package:nutrivision/features/food_analysis/domain/entities/food_item_entity.dart';

import 'package:nutrivision/features/meal_tracking/data/datasources/meal_firestore_datasource.dart';
import 'package:nutrivision/features/meal_tracking/data/datasources/meal_mock_datasource.dart';
import 'package:nutrivision/features/meal_tracking/domain/entities/meal_entity.dart';
import 'package:nutrivision/features/meal_tracking/domain/repositories/meal_repository.dart';

import 'package:nutrivision/features/recommendations/domain/entities/recipe_entity.dart';

class MealRepositoryImpl
    implements
        MealRepository,
        MealSessionGuard,
        PlannedRecipeStatusReader,
        MealBatchWriter,
        MealPhotoBatchWriter {
  final MealMockDataSource mockDataSource;

  /// null => Mock Mode.
  /// Non-null => Live Firestore.
  final MealFirestoreDataSource? remote;

  final MealPlanRemoteDataSource? plannedRecipesRemote;

  final AuthSessionService? authSessionService;

  const MealRepositoryImpl({
    required this.mockDataSource,
    this.remote,
    this.plannedRecipesRemote,
    this.authSessionService,
  });

  // ==========================================================
  // Central authentication and typed error protection.
  //
  // Only AI-related operations use this failure boundary.
  // Ordinary meal tracking operations preserve their
  // existing contracts and exception behavior.
  // ==========================================================

  Future<T> _runWithSession<T>(
      Future<T> Function(
          String? expectedUid,
          ) execute, {
        required NutriAiOperation operation,
      }) async {
    final service = authSessionService;

    AuthSessionSnapshot? centralSession;

    String? expectedUid;

    bool uidCaptured = false;

    try {
      // Capture the original central session.

      if (service != null) {
        final captured = service.capture();

        centralSession = captured;

        service.ensureCurrent(captured);

        if (!captured.isAuthenticated) {
          throw const AuthSessionRequiredException();
        }
      }

      // Capture the original remote account.

      final dataSource = remote;

      if (dataSource != null) {
        final uid = dataSource.authenticatedUid;

        if (uid == null || uid.trim().isEmpty) {
          throw const AuthSessionRequiredException();
        }

        expectedUid = uid;
      } else {
        expectedUid = null;
      }

      uidCaptured = true;

      ensureSession(expectedUid);

      // Verify central and remote account consistency.

      if (remote != null &&
          centralSession != null &&
          centralSession.uid != expectedUid) {
        throw const AuthSessionChangedException();
      }

      if (service != null &&
          centralSession != null) {
        service.ensureCurrent(centralSession);
      }

      // Execute the complete operation.

      final result = await execute(expectedUid);

      // Reject outdated results.

      ensureSession(expectedUid);

      if (service != null &&
          centralSession != null) {
        service.ensureCurrent(centralSession);
      }

      return result;
    } catch (error, stackTrace) {
      Object effectiveError = error;

      StackTrace effectiveStackTrace =
          stackTrace;

      // Session failures take precedence over
      // ordinary infrastructure failures.

      try {
        if (service != null &&
            centralSession != null) {
          service.ensureCurrent(centralSession);
        }

        if (uidCaptured) {
          final dataSource = remote;

          if (dataSource != null &&
              dataSource.authenticatedUid != expectedUid) {
            throw const AuthSessionChangedException();
          }

          ensureSession(expectedUid);
        }
      } catch (
      sessionError,
      sessionStackTrace
      ) {
        effectiveError = sessionError;

        effectiveStackTrace =
            sessionStackTrace;
      }

      final failure =
      NutriAiExceptionMapper.fromError(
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
  // Reactive planned recipe status.
  //
  // Recoverable source errors must not permanently
  // terminate the repository's status stream.
  //
  // Never publish an artificial empty set after an error.
  // ==========================================================

  @override
  Stream<Set<String>> watchPlannedRecipeIds() {
    return Stream<Set<String>>.multi(
          (controller) {
        const operation =
            NutriAiOperation.syncPlannedRecipes;

        final service = authSessionService;

        AuthSessionSnapshot? centralSession;

        String? expectedUid;

        bool uidCaptured = false;

        bool stopped = false;

        StreamSubscription<Set<String>>?
        statusSubscription;

        StreamSubscription<AuthSessionSnapshot>?
        sessionSubscription;

        Future<void>? stopFuture;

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
                cancelSubscription(
                  statusSubscription,
                ),
                cancelSubscription(
                  sessionSubscription,
                ),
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
        // Original session verification.
        // ====================================================


        void checkSession() {
          final session = centralSession;

          if (service != null && session != null) {
            service.ensureCurrent(session);
          }

          final dataSource = remote;

          if (uidCaptured) {
            if (dataSource != null &&
                dataSource.authenticatedUid != expectedUid) {
              throw const AuthSessionChangedException();
            }

            ensureSession(expectedUid);
          }

          if (dataSource != null) {
            final plans = plannedRecipesRemote;

            if (plans != null &&
                plans.uid != expectedUid) {
              throw const AuthSessionChangedException();
            }

            if (session != null &&
                session.uid != expectedUid) {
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
              NutriAiExceptionMapper.fromError(
                error,
                operation: operation,
              ),
              stackTrace: stackTrace,
            );

            return false;
          }
        }

        // ====================================================
        // Preserve recoverable source failures.
        // ====================================================

        void publishFailure(
            Object error,
            StackTrace stackTrace,
            ) {
          if (!hasValidSession()) {
            return;
          }

          final failure =
          NutriAiExceptionMapper.fromError(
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

          // Forward the error without closing the stream.
          //
          // A subsequent authoritative source event
          // can restore confirmed status.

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


          final dataSource = remote;

          if (dataSource != null) {
            final uid = dataSource.authenticatedUid;

            if (uid == null || uid.trim().isEmpty) {
              throw const AuthSessionRequiredException();
            }

            expectedUid = uid;
          } else {
            expectedUid = null;
          }

          uidCaptured = true;


          checkSession();

          // ==================================================
          // Select the existing repository operating mode.
          // ==================================================

          final Stream<Set<String>> source;

          if (remote == null) {
            source =
                mockDataSource.watchPlannedRecipeIds();
          } else {
            final plans = plannedRecipesRemote;

            if (plans == null) {
              throw const NutriAiFailure(
                type:
                NutriAiFailureType.unsupportedOperation,
                operation: operation,
              );
            }

            if (plans.uid != expectedUid) {
              throw const AuthSessionChangedException();
            }

            source =
                plans.watchPlannedRecipeIds();
          }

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
          // Subscribe without canceling on recoverable errors.
          // ==================================================

          final subscription = source.listen(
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
                      'Invalid stored recipe identity.',
                    );
                  }

                  snapshot.add(recipeId);
                }

                if (!hasValidSession()) {
                  return;
                }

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
            NutriAiExceptionMapper.fromError(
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
  // Session protection.
  //
  // Preserve the existing MealSessionGuard interface.
  // ==========================================================

  @override
  String? captureSession() {
    return remote?.currentUid;
  }

  @override
  void ensureSession(String? expectedUid) {
    final dataSource = remote;

    if (dataSource == null) {
      return;
    }

    if (expectedUid == null ||
        expectedUid.trim().isEmpty) {
      throw const AuthSessionRequiredException();
    }

    if (dataSource.currentUid != expectedUid) {
      throw const AuthSessionChangedException();
    }

    dataSource.ensureSession(expectedUid);
  }

  // ==========================================================
  // Add food.
  //
  // Preserve ordinary meal tracking behavior.
  // ==========================================================

  @override
  Future<MealEntity> addFoodToMeal({
    required String mealId,
    required FoodItemEntity food,
    required double servingGrams,
  }) {
    final r = remote;

    return r != null
        ? r.addFoodToMeal(
      mealId: mealId,
      food: food,
      servingGrams: servingGrams,
    )
        : mockDataSource.addFoodToMeal(
      mealId: mealId,
      food: food,
      servingGrams: servingGrams,
    );
  }

  // ==========================================================
  // Protected planned recipe persistence.
  // ==========================================================

  @override
  Future<MealEntity> addRecipeToMealPlan(
      RecipeEntity recipe,
      ) {
    return _runWithSession<MealEntity>(
          (expectedUid) =>
          _addRecipeToMealPlanInternal(
            recipe,
            expectedUid: expectedUid,
          ),
      operation:
      NutriAiOperation.addRecommendation,
    );
  }

  Future<MealEntity> _addRecipeToMealPlanInternal(
      RecipeEntity recipe, {
        required String? expectedUid,
      }) async {
    ensureSession(expectedUid);

    // ========================================================
    // Validate recipe identity.
    // ========================================================

    if (recipe.id.trim().isEmpty ||
        recipe.id != recipe.id.trim() ||
        recipe.title.trim().isEmpty) {
      throw ArgumentError(
        'Invalid recipe identity.',
      );
    }

    // ========================================================
    // Validate nutrition and rating.
    // ========================================================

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
        'Invalid recipe nutrition or rating.',
      );
    }

    // ========================================================
    // Validate complete recipe content.
    // ========================================================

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
        'Invalid recipe content.',
      );
    }

    // ========================================================
    // Freeze the recipe before asynchronous persistence.
    // ========================================================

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

    final dataSource = remote;

    // ========================================================
    // Mock mode.
    // ========================================================

    if (dataSource == null) {
      final result =
      await mockDataSource.addRecipeToMealPlan(
        snapshot,
      );

      ensureSession(expectedUid);

      if (result.id.trim().isEmpty) {
        throw const NutriAiFailure(
          type: NutriAiFailureType.persistence,
          operation:
          NutriAiOperation.addRecommendation,
        );
      }

      return result;
    }

    // ========================================================
    // Live Firestore mode.
    // ========================================================

    final plans = plannedRecipesRemote;

    if (plans == null) {
      throw const NutriAiFailure(
        type:
        NutriAiFailureType.unsupportedOperation,
        operation:
        NutriAiOperation.addRecommendation,
      );
    }

    final uid = expectedUid;

    if (uid == null) {
      throw const AuthSessionRequiredException();
    }

    ensureSession(uid);

    if (plans.uid != uid) {
      throw const AuthSessionChangedException();
    }

    // ========================================================
    // Atomic and idempotent persistence.
    //
    // Never automatically repeat a failed mutation.
    // ========================================================

    await plans.savePlannedRecipe(
      uid: uid,
      recipe: snapshot,
    );

    // ========================================================
    // Verify original account after persistence.
    // ========================================================

    ensureSession(uid);

    if (plans.uid != uid) {
      throw const AuthSessionChangedException();
    }

    // ========================================================
    // Preserve the existing compatibility result.
    //
    // A planned recipe is not a consumed meal.
    // ========================================================

    return MealEntity(
      id: 'meal_plan_${snapshot.id}',
      name: snapshot.title,
      mealType: 'Planned Meal',
      timeLabel: 'Today',
      emoji: snapshot.emoji,
      items: const [],
    );
  }

  // ==========================================================
  // Planned meals.
  // ==========================================================

  @override
  Future<MealEntity> addPlannedMeal({
    required String id,
    required String name,
    required String mealType,
    required String emoji,
    required List<MealFoodItemEntity> items,
  }) async {
    if (remote != null) {
      throw StateError(
        'Use MealPlanRepository to save plans in live mode.',
      );
    }

    return mockDataSource.addPlannedMeal(
      id: id,
      name: name,
      mealType: mealType,
      emoji: emoji,
      items: items,
    );
  }

  // ==========================================================
  // Read meals.
  // ==========================================================

  @override
  Future<MealEntity?> getMealById(
      String mealId,
      ) =>
      remote?.getMealById(mealId) ??
          mockDataSource.getMealById(mealId);

  @override
  Future<List<MealEntity>> getMeals() =>
      remote?.getMeals() ??
          mockDataSource.getMeals();

  @override
  Stream<MealEntity> watchMeal(
      String mealId,
      ) =>
      remote?.watchMeal(mealId) ??
          mockDataSource.watchMeal(mealId);

  // ==========================================================
  // Remove food.
  // ==========================================================

  @override
  Future<MealEntity> removeFoodFromMeal({
    required String mealId,
    required String foodId,
  }) =>
      remote?.removeFoodFromMeal(
        mealId: mealId,
        foodId: foodId,
      ) ??
          mockDataSource.removeFoodFromMeal(
            mealId: mealId,
            foodId: foodId,
          );

  // ==========================================================
  // Scale servings.
  // ==========================================================

  @override
  Future<MealEntity> scaleMealServings({
    required String mealId,
    required double multiplier,
  }) =>
      remote?.scaleMealServings(
        mealId: mealId,
        multiplier: multiplier,
      ) ??
          mockDataSource.scaleMealServings(
            mealId: mealId,
            multiplier: multiplier,
          );

  // ==========================================================
  // Update meal information.
  // ==========================================================

  @override
  Future<MealEntity> updateMealInfo({
    required String mealId,
    required String name,
    required String mealType,
    required String timeLabel,
  }) =>
      remote?.updateMealInfo(
        mealId: mealId,
        name: name,
        mealType: mealType,
        timeLabel: timeLabel,
      ) ??
          mockDataSource.updateMealInfo(
            mealId: mealId,
            name: name,
            mealType: mealType,
            timeLabel: timeLabel,
          );

  // ==========================================================
  // Create and delete.
  // ==========================================================

  @override
  Future<MealEntity> createMeal(
      MealEntity meal,
      ) =>
      remote?.createMeal(meal) ??
          mockDataSource.createMeal(meal);

  @override
  Future<void> deleteMeal(
      String mealId,
      ) =>
      remote?.deleteMeal(mealId) ??
          mockDataSource.deleteMeal(mealId);

  // ==========================================================
  // Date range queries.
  // ==========================================================

  @override
  Future<List<MealEntity>> getMealsByDateRange(
      DateTime startUtc,
      DateTime endUtc,
      ) =>
      remote?.getMealsByDateRange(
        startUtc,
        endUtc,
      ) ??
          mockDataSource.getMealsByDateRange(
            startUtc,
            endUtc,
          );

  @override
  Stream<List<MealEntity>> watchMealsByDateRange(
      DateTime startUtc,
      DateTime endUtc,
      ) =>
      remote?.watchMealsByDateRange(
        startUtc,
        endUtc,
      ) ??
          mockDataSource.watchMealsByDateRange(
            startUtc,
            endUtc,
          );



  @override
  Future<MealEntity> addFoodsToMeal({
    required String mealId,
    required List<MealFoodItemEntity> items,
  }) => _addFoodsToMeal(mealId: mealId, items: items);

  @override
  Future<MealEntity> addFoodsToMealWithPhoto({
    required String mealId,
    required List<MealFoodItemEntity> items,
    required List<int> photoBytes,
  }) => _addFoodsToMeal(
    mealId: mealId,
    items: items,
    photoBytes: photoBytes,
  );

  Future<MealEntity> _addFoodsToMeal({
    required String mealId,
    required List<MealFoodItemEntity> items,
    List<int>? photoBytes,
  }) async {
    final dataSource = remote;

    if (dataSource == null) {
      throw UnsupportedError(
        'AI meal analysis requires live mode.',
      );
    }

    final service = authSessionService;
    final session = service?.capture();

    final uid = captureSession();

    void checkSession() {
      if (service != null && session != null) {
        service.ensureCurrent(session);

        if (session.uid != uid) {
          throw const AuthSessionChangedException();
        }
      }

      ensureSession(uid);
    }

    checkSession();

    try {
      final result = photoBytes == null
          ? await dataSource.addFoodsToMeal(
        mealId: mealId,
        items: items,
      )
          : await dataSource.addFoodsToMealWithPhoto(
        mealId: mealId,
        items: items,
        photoBytes: photoBytes,
      );

      checkSession();

      return result;
    } catch (_) {
      checkSession();
      rethrow;
    }
  }

}
