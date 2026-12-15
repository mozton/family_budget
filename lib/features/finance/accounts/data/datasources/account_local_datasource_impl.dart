import 'package:drift/drift.dart';
import 'package:uuid/uuid.dart';
import 'package:family_budget/core/database/app_database.dart';
import 'package:family_budget/core/database/sync_columns.dart';
import 'package:family_budget/core/database/sync_metadata.dart';
import 'package:family_budget/features/finance/accounts/data/datasources/account_local_datasource.dart';
import 'package:family_budget/features/finance/accounts/data/models/account_drift_mapper.dart';
import 'package:family_budget/features/finance/accounts/domain/entities/account_entity.dart';
import 'package:family_budget/features/finance/sync/data/datasources/outbox_local_datasource.dart';
import 'package:family_budget/features/finance/sync/data/datasources/outbox_local_datasource_impl.dart';
import 'package:family_budget/features/finance/sync/data/models/outbox_table.dart';
import 'package:family_budget/features/finance/sync/data/models/reconciliation_result.dart';
import 'package:family_budget/features/finance/sync/data/models/remote_snapshot.dart';
import 'package:family_budget/features/finance/sync/data/models/sync_payload.dart';
import 'package:family_budget/features/finance/sync/data/sync_conflict_resolver.dart';

class AccountLocalDataSourceImpl implements AccountLocalDataSource {
  final AppDatabase database;
  final String vaultId;

  /// Dueño de la sesión: las cuentas privadas de otra persona no se muestran.
  final String userId;
  final Clock clock;
  final OutboxLocalDataSource outbox;

  AccountLocalDataSourceImpl({
    required this.database,
    this.vaultId = '',
    this.userId = '',
    this.clock = systemClock,
    OutboxLocalDataSource? outbox,
  }) : outbox =
           outbox ??
           OutboxLocalDataSourceImpl(
             database: database,
             vaultId: vaultId,
             clock: clock,
           );

  static const _legacyVaultIds = ['', 'vault_12345', 'vault1234'];

  @override
  Future<void> saveAccount(AccountEntity account) async {
    await database.transaction(() async {
      final existing = await _findByRemoteId(account.remoteId);
      final stamp = nextSyncStamp(existing?.syncMeta.updatedAt, clock());
      final companion = account.toCompanion(
        syncStatus: existing == null
            ? SyncStatus.pendingCreate
            : SyncStatus.pendingUpdate,
        updatedAtMillis: epochMillis(stamp),
      );

      if (existing != null) {
        await (database.update(
          database.accounts,
        )..where((a) => a.id.equals(existing.id))).write(companion);
      } else {
        await database.into(database.accounts).insert(companion);
      }

      await outbox.enqueue(
        entityType: OutboxEntityType.account,
        entityRemoteId: account.remoteId,
        operation: OutboxOperation.upsert,
      );
    });
  }

  @override
  Future<void> updateAccount(AccountEntity account) async {
    await database.transaction(() async {
      final existing = await _findByRemoteId(account.remoteId);
      if (existing == null || existing.deletedAt != null) {
        throw Exception('La cuenta que intentas actualizar no existe.');
      }
      final stamp = nextSyncStamp(existing.syncMeta.updatedAt, clock());
      await (database.update(
        database.accounts,
      )..where((a) => a.id.equals(existing.id))).write(
        account.toCompanion(
          syncStatus: SyncStatus.pendingUpdate,
          updatedAtMillis: epochMillis(stamp),
        ),
      );
      await outbox.enqueue(
        entityType: OutboxEntityType.account,
        entityRemoteId: account.remoteId,
        operation: OutboxOperation.upsert,
      );
    });
  }

  @override
  Future<List<AccountEntity>> getAccounts() async {
    await _ensureRemoteIds();
    await _claimLegacyAccounts();
    final accountList = await (database.select(database.accounts)..where(
          (a) =>
              a.vaultId.equals(vaultId) &
              a.deletedAt.isNull() &
              (a.isPrivate.equals(false) | a.ownerId.equals(userId)),
        ))
        .get();
    return accountList.map((e) => e.toEntity()).toList();
  }

  Stream<List<AccountEntity>> watchAccounts() {
    return (database.select(database.accounts)..where(
          (a) =>
              a.vaultId.equals(vaultId) &
              a.deletedAt.isNull() &
              (a.isPrivate.equals(false) | a.ownerId.equals(userId)),
        ))
        .watch()
        .map((list) => list.map((e) => e.toEntity()).toList());
  }

