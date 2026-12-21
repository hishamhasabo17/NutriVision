import 'package:flutter_test/flutter_test.dart';
import 'package:nutrivision/features/ai/presentation/cubit/nutri_ai_cubit.dart';
import 'package:nutrivision/features/ai/presentation/cubit/nutri_ai_state.dart';
import 'package:nutrivision/features/meal_tracking/domain/usecases/update_meal_usecase.dart';

import 'fakes.dart';

void main() {
  late FakeAiRepository ai;
  late FakeMealRepository meals;
  late FakeMealPlanRepository plans;
  late NutriAiCubit cubit;

  setUp(() {
    ai = FakeAiRepository();
    meals = FakeMealRepository();
    plans = FakeMealPlanRepository();
    cubit = NutriAiCubit(ai, UpdateMealUseCase(meals), plans);
  });

  tearDown(() => cubit.close());

  group('chat', () {
    test('sendMessage adds user message and AI reply', () async {
      await cubit.sendMessage('  hello  ');

      expect(cubit.state.status, NutriAiStatus.success);
      expect(cubit.state.messages, hasLength(2));
      expect(cubit.state.messages.first.text, 'hello');
      expect(cubit.state.messages.first.isUser, isTrue);
      expect(cubit.state.messages.last.isUser, isFalse);
      expect(cubit.state.messages.last.text, 'hello from fake gemini');
    });

    test('empty message is ignored', () async {
      await cubit.sendMessage('   ');
      expect(cubit.state.messages, isEmpty);
      expect(cubit.state.status, NutriAiStatus.initial);
    });

    test('failure keeps the user message and sets an error', () async {
      ai.shouldThrow = true;
      await cubit.sendMessage('hello');

      expect(cubit.state.status, NutriAiStatus.failure);
      expect(cubit.state.errorMessage, isNotNull);
      expect(cubit.state.messages, hasLength(1));
    });

    test('retry after failure gets a reply', () async {
      ai.shouldThrow = true;
      await cubit.sendMessage('hello');
      ai.shouldThrow = false;

      await cubit.retry();

      expect(cubit.state.status, NutriAiStatus.success);
      expect(cubit.state.errorMessage, isNull);
      expect(cubit.state.messages, hasLength(2));
      expect(cubit.state.messages.last.isUser, isFalse);
    });
  });

  group('recommendations', () {
    test('loadRecommendations fills the list', () async {
      await cubit.loadRecommendations('high protein');

      expect(cubit.state.status, NutriAiStatus.success);
      expect(cubit.state.recommendations, hasLength(2));
      expect(ai.data.lastPrompt, 'high protein');
    });

    test('loadRecommendations failure sets an error', () async {
      ai.shouldThrow = true;
      await cubit.loadRecommendations('x');

      expect(cubit.state.status, NutriAiStatus.failure);
      expect(cubit.state.errorMessage, isNotNull);
    });

    test('swapRecommendation moves the item to the end', () async {
      await cubit.loadRecommendations('x');
      cubit.swapRecommendation('r1');

      expect(cubit.state.recommendations.map((r) => r.id), ['r2', 'r1']);
    });

    test('addRecommendationToMealPlan returns the meal and clears busy flag',
        () async {
      final meal = await cubit.addRecommendationToMealPlan(sampleRecipe);

      expect(meal, isNotNull);
      expect(meals.added, ['r1']);
      expect(cubit.state.addingRecipeId, isNull);
    });

    test('addRecommendationToMealPlan returns null on failure', () async {
      meals.shouldThrow = true;
      final meal = await cubit.addRecommendationToMealPlan(sampleRecipe);

      expect(meal, isNull);
      expect(cubit.state.addingRecipeId, isNull);
    });
  });

  group('meal plan', () {
    test('generatePlan stores the plan and resets planSaved', () async {
      await cubit.generatePlan('3 day plan');

      expect(cubit.state.status, NutriAiStatus.success);
      expect(cubit.state.plan, isNotNull);
      expect(cubit.state.planSaved, isFalse);
    });

    test('generatePlan failure sets an error', () async {
      ai.shouldThrow = true;
      await cubit.generatePlan('3 day plan');

      expect(cubit.state.status, NutriAiStatus.failure);
      expect(cubit.state.plan, isNull);
    });

    test('swapNextMeal replaces the first meal, then the next one', () async {
      await cubit.generatePlan('plan');

      final first = await cubit.swapNextMeal();
      expect(first, isNotNull);
      expect(cubit.state.plan!.days.first.meals[0].foods.first.name, 'Swapped');
      expect(cubit.state.swappingMeal, isFalse);

      await cubit.swapNextMeal();
      expect(cubit.state.plan!.days.first.meals[1].foods.first.name, 'Swapped');
    });

    test('swapNextMeal without a plan returns null', () async {
      expect(await cubit.swapNextMeal(), isNull);
    });

    test('savePlan saves through the repository and marks planSaved',
        () async {
      await cubit.generatePlan('plan');

      final count = await cubit.savePlan();

      expect(count, 2);
      expect(plans.saved, hasLength(1));
      expect(cubit.state.planSaved, isTrue);
      expect(cubit.state.savingPlan, isFalse);
    });

    test('savePlan twice does not save twice', () async {
      await cubit.generatePlan('plan');
      await cubit.savePlan();

      final second = await cubit.savePlan();

      expect(second, 0);
      expect(plans.saved, hasLength(1));
    });

    test('savePlan without a plan does nothing', () async {
      expect(await cubit.savePlan(), 0);
      expect(plans.saved, isEmpty);
    });

    test('savePlan failure returns 0 and leaves planSaved false', () async {
      await cubit.generatePlan('plan');
      plans.shouldThrow = true;

      final count = await cubit.savePlan();

      expect(count, 0);
      expect(cubit.state.planSaved, isFalse);
      expect(cubit.state.savingPlan, isFalse);
    });

    test('swapping a meal after saving allows saving again', () async {
      await cubit.generatePlan('plan');
      await cubit.savePlan();
      await cubit.swapNextMeal();

      expect(cubit.state.planSaved, isFalse);
      await cubit.savePlan();
      expect(plans.saved, hasLength(2));
    });
  });
}
