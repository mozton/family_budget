import 'package:family_budget/features/finance/goals/domain/entities/goal_entity.dart';
import 'package:family_budget/features/finance/goals/domain/repositories/goal_repository.dart';

class GetGoals {
  final GoalRepository repository;

  GetGoals(this.repository);

  Future<List<GoalEntity>> call() => repository.getGoals();
}
