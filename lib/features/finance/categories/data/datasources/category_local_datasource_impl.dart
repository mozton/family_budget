import 'package:drift/drift.dart';
import 'package:uuid/uuid.dart';
import 'package:family_budget/core/database/app_database.dart';
import 'package:family_budget/core/database/sync_columns.dart';
import 'package:family_budget/core/database/sync_metadata.dart';
import 'package:family_budget/features/finance/categories/data/datasources/category_local_datasource.dart';
import 'package:family_budget/features/finance/categories/data/models/category_drift_mapper.dart';
import 'package:family_budget/features/finance/categories/domain/entities/category_entity.dart';
import 'package:family_budget/features/finance/sync/data/datasources/outbox_local_datasource.dart';
import 'package:family_budget/features/finance/sync/data/datasources/outbox_local_datasource_impl.dart';
import 'package:family_budget/features/finance/sync/data/models/outbox_table.dart';
import 'package:family_budget/features/finance/sync/data/models/reconciliation_result.dart';
import 'package:family_budget/features/finance/sync/data/models/remote_snapshot.dart';
import 'package:family_budget/features/finance/sync/data/models/sync_payload.dart';
import 'package:family_budget/features/finance/sync/data/sync_conflict_resolver.dart';

class CategoryLocalDataSourceImpl implements CategoryLocalDataSource {
  final AppDatabase database;
  final String vaultId;

  /// Dueño de la sesión: las categorías privadas de otra persona no se ven.
  final String userId;
  final Clock clock;
  final OutboxLocalDataSource outbox;

