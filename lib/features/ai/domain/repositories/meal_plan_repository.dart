
import 'package:nutrivision/features/ai/domain/entities/meal_plan_entity.dart';

// ============================================================
// Core meal plan persistence contract.
// ============================================================

abstract class MealPlanRepository {
  bool get isRemote;

  Future<int> savePlan(
      MealPlanEntity plan,
      );

  Future<List<MealPlanEntity>> getSavedPlans();
}

// ============================================================
// Optional meal plan deletion capability.
//
// Kept separate to preserve existing repository contracts
// and compatibility with existing implementations.
// ============================================================

abstract class SavedMealPlanDeletionRepository {
  Future<void> deleteSavedPlan(String planId);
}

// ============================================================
// Authentication session protection.
// ============================================================

abstract class MealPlanSessionGuard {
  String? captureSession();

  void ensureSession(
      String? expectedUid,
      );
}
