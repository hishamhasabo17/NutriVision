import 'package:flutter_test/flutter_test.dart';
import 'package:nutrivision/features/ai/data/repositories/meal_plan_repository_impl.dart';
import 'package:nutrivision/features/food_analysis/data/datasources/food_mock_datasource.dart';
import 'package:nutrivision/features/meal_tracking/data/datasources/meal_mock_datasource.dart';

import 'fakes.dart';

void main() {
  group('MealPlanRepositoryImpl', () {
    late FakeRemote remote;
    late MealMockDataSource localMeals;
    late MealPlanRepositoryImpl repo;

    setUp(() {
      remote = FakeRemote();
      localMeals = MealMockDataSource(foodDataSource: FoodMockDataSource());
      repo = MealPlanRepositoryImpl(remote: remote, localMeals: localMeals);
    });

    test('signed in: saves to Firestore (fake) and returns meal count',
        () async {
      remote.fakeUid = 'user123';

      final count = await repo.savePlan(samplePlan());

      expect(repo.isRemote, isTrue);
      expect(count, 2);
      expect(remote.savedForUid, 'user123');
      expect(remote.saved.single.id, 'plan1');
    });

    test('signed in: getSavedPlans reads from the remote', () async {
      remote.fakeUid = 'user123';
      await repo.savePlan(samplePlan());

      final plans = await repo.getSavedPlans();
      expect(plans.map((p) => p.id), ['plan1']);
    });

    test('signed out: keeps plan in memory, nothing goes to Firestore',
        () async {
      remote.fakeUid = null;

      final count = await repo.savePlan(samplePlan());

      expect(repo.isRemote, isFalse);
      expect(count, 2);
      expect(remote.saved, isEmpty);
      final plans = await repo.getSavedPlans();
      expect(plans.map((p) => p.id), ['plan1']);
    });

    test('signed out: planned meals are added to the local meal list',
        () async {
      await repo.savePlan(samplePlan());

      final meals = await localMeals.getMeals();
      final ids = meals.map((m) => m.id).toSet();
      expect(ids, contains('meal_plan_plan1_d1_breakfast'));
      expect(ids, contains('meal_plan_plan1_d1_lunch'));

      final meal = meals.firstWhere((m) => m.id == 'meal_plan_plan1_d1_lunch');
      expect(meal.name, 'Grilled Chicken');
      // 300 kcal for 200 g => 150 kcal per 100 g
      expect(meal.items.single.food.caloriesPer100g, 150);
      expect(meal.items.single.servingGrams, 200);
    });
  });
}
