
import 'dart:async';

import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:firebase_auth_mocks/firebase_auth_mocks.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:nutrivision/core/services/auth_session_service.dart';

import 'package:nutrivision/features/ai/data/datasources/meal_plan_remote_datasource.dart';
import 'package:nutrivision/features/ai/data/repositories/meal_plan_repository_impl.dart';
import 'package:nutrivision/features/ai/domain/entities/meal_plan_entity.dart';
import 'package:nutrivision/features/ai/domain/failures/nutri_ai_failure.dart';
import 'package:nutrivision/features/ai/domain/repositories/meal_plan_repository.dart';

import 'package:nutrivision/features/ai/presentation/cubit/my_meal_plans_cubit.dart';
import 'package:nutrivision/features/ai/presentation/cubit/my_meal_plans_state.dart';

import 'package:nutrivision/features/food_analysis/data/datasources/food_mock_datasource.dart';
import 'package:nutrivision/features/meal_tracking/data/datasources/meal_mock_datasource.dart';

// ============================================================
// Valid meal plan fixture.
// ============================================================

MealPlanEntity _plan(
    String id, {
      int day = 1,
    }) {
  return MealPlanEntity(
    id: id,
    title: 'Nutrition Plan $id',
    createdAt: DateTime.utc(2026, 12, day),
    days: const [
      PlannedDay(
        dayNumber: 1,
        meals: [
          PlannedMeal(
            type: 'breakfast',
            foods: [
              PlannedFood(
                name: 'Oatmeal',
                grams: 200,
                calories: 140,
                proteinGrams: 5,
                carbsGrams: 24,
                fatGrams: 3,
              ),
            ],
          ),
        ],
      ),
    ],
  );
}

// ============================================================
// Controlled repository for Cubit tests.
// ============================================================

