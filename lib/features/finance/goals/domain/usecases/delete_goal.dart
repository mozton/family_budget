import 'package:family_budget/features/finance/goals/domain/repositories/goal_repository.dart';

class DeleteGoal {
  final GoalRepository repository;

  DeleteGoal(this.repository);

  Future<void> call(String remoteId) => repository.deleteGoal(remoteId);
}
