
import 'package:nutrivision/features/ai/domain/entities/meal_plan_entity.dart';

enum MyMealPlansStatus {
  initial,
  loading,
  loaded,
  failure,
  sessionInvalid,
}

enum MyMealPlansError {
  loadFailed,
  deleteFailed,
  deletionUnconfirmed,
  unsupportedDeletion,
  authenticationRequired,
  sessionChanged,
}

class MyMealPlansState {
  final MyMealPlansStatus status;

  final List<MealPlanEntity> plans;

  final String? deletingPlanId;

  final MyMealPlansError? error;

  const MyMealPlansState({
    this.status = MyMealPlansStatus.initial,
    this.plans = const [],
    this.deletingPlanId,
    this.error,
  });

  bool get isLoading =>
      status == MyMealPlansStatus.loading;

  bool get isLoaded =>
      status == MyMealPlansStatus.loaded;

  bool get isDeleting =>
      deletingPlanId != null;

  bool get isBusy =>
      isLoading || isDeleting;

  bool get isSessionInvalid =>
      status == MyMealPlansStatus.sessionInvalid;

  bool get isEmpty =>
      isLoaded && plans.isEmpty;

  bool get hasPlans =>
      plans.isNotEmpty;

  bool get canRefresh =>
      !isBusy && !isSessionInvalid;

  bool get canDelete =>
      isLoaded && !isBusy && !isSessionInvalid;

  MealPlanEntity? planById(String planId) {
    for (final plan in plans) {
      if (plan.id == planId) {
        return plan;
      }
    }

    return null;
  }
}