class _FakePlansRepository
    implements
        MealPlanRepository,
        SavedMealPlanDeletionRepository {
  final List<MealPlanEntity> plans = [];

  Future<List<MealPlanEntity>> Function()?
  onRead;

  Future<void> Function(String)?
  onDelete;

  int readCalls = 0;

  int deleteCalls = 0;

  @override
  bool get isRemote => true;

  @override
  Future<int> savePlan(
      MealPlanEntity plan,
      ) async {
    plans.add(plan);

    return plan.mealCount;
  }

  @override
  Future<List<MealPlanEntity>>
  getSavedPlans() async {
    readCalls++;

    final handler = onRead;

    if (handler != null) {
      return handler();
    }

    return List<MealPlanEntity>.of(plans);
  }

  @override
  Future<void> deleteSavedPlan(
      String planId,
      ) async {
    deleteCalls++;

    final handler = onDelete;

    if (handler != null) {
      await handler(planId);

      return;
    }

    plans.removeWhere(
          (plan) => plan.id == planId,
    );
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  // ==========================================================
  // Cubit and session protection.
  // ==========================================================

  group('My Meal Plans Cubit', () {
    late AuthSessionService session;

    late _FakePlansRepository repository;

    late MyMealPlansCubit cubit;

    setUp(() {
      session = AuthSessionService.mock();

      repository = _FakePlansRepository();

      cubit = MyMealPlansCubit(
        repository: repository,
        authSessionService: session,
      );
    });

    tearDown(() async {
      await cubit.close();

      await session.dispose();
    });

    test(
      'loads plans in descending date order',
          () async {
        repository.plans.addAll([
          _plan('older', day: 1),
          _plan('newer', day: 2),
        ]);

        await cubit.loadPlans();

        expect(
          cubit.state.status,
          MyMealPlansStatus.loaded,
        );

        expect(
          cubit.state.plans.map((plan) => plan.id),
          ['newer', 'older'],
        );

        expect(
          cubit.state.plans.first
              .averageDailyCalories,
          140,
        );
      },
    );

    test(
      'reports an empty saved plans list',
          () async {
        await cubit.loadPlans();

        expect(
          cubit.state.isLoaded,
          isTrue,
        );

        expect(
          cubit.state.isEmpty,
          isTrue,
        );
      },
    );

    test(
      'reports read failure and supports retry',
          () async {
        repository.onRead = () async {
          throw StateError('Read unavailable');
        };

        await cubit.loadPlans();

        expect(
          cubit.state.status,
          MyMealPlansStatus.failure,
        );

        expect(
          cubit.state.error,
          MyMealPlansError.loadFailed,
        );

        repository.onRead = null;

        repository.plans.add(
          _plan('recovered'),
        );

        await cubit.refresh();

        expect(
          cubit.state.isLoaded,
          isTrue,
        );

        expect(
          cubit.state.plans.single.id,
          'recovered',
        );

        expect(
          cubit.state.error,
          isNull,
        );
      },
    );

    test(
      'rejects duplicate returned plan identities',
          () async {
        repository.plans.addAll([
          _plan('duplicate'),
          _plan('duplicate'),
        ]);

        await cubit.loadPlans();

        expect(
          cubit.state.status,
          MyMealPlansStatus.failure,
        );

        expect(
          cubit.state.plans,
          isEmpty,
        );
      },
    );

    test(
      'saved plan list is immutable',
          () async {
        repository.plans.add(
          _plan('immutable'),
        );

        await cubit.loadPlans();

        expect(
              () => cubit.state.plans.clear(),
          throwsUnsupportedError,
        );

        expect(
              () => cubit.state.plans.single
              .days.clear(),
          throwsUnsupportedError,
        );

        expect(
              () => cubit.state.plans.single
              .days.single.meals.clear(),
          throwsUnsupportedError,
        );
      },
    );

    test(
      'deletes only the requested plan',
          () async {
        repository.plans.addAll([
          _plan('keep'),
          _plan('remove'),
        ]);

        await cubit.loadPlans();

        final deleted =
        await cubit.deletePlan('remove');

        expect(deleted, isTrue);

        expect(
          repository.deleteCalls,
          1,
        );

        expect(
          cubit.state.plans.single.id,
          'keep',
        );

        expect(
          cubit.state.isDeleting,
          isFalse,
        );
      },
    );

    test(
      'does not delete an unknown plan',
          () async {
        repository.plans.add(
          _plan('existing'),
        );

        await cubit.loadPlans();

        final deleted =
        await cubit.deletePlan('unknown');

        expect(deleted, isFalse);

        expect(
          repository.deleteCalls,
          0,
        );
      },
    );

    test(
      'prevents overlapping deletion requests',
          () async {
        repository.plans.add(
          _plan('pending'),
        );

        await cubit.loadPlans();

        final pending = Completer<void>();

        repository.onDelete = (id) async {
          await pending.future;

          repository.plans.removeWhere(
                (plan) => plan.id == id,
          );
        };

        final first =
        cubit.deletePlan('pending');

        expect(
          cubit.state.isDeleting,
          isTrue,
        );

        final second =
        await cubit.deletePlan('pending');

        expect(second, isFalse);

        expect(
          repository.deleteCalls,
          1,
        );

        pending.complete();

        expect(
          await first,
          isTrue,
        );

        expect(
          cubit.state.isEmpty,
          isTrue,
        );
      },
    );

    test(
      'failed deletion preserves confirmed existing plan',
          () async {
        repository.plans.add(
          _plan('preserved'),
        );

        await cubit.loadPlans();

        repository.onDelete = (_) async {
          throw StateError('Delete failed');
        };

        final deleted =
        await cubit.deletePlan('preserved');

        expect(deleted, isFalse);

        expect(
          cubit.state.plans.single.id,
          'preserved',
        );

        expect(
          cubit.state.error,
          MyMealPlansError.deleteFailed,
        );

        expect(
          repository.deleteCalls,
          1,
        );
      },
    );

    test(
      'reconciles a committed but failed delete response',
          () async {
        repository.plans.add(
          _plan('committed'),
        );

        await cubit.loadPlans();

        repository.onDelete = (id) async {
          repository.plans.removeWhere(
                (plan) => plan.id == id,
          );

          throw StateError('Response unavailable');
        };

        final deleted =
        await cubit.deletePlan('committed');

        expect(deleted, isTrue);

        expect(
          cubit.state.isEmpty,
          isTrue,
        );

        expect(
          repository.deleteCalls,
          1,
        );
      },
    );

    test(
      'clears data when deletion cannot be reconciled',
          () async {
        repository.plans.add(
          _plan('uncertain'),
        );

        await cubit.loadPlans();

        repository.onDelete = (_) async {
          throw StateError('Write unavailable');
        };

        repository.onRead = () async {
          throw StateError('Read unavailable');
        };

        final deleted =
        await cubit.deletePlan('uncertain');

        expect(deleted, isFalse);

        expect(
          cubit.state.status,
          MyMealPlansStatus.failure,
        );

        expect(
          cubit.state.plans,
          isEmpty,
        );

        expect(
          repository.deleteCalls,
          1,
        );
      },
    );

    test(
      'invalidates loaded plans after session change',
          () async {
        repository.plans.add(
          _plan('private'),
        );

        await cubit.loadPlans();

        final invalidated =
        cubit.stream.firstWhere(
              (state) => state.isSessionInvalid,
        );

        session.invalidate();

        await invalidated;

        expect(
          cubit.state.isSessionInvalid,
          isTrue,
        );

        expect(
          cubit.state.plans,
          isEmpty,
        );

        expect(
          cubit.hasCurrentSession,
          isFalse,
        );

        await cubit.refresh();

        expect(
          repository.readCalls,
          1,
        );
      },
    );

    test(
      'rejects late results from invalidated sessions',
          () async {
        final pending =
        Completer<List<MealPlanEntity>>();

        repository.onRead =
            () => pending.future;

        final loading = cubit.loadPlans();

        expect(
          cubit.state.isLoading,
          isTrue,
        );

        session.invalidate();

        pending.complete([
          _plan('old_session'),
        ]);

        await loading;

        expect(
          cubit.state.isSessionInvalid,
          isTrue,
        );

        expect(
          cubit.state.plans,
          isEmpty,
        );
      },
    );
  });

  // ==========================================================
  // Mock repository persistence.
  // ==========================================================

  group('Saved Meal Plans Mock Storage', () {
    test(
      'deletes only meals owned by the selected plan',
          () async {
        final local = MealMockDataSource(
          foodDataSource: FoodMockDataSource(),
        );

        final repository =
        MealPlanRepositoryImpl(
          remote: null,
          localMeals: local,
        );

        await repository.savePlan(
          _plan('first'),
        );

        await repository.savePlan(
          _plan('second'),
        );

        final consumedBefore =
        await local.getMeals();

        expect(
          await local.getPlannedMeals(),
          hasLength(2),
        );

        await repository.deleteSavedPlan(
          'first',
        );

        final saved =
        await repository.getSavedPlans();

        expect(
          saved.single.id,
          'second',
        );

        expect(
          await local.getPlannedMeals(),
          hasLength(1),
        );

        expect(
          (await local.getMeals())
              .map((meal) => meal.id),
          consumedBefore.map(
                (meal) => meal.id,
          ),
        );

        // Repeated deletion is idempotent.

        await repository.deleteSavedPlan(
          'first',
        );

        expect(
          await repository.getSavedPlans(),
          hasLength(1),
        );
      },
    );
  });

  // ==========================================================
  // Firestore persistence and account isolation.
  // ==========================================================

  group('Saved Meal Plans Firestore Deletion', () {
    const userA = 'saved_plans_user_a';

    const userB = 'saved_plans_user_b';

    late FakeFirebaseFirestore firestore;

    late MockFirebaseAuth auth;

    late MealPlanRepositoryImpl repository;

    late MealPlanRemoteDataSource remote;

    setUp(() {
      firestore = FakeFirebaseFirestore();

      auth = MockFirebaseAuth(
        signedIn: true,
        mockUser: MockUser(
          uid: userA,
          email: 'usera@example.com',
        ),
      );

      remote = MealPlanRemoteDataSource(
        firestore: firestore,
        auth: auth,
      );

      repository = MealPlanRepositoryImpl(
        remote: remote,
        localMeals: MealMockDataSource(
          foodDataSource: FoodMockDataSource(),
        ),
      );
    });

    test(
      'deletes exact document and preserves other plans',
          () async {
        await repository.savePlan(
          _plan('remove'),
        );

        await repository.savePlan(
          _plan('keep'),
        );

        await repository.deleteSavedPlan(
          'remove',
        );

        final plans =
        await repository.getSavedPlans();

        expect(
          plans.single.id,
          'keep',
        );

        final deletedDocument =
        await firestore
            .collection('users')
            .doc(userA)
            .collection('meal_plans')
            .doc('remove')
            .get();

        expect(
          deletedDocument.exists,
          isFalse,
        );
      },
    );

    test(
      'does not delete plans belonging to another UID',
          () async {
        await repository.savePlan(
          _plan('shared_id'),
        );

        final otherAuth = MockFirebaseAuth(
          signedIn: true,
          mockUser: MockUser(
            uid: userB,
            email: 'userb@example.com',
          ),
        );

        final otherRepository =
        MealPlanRepositoryImpl(
          remote: MealPlanRemoteDataSource(
            firestore: firestore,
            auth: otherAuth,
          ),
          localMeals: MealMockDataSource(
            foodDataSource: FoodMockDataSource(),
          ),
        );

        await otherRepository.savePlan(
          _plan('shared_id'),
        );

        await repository.deleteSavedPlan(
          'shared_id',
        );

        expect(
          await repository.getSavedPlans(),
          isEmpty,
        );

        expect(
          (await otherRepository.getSavedPlans())
              .single.id,
          'shared_id',
        );
      },
    );

    test(
      'rejects recipe documents and preserves their data',
          () async {
        final reference = firestore
            .collection('users')
            .doc(userA)
            .collection('meal_plans')
            .doc('recipe_protected');

        await reference.set({
          'schemaVersion': 1,
          'kind': 'recipe',
          'recipeId': 'protected',
          'name': 'Protected Recipe',
        });

        await expectLater(
          repository.deleteSavedPlan(
            'recipe_protected',
          ),
          throwsA(isA<NutriAiFailure>()),
        );

        expect(
          (await reference.get()).exists,
          isTrue,
        );
      },
    );

    test(
      'rejects non-plan document even with valid ID',
          () async {
        final reference = firestore
            .collection('users')
            .doc(userA)
            .collection('meal_plans')
            .doc('unexpected_document');

        await reference.set({
          'schemaVersion': 1,
          'kind': 'recipe',
          'name': 'Protected Record',
          'recipeId': 'test_recipe',
        });

        await expectLater(
          repository.deleteSavedPlan(
            'unexpected_document',
          ),
          throwsA(isA<NutriAiFailure>()),
        );

        expect(
          (await reference.get()).exists,
          isTrue,
        );
      },
    );

    test(
      'rejects deletion from signed-out account',
          () async {
        await repository.savePlan(
          _plan('protected'),
        );

        await auth.signOut();

        await expectLater(
          repository.deleteSavedPlan(
            'protected',
          ),
          throwsA(isA<NutriAiFailure>()),
        );

        final document = await firestore
            .collection('users')
            .doc(userA)
            .collection('meal_plans')
            .doc('protected')
            .get();

        expect(
          document.exists,
          isTrue,
        );
      },
    );

    test(
      'repeated deletion is idempotent',
          () async {
        await repository.savePlan(
          _plan('repeat'),
        );

        await repository.deleteSavedPlan(
          'repeat',
        );

        await repository.deleteSavedPlan(
          'repeat',
        );

        expect(
          await repository.getSavedPlans(),
          isEmpty,
        );
      },
    );
  });
}