  @override
  Future<void> deleteAccount(String id) async {
    await database.transaction(() async {
      final row = await _find(id);
      if (row == null || row.deletedAt != null) {
        // Borrar algo que ya no existe es idempotente.
        return;
      }
      final stamp = nextSyncStamp(row.syncMeta.updatedAt, clock());
      await (database.update(
        database.accounts,
      )..where((a) => a.id.equals(row.id))).write(
        AccountsCompanion(
          deletedAt: Value(epochMillis(stamp)),
          updatedAt: Value(epochMillis(stamp)),
          syncStatus: const Value(SyncStatus.pendingDelete),
        ),
      );
      await outbox.enqueue(
        entityType: OutboxEntityType.account,
        entityRemoteId: row.remoteId ?? '',
        operation: OutboxOperation.delete,
      );
    });
  }

  @override
  Future<ReconciliationResult> applyRemoteAccounts(
    RemoteSnapshot<AccountEntity> snapshot,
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

        // Un tombstone remoto que no está en la caché no necesita fila local.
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
            database.accounts,
          )..where((a) => a.id.equals(existing.id))).write(companion);
        } else {
          await database.into(database.accounts).insert(companion);
        }
        applied++;
      }

      if (snapshot.allowsDeletionReconciliation) {
        final localRows =
            await (database.select(database.accounts)..where(
                  (a) => a.vaultId.equals(vaultId) & a.deletedAt.isNull(),
                ))
                .get();
        for (final row in localRows) {
          if (row.remoteId == null || seen.contains(row.remoteId)) {
            continue;
          }
          // Un cambio local pendiente no se descarta por un snapshot remoto.
          if (row.syncMeta.hasPendingChanges) {
            continue;
          }
          final stamp = nextSyncStamp(row.syncMeta.updatedAt, clock());
          await (database.update(
            database.accounts,
          )..where((a) => a.id.equals(row.id))).write(
            AccountsCompanion(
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
      entityType: OutboxEntityType.account,
      remoteId: remoteId,
      stampMillis: row.updatedAt,
      isDeleted: row.deletedAt != null,
      entity: row.toEntity(),
    );
  }

  @override
  Future<bool> markSynced(String remoteId, int stampMillis) async {
    final updated =
        await (database.update(database.accounts)..where(
              (a) =>
                  a.remoteId.equals(remoteId) & a.updatedAt.equals(stampMillis),
            ))
            .write(
              const AccountsCompanion(syncStatus: Value(SyncStatus.synced)),
            );
    return updated > 0;
  }

  Future<AccountData?> _findByRemoteId(String remoteId) {
    return (database.select(database.accounts)..where(
          (a) => a.remoteId.equals(remoteId) & a.vaultId.equals(vaultId),
        ))
        .getSingleOrNull();
  }

  /// Busca por id local o por id remoto, sin incluir filas ya borradas.
  Future<AccountData?> _find(String id) async {
    final parsedId = int.tryParse(id);
    if (parsedId != null) {
      final byId =
          await (database.select(database.accounts)..where(
                (a) => a.id.equals(parsedId) & a.vaultId.equals(vaultId),
              ))
              .getSingleOrNull();
      if (byId != null) {
        return byId;
      }
    }
    return _findByRemoteId(id);
  }

  Future<void> _claimLegacyAccounts() async {
    if (vaultId.isEmpty) {
      return;
    }
    final existing =
        await (database.select(database.accounts)
              ..where((a) => a.vaultId.equals(vaultId))
              ..limit(1))
            .getSingleOrNull();
    if (existing != null) {
      return;
    }
    await (database.update(database.accounts)
          ..where((a) => a.vaultId.isIn(_legacyVaultIds)))
        .write(AccountsCompanion(vaultId: Value(vaultId)));
  }

  /// Asigna un `remoteId` a las filas que no lo tienen (datos de versiones
  /// anteriores). Sin id remoto, la fila no puede publicarse ni marcarse como
  /// sincronizada: quedaba pendiente para siempre y la reconciliación la
  /// conservaba en cada ciclo ("keptLocal" sin fin).
  Future<void> _ensureRemoteIds() async {
    final sinId =
        await (database.select(database.accounts)
              ..where((t) => t.vaultId.equals(vaultId) & t.remoteId.isNull()))
            .get();
    for (final row in sinId) {
      await (database.update(database.accounts)
            ..where((t) => t.id.equals(row.id)))
          .write(
            AccountsCompanion(
              remoteId: Value(const Uuid().v4()),
              syncStatus: const Value(SyncStatus.pendingCreate),
            ),
          );
    }
  }

}
