import 'package:flutter_test/flutter_test.dart';
import 'package:nutrivision/features/ai/data/repositories/ai_repository_impl.dart';

import 'fakes.dart';

void main() {
  group('AiRepositoryImpl (fake Gemini)', () {
    late FakeAiDataSource data;
    late AiRepositoryImpl repo;

    setUp(() {
      data = FakeAiDataSource();
      repo = AiRepositoryImpl(data);
    });

    test('sendMessage passes the text to the data source', () async {
      final reply = await repo.sendMessage(message: 'hi');
      expect(reply, 'hello from fake gemini');
      expect(data.lastMessage, 'hi');
    });

    test('empty message / prompt is rejected before reaching Gemini', () async {
      expect(() => repo.sendMessage(message: '  '), throwsArgumentError);
      expect(() => repo.generateMealPlan(prompt: ''), throwsArgumentError);
      expect(() => repo.getRecommendations(prompt: ' '), throwsArgumentError);
      expect(data.lastMessage, isNull);
      expect(data.lastPrompt, isNull);
    });

    test('getRecommendations returns recipes with carbs and fat', () async {
      final items = await repo.getRecommendations(prompt: 'high protein');
      expect(items, hasLength(2));
      expect(items.first.carbsGrams, 20);
      expect(items.first.fatGrams, 10);
      expect(data.lastPrompt, 'high protein');
    });

    test('generateMealPlan returns a plan', () async {
      final plan = await repo.generateMealPlan(prompt: '3 days');
      expect(plan.days, isNotEmpty);
    });

    test('swapMeal returns the replacement meal', () async {
      final meal = await repo.swapMeal(
        planId: 'plan1',
        mealType: 'lunch',
        currentFoodNames: const ['Grilled Chicken'],
      );
      expect(meal.type, 'lunch');
      expect(meal.foods.first.name, 'Swapped');
    });
  });
}
