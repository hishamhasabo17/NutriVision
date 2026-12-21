import 'package:flutter_test/flutter_test.dart';
import 'package:nutrivision/features/ai/data/models/meal_plan_firestore_mapper.dart';

import 'fakes.dart';

void main() {
  group('MealPlanFirestoreMapper', () {
    test('daysToFirestore writes every field', () {
      final out = MealPlanFirestoreMapper.daysToFirestore(samplePlan().days);

      expect(out, hasLength(1));
      expect(out.first['dayNumber'], 1);
      final meals = out.first['meals'] as List;
      expect(meals, hasLength(2));
      final food = ((meals.first as Map)['foods'] as List).first as Map;
      expect(food['name'], 'Grilled Chicken');
      expect(food['grams'], 200.0);
      expect(food['calories'], 300);
      expect(food['proteinGrams'], 40.0);
      expect(food['fatGrams'], 10.0);
    });

    test('round trip keeps the plan the same', () {
      final original = samplePlan().days;
      final back = MealPlanFirestoreMapper.daysFromFirestore(
        MealPlanFirestoreMapper.daysToFirestore(original),
      );

      expect(back, hasLength(1));
      expect(back.first.dayNumber, 1);
      expect(back.first.meals.map((m) => m.type), ['breakfast', 'lunch']);
      expect(back.first.calories, original.first.calories);
      expect(back.first.meals.first.foods.first.name, 'Grilled Chicken');
    });

    test('daysFromFirestore returns empty list for null or wrong type', () {
      expect(MealPlanFirestoreMapper.daysFromFirestore(null), isEmpty);
      expect(MealPlanFirestoreMapper.daysFromFirestore('x'), isEmpty);
      expect(MealPlanFirestoreMapper.daysFromFirestore(5), isEmpty);
    });

    test('missing or bad fields fall back to safe defaults', () {
      final days = MealPlanFirestoreMapper.daysFromFirestore([
        {
          'meals': [
            {
              'foods': [
                {'calories': '250.6', 'proteinGrams': 'abc'},
              ],
            },
          ],
        },
      ]);

      expect(days.first.dayNumber, 1);
      final meal = days.first.meals.first;
      expect(meal.type, 'meal');
      final food = meal.foods.first;
      expect(food.name, 'Food');
      expect(food.grams, 100);
      expect(food.calories, 251);
      expect(food.proteinGrams, 0);
      expect(food.carbsGrams, 0);
    });

    test('numbers stored as strings are parsed', () {
      final days = MealPlanFirestoreMapper.daysFromFirestore([
        {
          'dayNumber': '3',
          'meals': [
            {
              'type': ' dinner ',
              'foods': [
                {'name': 'Fish', 'grams': '150', 'calories': 200},
              ],
            },
          ],
        },
      ]);

      expect(days.first.dayNumber, 3);
      expect(days.first.meals.first.type, 'dinner');
      expect(days.first.meals.first.foods.first.grams, 150.0);
    });
  });
}
