import 'package:drift/drift.dart';
import 'package:family_budget/core/database/app_database.dart';
import 'package:family_budget/core/database/sync_columns.dart';
import 'package:family_budget/core/database/sync_metadata.dart';
import 'package:family_budget/features/finance/goals/data/datasources/goal_local_datasource.dart';
import 'package:family_budget/features/finance/goals/data/models/goal_drift_mapper.dart';
import 'package:family_budget/features/finance/goals/domain/entities/goal_entity.dart';
import 'package:family_budget/features/finance/sync/data/datasources/outbox_local_datasource.dart';
import 'package:family_budget/features/finance/sync/data/datasources/outbox_local_datasource_impl.dart';
import 'package:family_budget/features/finance/sync/data/models/outbox_table.dart';
import 'package:family_budget/features/finance/sync/data/models/reconciliation_result.dart';
import 'package:family_budget/features/finance/sync/data/models/remote_snapshot.dart';
import 'package:family_budget/features/finance/sync/data/models/sync_payload.dart';
import 'package:family_budget/features/finance/sync/data/sync_conflict_resolver.dart';

class GoalLocalDataSourceImpl implements GoalLocalDataSource {
  final AppDatabase database;
  final String vaultId;
  final Clock clock;
  final OutboxLocalDataSource outbox;

  GoalLocalDataSourceImpl({
    required this.database,
    this.vaultId = '',
    this.clock = systemClock,
    OutboxLocalDataSource? outbox,
  }) : outbox =
           outbox ??
           OutboxLocalDataSourceImpl(
             database: database,
             vaultId: vaultId,
             clock: clock,
           );

  @override
  Future<void> saveGoal(GoalEntity goal) async {
    await database.transaction(() async {
      final existing = await _findByRemoteId(goal.remoteId);
      final stamp = nextSyncStamp(existing?.syncMeta.updatedAt, clock());
      final companion = goal.toCompanion(
        syncStatus: existing == null
            ? SyncStatus.pendingCreate
            : SyncStatus.pendingUpdate,
        updatedAtMillis: epochMillis(stamp),
      );

      if (existing != null) {
        await (database.update(
          database.goals,
        )..where((g) => g.id.equals(existing.id))).write(companion);
      } else {
        await database.into(database.goals).insert(companion);
      }

      await outbox.enqueue(
        entityType: OutboxEntityType.goal,
        entityRemoteId: goal.remoteId,
        operation: OutboxOperation.upsert,
      );
    });
  }

  @override
  Future<void> updateGoal(GoalEntity goal) async {
    await database.transaction(() async {
      final existing = await _findByRemoteId(goal.remoteId);
      if (existing == null || existing.deletedAt != null) {
        throw Exception('La meta que intentas actualizar no existe.');
      }
      final stamp = nextSyncStamp(existing.syncMeta.updatedAt, clock());
      await (database.update(
        database.goals,
      )..where((g) => g.id.equals(existing.id))).write(
        goal.toCompanion(
          syncStatus: SyncStatus.pendingUpdate,
          updatedAtMillis: epochMillis(stamp),
        ),
      );
      await outbox.enqueue(
        entityType: OutboxEntityType.goal,
        entityRemoteId: goal.remoteId,
        operation: OutboxOperation.upsert,
      );
    });
  }

  @override
  Future<void> deleteGoal(String remoteId) async {
    await database.transaction(() async {
      final row = await _findByRemoteId(remoteId);
      if (row == null || row.deletedAt != null) {
        // Borrar algo que ya no existe es idempotente.
        return;
      }
      final stamp = nextSyncStamp(row.syncMeta.updatedAt, clock());
      await (database.update(
        database.goals,
      )..where((g) => g.id.equals(row.id))).write(
        GoalsCompanion(
          deletedAt: Value(epochMillis(stamp)),
          updatedAt: Value(epochMillis(stamp)),
          syncStatus: const Value(SyncStatus.pendingDelete),
        ),
      );
      await outbox.enqueue(
        entityType: OutboxEntityType.goal,
        entityRemoteId: remoteId,
        operation: OutboxOperation.delete,
      );
    });
  }

  @override
  Future<List<GoalEntity>> getGoals() async {
    await _claimOrphanGoals();
    final rows =
        await (database.select(database.goals)..where(
              (g) => g.vaultId.equals(vaultId) & g.deletedAt.isNull(),
            ))
            .get();
    if (rows.isEmpty) {
      return const [];
    }

    final saved = await _savedByGoal();
    return rows
        .map((row) => row.toEntity(savedAmount: saved[row.remoteId] ?? 0))
        .toList(growable: false);
  }

  /// Adopta las metas guardadas sin bóveda.
  ///
  /// Una primera versión de la pantalla creaba la meta sin `vaultId`, así que
  /// la fila quedaba invisible (la lista filtra por bóveda) y pendiente de
  /// publicar. Aquí se le asigna la bóveda activa, como ya se hace con las
  /// categorías heredadas, y se marca para republicarse.
  Future<void> _claimOrphanGoals() async {
    if (vaultId.isEmpty) {
      return;
    }
    final orphans =
        await (database.select(database.goals)..where(
              (g) => g.vaultId.equals('') & g.deletedAt.isNull(),
            ))
            .get();
    for (final row in orphans) {
      final stamp = nextSyncStamp(row.syncMeta.updatedAt, clock());
      await (database.update(
        database.goals,
      )..where((g) => g.id.equals(row.id))).write(
        GoalsCompanion(
          vaultId: Value(vaultId),
          updatedAt: Value(epochMillis(stamp)),
          syncStatus: const Value(SyncStatus.pendingCreate),
        ),
      );
      await outbox.enqueue(
        entityType: OutboxEntityType.goal,
        entityRemoteId: row.remoteId ?? '',
        operation: OutboxOperation.upsert,
      );
    }
  }

