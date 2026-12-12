import 'package:family_budget/features/finance/goals/domain/entities/goal_entity.dart';
import 'package:family_budget/features/finance/sync/data/models/remote_snapshot.dart';

abstract class GoalRemoteDatasource {
  Future<void> upsertGoal(GoalEntity goal);

  Future<RemoteSnapshot<GoalEntity>> fetchGoals();
}
