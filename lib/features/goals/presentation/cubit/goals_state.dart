import 'package:nutrivision/features/goals/domain/entities/user_goals_entity.dart';

abstract class GoalsState {
  const GoalsState();
}

class GoalsInitial extends GoalsState {
  const GoalsInitial();
}

class GoalsLoading extends GoalsState {
  const GoalsLoading();
}

class GoalsLoaded extends GoalsState {
  final UserGoalsEntity? goals;

  const GoalsLoaded(this.goals);
}

class GoalsSaving extends GoalsState {
  const GoalsSaving();
}

class GoalsSaved extends GoalsState {
  final UserGoalsEntity goals;

  const GoalsSaved(this.goals);
}

class GoalsError extends GoalsState {
  final String message;

  const GoalsError(this.message);
}