  /// Ahorrado por meta, en **una sola consulta**.
  ///
  /// El signo sale de la cuenta de destino: si es una cuenta de ahorro el
  /// movimiento suma al progreso; si sale de ella (retiro), resta. Se resuelve
  /// con `is_savings`, así sigue funcionando el día que haya más de una cuenta
  /// de ahorro.
  Future<Map<String, double>> _savedByGoal() async {
    final rows = await database
        .customSelect(
          '''
          SELECT t.goal_remote_id AS goal_id,
                 SUM(CASE WHEN a.is_savings = 1 THEN t.amount ELSE -t.amount END)
                   AS saved
          FROM transactions t
          LEFT JOIN accounts a ON a.remote_id = t.to_account_id
          WHERE t.vault_id = ?
            AND t.goal_remote_id IS NOT NULL
            AND t.deleted_at IS NULL
          GROUP BY t.goal_remote_id
          ''',
          variables: [Variable(vaultId)],
        )
        .get();

    // Se leen los valores crudos: `SUM` devuelve REAL o INTEGER según los
    // datos, y drift exige un tipo Dart concreto al usar `read<T>`.
    return {
      for (final row in rows)
        (row.data['goal_id'] as String): (row.data['saved'] as num? ?? 0)
            .toDouble(),
    };
  }

  @override
  Future<ReconciliationResult> applyRemoteGoals(
    RemoteSnapshot<GoalEntity> snapshot,
  ) async {
    return database.transaction<ReconciliationResult>(() async {
      var applied = 0;
      var keptLocal = 0;
      var removed = 0;
      final seen = <String>{};

      for (final remote in snapshot.items) {
        if (remote.remoteId.isEmpty) {
          continue;
        }
        seen.add(remote.remoteId);

        final existing = await _findByRemoteId(remote.remoteId);
        final remoteUpdatedAt =
            remote.updatedAt ??
            (existing == null ? clock() : existing.syncMeta.updatedAt);

        final decision = decideRemoteApply(
          local: existing?.syncMeta,
          remoteUpdatedAt: remoteUpdatedAt,
        );
        if (decision == RemoteApplyDecision.keepLocal) {
          keptLocal++;
          continue;
        }

        if (remote.deletedAt != null && existing == null) {
          continue;
        }

        // Ya está aplicado tal cual: no se reescribe la fila (evita avisar a
        // los watchers de Drift en cada snapshot que repite el mismo estado).
        if (existing != null &&
            !existing.syncMeta.hasPendingChanges &&
            existing.deletedAt == null &&
            remote.deletedAt == null &&
            existing.updatedAt == epochMillis(remoteUpdatedAt)) {
          continue;
        }

        final companion = remote.toCompanion(
          syncStatus: SyncStatus.synced,
          updatedAtMillis: epochMillis(remoteUpdatedAt),
        );
        if (existing != null) {
          await (database.update(
            database.goals,
          )..where((g) => g.id.equals(existing.id))).write(companion);
        } else {
          await database.into(database.goals).insert(companion);
        }
        applied++;
      }

      if (snapshot.allowsDeletionReconciliation) {
        final localRows =
            await (database.select(database.goals)..where(
                  (g) => g.vaultId.equals(vaultId) & g.deletedAt.isNull(),
                ))
                .get();
        for (final row in localRows) {
          if (row.remoteId == null || seen.contains(row.remoteId)) {
            continue;
          }
          if (row.syncMeta.hasPendingChanges) {
            continue;
          }
          final stamp = nextSyncStamp(row.syncMeta.updatedAt, clock());
          await (database.update(
            database.goals,
          )..where((g) => g.id.equals(row.id))).write(
            GoalsCompanion(
              deletedAt: Value(epochMillis(stamp)),
              updatedAt: Value(epochMillis(stamp)),
              syncStatus: const Value(SyncStatus.synced),
            ),
          );
          removed++;
        }
      }

      return ReconciliationResult(
        applied: applied,
        keptLocal: keptLocal,
        removed: removed,
      );
    });
  }

  @override
  Future<SyncPayload?> readForSync(String remoteId) async {
    final row = await _findByRemoteId(remoteId);
    if (row == null) {
      return null;
    }
    return SyncPayload(
      entityType: OutboxEntityType.goal,
      remoteId: remoteId,
      stampMillis: row.updatedAt,
      isDeleted: row.deletedAt != null,
      entity: row.toEntity(),
    );
  }

  @override
  Future<bool> markSynced(String remoteId, int stampMillis) async {
    final updated =
        await (database.update(database.goals)..where(
              (g) =>
                  g.remoteId.equals(remoteId) & g.updatedAt.equals(stampMillis),
            ))
            .write(const GoalsCompanion(syncStatus: Value(SyncStatus.synced)));
    return updated > 0;
  }

  Future<GoalData?> _findByRemoteId(String remoteId) {
    return (database.select(database.goals)..where(
          (g) => g.remoteId.equals(remoteId) & g.vaultId.equals(vaultId),
        ))
        .getSingleOrNull();
  }
}
