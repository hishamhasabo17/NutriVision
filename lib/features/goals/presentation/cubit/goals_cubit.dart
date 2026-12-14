
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:nutrivision/features/goals/presentation/cubit/goals_state.dart';
import 'package:nutrivision/features/goals/domain/entities/user_goals_entity.dart';
import 'package:nutrivision/features/goals/domain/usecases/get_goals_usecase.dart';
import 'package:nutrivision/features/goals/domain/usecases/save_goals_usecase.dart';

class GoalsCubit extends Cubit<GoalsState> {
  final GetGoalsUsecase getGoalsUseCase;
  final SaveGoalsUsecase saveGoalsUseCase;

  int _requestId = 0;
  bool _isSaving = false;
  bool _isClosing = false;

  GoalsCubit({
    required this.getGoalsUseCase,
    required this.saveGoalsUseCase,
  }) : super(const GoalsInitial());

  bool _isActive(int requestId) {
    return !isClosed &&
        !_isClosing &&
        requestId == _requestId;
  }

  Future<void> loadGoals() async {
    if (isClosed || _isClosing || _isSaving) return;

    final requestId = ++_requestId;

    emit(const GoalsLoading());

    try {
      final goals = await getGoalsUseCase();

      if (!_isActive(requestId)) return;

      emit(GoalsLoaded(goals));
    } catch (_) {
      if (!_isActive(requestId)) return;

      emit(
        const GoalsError('Unable to load goals.'),
      );
    }
  }

  Future<void> saveGoals(UserGoalsEntity goals) async {
    if (isClosed || _isClosing || _isSaving) return;

    final requestId = ++_requestId;

    _isSaving = true;

    emit(const GoalsSaving());

    try {
      await saveGoalsUseCase(goals);

      if (!_isActive(requestId)) return;

      emit(GoalsSaved(goals));
    } catch (_) {
      if (!_isActive(requestId)) return;

      emit(
        const GoalsError('Unable to save goals.'),
      );
    } finally {
      _isSaving = false;
    }
  }

  @override
  Future<void> close() {
    _isClosing = true;
    _requestId++;

    return super.close();
  }
}
