import 'package:family_budget/features/finance/goals/domain/entities/goal_entity.dart';
import 'package:family_budget/features/finance/sync/data/models/reconciliation_result.dart';
import 'package:family_budget/features/finance/sync/data/models/remote_snapshot.dart';
import 'package:family_budget/features/finance/sync/data/models/sync_payload.dart';

abstract class GoalLocalDataSource {
  Future<void> saveGoal(GoalEntity goal);
  Future<void> updateGoal(GoalEntity goal);

  /// Borrado lógico de la meta. No toca el dinero: los movimientos etiquetados
  /// y el saldo de la cuenta de ahorro siguen donde estaban.
  Future<void> deleteGoal(String remoteId);

  /// Metas vivas de la bóveda con el progreso ya calculado.
  Future<List<GoalEntity>> getGoals();

  /// Aplica un snapshot remoto: upsert con resolución de conflictos, tombstones
  /// remotos y detección de metas borradas en otro dispositivo.
  Future<ReconciliationResult> applyRemoteGoals(
    RemoteSnapshot<GoalEntity> snapshot,
  );

  Future<SyncPayload?> readForSync(String remoteId);

  Future<bool> markSynced(String remoteId, int stampMillis);
}
