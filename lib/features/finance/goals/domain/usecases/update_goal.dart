import 'package:family_budget/features/finance/goals/domain/entities/goal_entity.dart';
import 'package:family_budget/features/finance/goals/domain/repositories/goal_repository.dart';

class UpdateGoal {
  final GoalRepository repository;

  UpdateGoal(this.repository);

  Future<GoalEntity> call(GoalEntity goal) => repository.updateGoal(goal);
}
