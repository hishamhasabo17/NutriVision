import 'package:nutrivision/features/ai/data/datasources/ai_datasource.dart';
import 'package:nutrivision/features/ai/data/datasources/meal_plan_remote_datasource.dart';
import 'package:nutrivision/features/ai/domain/entities/meal_plan_entity.dart';
import 'package:nutrivision/features/ai/domain/repositories/ai_repository.dart';
import 'package:nutrivision/features/ai/domain/repositories/meal_plan_repository.dart';
import 'package:nutrivision/features/meal_tracking/domain/entities/meal_entity.dart';
import 'package:nutrivision/features/meal_tracking/domain/repositories/meal_repository.dart';
import 'package:nutrivision/features/recommendations/domain/entities/recipe_entity.dart';

const sampleFood = PlannedFood(
  name: 'Grilled Chicken',
  grams: 200,
  calories: 300,
  proteinGrams: 40,
  carbsGrams: 0,
  fatGrams: 10,
);

MealPlanEntity samplePlan({String id = 'plan1'}) => MealPlanEntity(
      id: id,
      title: 'Test plan',
      createdAt: DateTime.utc(2026, 12, 5),
      days: const [
        PlannedDay(dayNumber: 1, meals: [
          PlannedMeal(type: 'breakfast', foods: [sampleFood]),
          PlannedMeal(type: 'lunch', foods: [sampleFood]),
        ]),
      ],
    );

const sampleRecipe = RecipeEntity(
  id: 'r1',
  title: 'Egg bowl',
  description: 'desc',
  emoji: 'E',
  isAiGenerated: true,
  rating: 4.5,
  calories: 400,
  proteinGrams: 30,
  carbsGrams: 20,
  fatGrams: 10,
  prepTimeLabel: '10 min',
  difficulty: 'Easy',
  ingredients: ['egg'],
  steps: ['cook'],
);

const sampleRecipe2 = RecipeEntity(
  id: 'r2',
  title: 'Tuna salad',
  description: 'desc',
  emoji: 'T',
  isAiGenerated: true,
  rating: 4.0,
  calories: 300,
  proteinGrams: 35,
  prepTimeLabel: '5 min',
  difficulty: 'Easy',
  ingredients: ['tuna'],
  steps: ['mix'],
);

/// Fake Gemini data source: no network, answers are set by each test.
class FakeAiDataSource implements AiDataSource {
  String? lastPrompt;
  String? lastMessage;
  String reply = 'hello from fake gemini';
  bool shouldThrow = false;

  @override
  Future<String> sendMessage({required String message}) async {
    lastMessage = message;
    if (shouldThrow) throw Exception('boom');
    return reply;
  }

  @override
  Future<MealPlanEntity> generateMealPlan({required String prompt}) async {
    lastPrompt = prompt;
    if (shouldThrow) throw Exception('boom');
    return samplePlan();
  }

  @override
  Future<List<RecipeEntity>> getRecommendations({
    required String prompt,
  }) async {
    lastPrompt = prompt;
    if (shouldThrow) throw Exception('boom');
    return [sampleRecipe, sampleRecipe2];
  }

  @override
  Future<PlannedMeal> swapMeal({
    required String planId,
    required String mealType,
    required List<String> currentFoodNames,
  }) async {
    if (shouldThrow) throw Exception('boom');
    return PlannedMeal(type: mealType, foods: const [
      PlannedFood(
        name: 'Swapped',
        grams: 100,
        calories: 100,
        proteinGrams: 5,
        carbsGrams: 10,
        fatGrams: 2,
      ),
    ]);
  }
}

/// Fake AiRepository for cubit tests.
class FakeAiRepository implements AiRepository {
  final FakeAiDataSource data = FakeAiDataSource();
  bool get shouldThrow => data.shouldThrow;
  set shouldThrow(bool v) => data.shouldThrow = v;

  @override
  Future<String> sendMessage({required String message}) =>
      data.sendMessage(message: message);

  @override
  Future<MealPlanEntity> generateMealPlan({required String prompt}) =>
      data.generateMealPlan(prompt: prompt);

  @override
  Future<List<RecipeEntity>> getRecommendations({required String prompt}) =>
      data.getRecommendations(prompt: prompt);

  @override
  Future<PlannedMeal> swapMeal({
    required String planId,
    required String mealType,
    required List<String> currentFoodNames,
  }) =>
      data.swapMeal(
        planId: planId,
        mealType: mealType,
        currentFoodNames: currentFoodNames,
      );
}

/// Fake Firestore data source: records calls, never touches Firebase.
class FakeRemote implements MealPlanRemoteDataSource {
  String? fakeUid;
  final List<MealPlanEntity> saved = [];
  String? savedForUid;

  @override
  String? get uid => fakeUid;

  @override
  Future<void> savePlan({
    required String uid,
    required MealPlanEntity plan,
  }) async {
    savedForUid = uid;
    saved.add(plan);
  }

  @override
  Future<List<MealPlanEntity>> getSavedPlans({required String uid}) async =>
      List.of(saved);
}

/// Fake meal plan repository for cubit tests.
class FakeMealPlanRepository implements MealPlanRepository {
  final List<MealPlanEntity> saved = [];
  bool shouldThrow = false;

  @override
  bool get isRemote => false;

  @override
  Future<int> savePlan(MealPlanEntity plan) async {
    if (shouldThrow) throw Exception('firestore down');
    saved.add(plan);
    return plan.days.fold<int>(0, (s, d) => s + d.meals.length);
  }

  @override
  Future<List<MealPlanEntity>> getSavedPlans() async => List.of(saved);
}

/// Fake meal repository: only addRecipeToMealPlan is used by the cubit.
class FakeMealRepository implements MealRepository {
  bool shouldThrow = false;
  final List<String> added = [];

  @override
  Future<MealEntity> addRecipeToMealPlan(RecipeEntity recipe) async {
    if (shouldThrow) throw Exception('nope');
    added.add(recipe.id);
    return MealEntity(
      id: 'meal_${recipe.id}',
      name: recipe.title,
      mealType: 'Lunch',
      timeLabel: 'Today',
      emoji: recipe.emoji,
      items: const [],
    );
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