  CategoryLocalDataSourceImpl({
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
  Future<List<CategoryEntity>> getCategories() async {
    await _ensureRemoteIds();
    await _claimLegacyCategories();
    final list = await (database.select(database.categories)..where(
          (c) =>
              c.vaultId.equals(vaultId) &
              c.deletedAt.isNull() &
              (c.isPrivate.equals(false) | c.ownerId.equals(userId)),
        ))
        .get();
    return list.map((e) => e.toEntity()).toList();
  }

  @override
  Future<CategoryEntity?> getCategory(String id) async {
    final row = await _find(id);
    if (row == null || row.deletedAt != null) {
      return null;
    }
    return row.toEntity();
  }

  @override
  Future<void> deleteCategory(String id) async {
    await database.transaction(() async {
      final row = await _find(id);
      if (row == null || row.deletedAt != null) {
        return;
      }
      final stamp = nextSyncStamp(row.syncMeta.updatedAt, clock());
      await (database.update(
        database.categories,
      )..where((c) => c.id.equals(row.id))).write(
        CategoriesCompanion(
          deletedAt: Value(epochMillis(stamp)),
          updatedAt: Value(epochMillis(stamp)),
          syncStatus: const Value(SyncStatus.pendingDelete),
        ),
      );
      await outbox.enqueue(
        entityType: OutboxEntityType.category,
        entityRemoteId: row.remoteId ?? '',
        operation: OutboxOperation.delete,
      );
    });
  }

  @override
  Future<void> saveCategory(CategoryEntity category) async {
    await database.transaction(() async {
      final existing = await _findByRemoteId(category.remoteId);
      final stamp = nextSyncStamp(existing?.syncMeta.updatedAt, clock());
      final companion = category.toCompanion(
        syncStatus: existing == null
            ? SyncStatus.pendingCreate
            : SyncStatus.pendingUpdate,
        updatedAtMillis: epochMillis(stamp),
      );

      if (existing != null) {
        await (database.update(
          database.categories,
        )..where((c) => c.id.equals(existing.id))).write(companion);
      } else {
        await database.into(database.categories).insert(companion);
      }

      await outbox.enqueue(
        entityType: OutboxEntityType.category,
        entityRemoteId: category.remoteId,
        operation: OutboxOperation.upsert,
      );
    });
  }

  @override
  Future<CategoryEntity> updateCategory(CategoryEntity category) async {
    await database.transaction(() async {
      final existing = await _findByRemoteId(category.remoteId);
      if (existing == null || existing.deletedAt != null) {
        throw Exception('La categoría que intentas actualizar no existe.');
      }
      final stamp = nextSyncStamp(existing.syncMeta.updatedAt, clock());
      await (database.update(
        database.categories,
      )..where((c) => c.id.equals(existing.id))).write(
        category.toCompanion(
          syncStatus: SyncStatus.pendingUpdate,
          updatedAtMillis: epochMillis(stamp),
        ),
      );
      await outbox.enqueue(
        entityType: OutboxEntityType.category,
        entityRemoteId: category.remoteId,
        operation: OutboxOperation.upsert,
      );
    });
    return category;
  }

  @override
  Future<ReconciliationResult> applyRemoteCategories(
    RemoteSnapshot<CategoryEntity> snapshot,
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
            database.categories,
          )..where((c) => c.id.equals(existing.id))).write(companion);
        } else {
          await database.into(database.categories).insert(companion);
        }
        applied++;
      }

      if (snapshot.allowsDeletionReconciliation) {
        final localRows =
            await (database.select(database.categories)..where(
                  (c) => c.vaultId.equals(vaultId) & c.deletedAt.isNull(),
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
            database.categories,
          )..where((c) => c.id.equals(row.id))).write(
            CategoriesCompanion(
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
      entityType: OutboxEntityType.category,
      remoteId: remoteId,
      stampMillis: row.updatedAt,
      isDeleted: row.deletedAt != null,
      entity: row.toEntity(),
    );
  }

  @override
  Future<bool> markSynced(String remoteId, int stampMillis) async {
    final updated =
        await (database.update(database.categories)..where(
              (c) =>
                  c.remoteId.equals(remoteId) & c.updatedAt.equals(stampMillis),
            ))
            .write(
              const CategoriesCompanion(syncStatus: Value(SyncStatus.synced)),
            );
    return updated > 0;
  }

  Future<CategoryData?> _findByRemoteId(String remoteId) {
    return (database.select(database.categories)..where(
          (c) => c.remoteId.equals(remoteId) & c.vaultId.equals(vaultId),
        ))
        .getSingleOrNull();
  }

  /// Busca por id local o por id remoto, incluyendo tombstones para que el
  /// borrado repetido sea idempotente.
  Future<CategoryData?> _find(String id) async {
    final parsedId = int.tryParse(id);
    if (parsedId != null) {
      final byId =
          await (database.select(database.categories)..where(
                (c) => c.id.equals(parsedId) & c.vaultId.equals(vaultId),
              ))
              .getSingleOrNull();
      if (byId != null) {
        return byId;
      }
    }
    return _findByRemoteId(id);
  }

  Future<void> _claimLegacyCategories() async {
    if (vaultId.isEmpty) {
      return;
    }
    final existing =
        await (database.select(database.categories)
              ..where((c) => c.vaultId.equals(vaultId))
              ..limit(1))
            .getSingleOrNull();
    if (existing != null) {
      return;
    }
    await (database.update(database.categories)
          ..where((c) => c.vaultId.isIn(_legacyVaultIds)))
        .write(CategoriesCompanion(vaultId: Value(vaultId)));
  }

  /// Asigna un `remoteId` a las filas que no lo tienen (datos de versiones
  /// anteriores). Sin id remoto, la fila no puede publicarse ni marcarse como
  /// sincronizada: quedaba pendiente para siempre y la reconciliación la
  /// conservaba en cada ciclo ("keptLocal" sin fin).
  Future<void> _ensureRemoteIds() async {
    final sinId =
        await (database.select(database.categories)
              ..where((t) => t.vaultId.equals(vaultId) & t.remoteId.isNull()))
            .get();
    for (final row in sinId) {
      await (database.update(database.categories)
            ..where((t) => t.id.equals(row.id)))
          .write(
            CategoriesCompanion(
              remoteId: Value(const Uuid().v4()),
              syncStatus: const Value(SyncStatus.pendingCreate),
            ),
          );
    }
  }

}
