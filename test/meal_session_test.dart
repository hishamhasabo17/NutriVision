import 'dart:async';

import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:firebase_auth_mocks/firebase_auth_mocks.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:nutrivision/features/food_analysis/data/datasources/food_mock_datasource.dart';
import 'package:nutrivision/features/food_analysis/domain/entities/food_item_entity.dart';
import 'package:nutrivision/features/meal_tracking/data/datasources/meal_firestore_datasource.dart';
import 'package:nutrivision/features/meal_tracking/data/datasources/meal_mock_datasource.dart';
import 'package:nutrivision/features/meal_tracking/data/repositories/meal_repository_impl.dart';
import 'package:nutrivision/features/meal_tracking/domain/entities/meal_entity.dart';
import 'package:nutrivision/features/meal_tracking/domain/usecases/update_meal_usecase.dart';
import 'package:nutrivision/core/services/auth_session_service.dart';

const testFood = FoodItemEntity(
  id: 'test_chicken',
  name: 'Chicken Breast',
  preparation: 'Grilled',
  emoji: '🍗',
  category: 'Chicken',
  servingLabel: '100g serving',
  servingUnit: ServingUnit.grams,
  defaultServingGrams: 100,
  caloriesPer100g: 165,
  proteinPer100g: 31,
  carbsPer100g: 0,
  fatPer100g: 3.6,
);

class DelayedMealRepository extends MealRepositoryImpl {
  final readStarted = Completer<void>();

  final pendingRead = Completer<MealEntity?>();

  int writeAttempts = 0;

  DelayedMealRepository({
    required super.mockDataSource,
    required super.remote,
  });

  @override
  Future<MealEntity?> getMealById(String mealId) {
    if (!readStarted.isCompleted) {
      readStarted.complete();
    }

    return pendingRead.future;
  }

  @override
  Future<MealEntity> addFoodToMeal({
    required String mealId,
    required FoodItemEntity food,
    required double servingGrams,
  }) {
    writeAttempts++;

    return super.addFoodToMeal(
      mealId: mealId,
      food: food,
      servingGrams: servingGrams,
    );
  }

