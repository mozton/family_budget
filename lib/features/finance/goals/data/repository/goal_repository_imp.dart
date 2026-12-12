import 'package:family_budget/features/finance/goals/data/datasources/goal_local_datasource.dart';
import 'package:family_budget/features/finance/goals/data/datasources/goal_remote_datasource.dart';
import 'package:family_budget/features/finance/goals/domain/entities/goal_entity.dart';
import 'package:family_budget/features/finance/goals/domain/repositories/goal_repository.dart';
import 'package:family_budget/features/finance/sync/data/sync_engine.dart';
import 'package:flutter/foundation.dart';

class GoalRepositoryImpl implements GoalRepository {
  final GoalLocalDataSource goalLocalDataSource;
  final GoalRemoteDatasource goalRemoteDatasource;
  final SyncEngine? syncEngine;

  /// Bóveda activa: todas las metas están aisladas por aquí.
  final String vaultId;

  GoalRepositoryImpl({
    required this.goalLocalDataSource,
    required this.goalRemoteDatasource,
    required this.vaultId,
    this.syncEngine,
  });

  @override
  Future<List<GoalEntity>> getGoals() async {
    if (vaultId.isNotEmpty) {
      try {
        final snapshot = await goalRemoteDatasource.fetchGoals();
        final result = await goalLocalDataSource.applyRemoteGoals(snapshot);
        debugPrint('Metas reconciliadas: $result');
      } catch (e) {
        debugPrint('No se pudo sincronizar las metas desde Firestore: $e');
      }
    }
    return goalLocalDataSource.getGoals();
  }

  @override
  Future<GoalEntity> saveGoal(GoalEntity goal) async {
    await goalLocalDataSource.saveGoal(goal);
    _requestSync();
    return goal;
  }

  @override
  Future<GoalEntity> updateGoal(GoalEntity goal) async {
    await goalLocalDataSource.updateGoal(goal);
    _requestSync();
    return goal;
  }

  @override
  Future<void> deleteGoal(String remoteId) async {
    await goalLocalDataSource.deleteGoal(remoteId);
    _requestSync();
  }

  void _requestSync() {
    try {
      syncEngine?.requestSync();
    } catch (e) {
      debugPrint('No se pudo pedir la sincronización: $e');
    }
  }
}
