import 'package:family_budget/features/finance/goals/domain/entities/goal_entity.dart';

abstract class GoalRepository {
  /// Metas vivas de la bóveda con su progreso calculado.
  Future<List<GoalEntity>> getGoals();

  Future<GoalEntity> saveGoal(GoalEntity goal);

  Future<GoalEntity> updateGoal(GoalEntity goal);

  /// Borrado lógico: la meta desaparece, pero **el ahorro no se mueve**.
  Future<void> deleteGoal(String remoteId);
}