  @override
  Future<MealEntity> createMeal(MealEntity meal) {
    writeAttempts++;

    return super.createMeal(meal);
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const userA = 'meal_user_a';
  const userB = 'meal_user_b';

  late FakeFirebaseFirestore firestore;
  late MockFirebaseAuth auth;
  late MealMockDataSource mockDataSource;
  late MealFirestoreDataSource remoteDataSource;
  late MealRepositoryImpl repository;
  late UpdateMealUseCase useCase;

  setUp(() {
    firestore = FakeFirebaseFirestore();

    auth = MockFirebaseAuth(
      signedIn: true,
      mockUser: MockUser(
        uid: userA,
        email: 'usera@example.com',
      ),
    );

    mockDataSource = MealMockDataSource(
      foodDataSource: FoodMockDataSource(),
    );

    remoteDataSource = MealFirestoreDataSource(
      firestore: firestore,
      auth: auth,
    );

    repository = MealRepositoryImpl(
      mockDataSource: mockDataSource,
      remote: remoteDataSource,
    );

    useCase = UpdateMealUseCase(repository);
  });

  group('Meal Session Protection', () {
    test('captures the authenticated user UID', () {
      expect(repository.captureSession(), userA);

      expect(
            () => repository.ensureSession(userA),
        returnsNormally,
      );
    });


    test('rejects a different user UID', () {
      expect(
            () => repository.ensureSession(userB),
        throwsA(
          isA<AuthSessionChangedException>(),
        ),
      );
    });


    test('rejects session capture after sign out',
            () async {
          await auth.signOut();

          expect(
                () => repository.captureSession(),
            throwsStateError,
          );
        });

    test('rejects an old session after sign out',
            () async {
          final session = repository.captureSession();

          await auth.signOut();

          expect(
                () => repository.ensureSession(session),
            throwsStateError,
          );
        });

    test('mock mode does not require authentication',
            () {
          final mockRepository = MealRepositoryImpl(
            mockDataSource: mockDataSource,
          );

          expect(
            mockRepository.captureSession(),
            isNull,
          );

          expect(
                () => mockRepository.ensureSession(null),
            returnsNormally,
          );
        });

    test('sign out during food lookup prevents writes',
            () async {
          final delayedRepository =
          DelayedMealRepository(
            mockDataSource: mockDataSource,
            remote: remoteDataSource,
          );

          final delayedUseCase =
          UpdateMealUseCase(delayedRepository);

          final operation = delayedUseCase.addFood(
            mealId: 'test_meal',
            food: testFood,
            servingGrams: 100,
          );

          final verification = expectLater(
            operation,
            throwsStateError,
          );

          await delayedRepository.readStarted.future;

          await auth.signOut();

          delayedRepository.pendingRead.complete(null);

          await verification;

          expect(
            delayedRepository.writeAttempts,
            0,
          );

          final meals = await firestore
              .collection('users')
              .doc(userA)
              .collection('meals')
              .get();

          expect(meals.docs, isEmpty);
        });
  });

  group('Serving Amount Validation', () {
    final invalidAmounts = <double>[
      0,
      -100,
      double.nan,
      double.infinity,
      double.negativeInfinity,
    ];

    for (final amount in invalidAmounts) {
      test('rejects invalid serving: $amount',
              () async {
            await expectLater(
              useCase.addFood(
                mealId: 'test_meal',
                food: testFood,
                servingGrams: amount,
              ),
              throwsArgumentError,
            );

            final meals = await firestore
                .collection('users')
                .doc(userA)
                .collection('meals')
                .get();

            expect(meals.docs, isEmpty);
          });
    }
  });

  group('Live Meal Storage', () {
    test('stores consumed food under current UID',
            () async {
          final meal = await useCase.addFood(
            mealId: MealMockDataSource.defaultMealId,
            food: testFood,
            servingGrams: 200,
          );

          expect(meal.id, isNotEmpty);
          expect(meal.loggedAt, isNotNull);
          expect(meal.totalCalories, 330);
          expect(meal.totalProtein, 62);

          final document = await firestore
              .collection('users')
              .doc(userA)
              .collection('meals')
              .doc(meal.id)
              .get();

          expect(document.exists, isTrue);
          expect(document.data()?['loggedAt'], isNotNull);
        });

    test('does not expose meals to a second account',
            () async {
          await useCase.addFood(
            mealId: MealMockDataSource.defaultMealId,
            food: testFood,
            servingGrams: 100,
          );

          final secondAuth = MockFirebaseAuth(
            signedIn: true,
            mockUser: MockUser(
              uid: userB,
              email: 'userb@example.com',
            ),
          );

          final secondRepository = MealRepositoryImpl(
            mockDataSource: mockDataSource,
            remote: MealFirestoreDataSource(
              firestore: firestore,
              auth: secondAuth,
            ),
          );

          expect(
            await repository.getMeals(),
            hasLength(1),
          );

          expect(
            await secondRepository.getMeals(),
            isEmpty,
          );
        });

    test('live mode does not fall back to mock meals',
            () async {
          final mockMeal =
          await mockDataSource.getMealById(
            MealMockDataSource.defaultMealId,
          );

          expect(mockMeal, isNotNull);

          final liveMeal =
          await repository.getMealById(
            MealMockDataSource.defaultMealId,
          );

          expect(liveMeal, isNull);

          expect(
            await repository.getMeals(),
            isEmpty,
          );
        });

    test('signed-out user cannot create meals',
            () async {
          await auth.signOut();

          await expectLater(
            useCase.addFood(
              mealId: MealMockDataSource.defaultMealId,
              food: testFood,
              servingGrams: 100,
            ),
            throwsStateError,
          );

          final meals = await firestore
              .collection('users')
              .doc(userA)
              .collection('meals')
              .get();

          expect(meals.docs, isEmpty);
        });

    test('live mode rejects local planned meal writes',
            () async {
          await expectLater(
            repository.addPlannedMeal(
              id: 'planned_test',
              name: 'Planned Meal',
              mealType: 'Planned Meal',
              emoji: '🍽',
              items: const [
                MealFoodItemEntity(
                  food: testFood,
                  servingGrams: 100,
                ),
              ],
            ),
            throwsStateError,
          );

          expect(
            await mockDataSource.getMealById(
              'planned_test',
            ),
            isNull,
          );

          expect(
            await repository.getMeals(),
            isEmpty,
          );
        });
  });
}
