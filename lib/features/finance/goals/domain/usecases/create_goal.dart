import 'package:family_budget/features/finance/goals/domain/entities/goal_entity.dart';
import 'package:family_budget/features/finance/goals/domain/repositories/goal_repository.dart';

class CreateGoal {
  final GoalRepository repository;

  CreateGoal(this.repository);

  Future<GoalEntity> call(GoalEntity goal) => repository.saveGoal(goal);
}
