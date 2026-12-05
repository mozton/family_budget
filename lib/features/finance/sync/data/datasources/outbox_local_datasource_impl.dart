import 'package:drift/drift.dart';
import 'package:family_budget/core/database/app_database.dart';
import 'package:family_budget/core/database/sync_columns.dart';
import 'package:family_budget/features/finance/sync/data/datasources/outbox_local_datasource.dart';
import 'package:family_budget/features/finance/sync/data/models/outbox_entry.dart';
import 'package:family_budget/features/finance/sync/data/models/outbox_table.dart';

class OutboxLocalDataSourceImpl implements OutboxLocalDataSource {
  final AppDatabase database;
  final String vaultId;
  final Clock clock;

  OutboxLocalDataSourceImpl({
    required this.database,
    this.vaultId = '',
    this.clock = systemClock,
  });

  @override
  Future<void> enqueue({
    required OutboxEntityType entityType,
    required String entityRemoteId,
    required OutboxOperation operation,
  }) async {
    if (entityRemoteId.trim().isEmpty) {
      // Sin id remoto no hay documento que publicar.
      return;
    }
    // Se ejecuta dentro de la transacción del datasource que llama (Drift usa
    // zonas), por eso no se abre una transacción propia aquí.
    final now = epochMillis(clock());
    final existing =
        await (database.select(database.outboxEntries)..where(
              (o) =>
                  o.vaultId.equals(vaultId) &
                  o.entityType.equalsValue(entityType) &
                  o.entityRemoteId.equals(entityRemoteId),
            ))
            .getSingleOrNull();

    if (existing == null) {
      await database
          .into(database.outboxEntries)
          .insert(
            OutboxEntriesCompanion.insert(
              vaultId: vaultId,
              entityType: entityType,
              entityRemoteId: entityRemoteId,
              operation: operation,
              createdAt: now,
              recentChangeAt: now,
            ),
          );
      return;
    }

    // Coalescencia: un borrado nunca se degrada a upsert y cualquier cambio
    // nuevo reinicia el presupuesto de intentos.
    final nextOperation = existing.operation == OutboxOperation.delete
        ? OutboxOperation.delete
        : operation;
    await (database.update(
      database.outboxEntries,
    )..where((o) => o.id.equals(existing.id))).write(
      OutboxEntriesCompanion(
        operation: Value(nextOperation),
        attempts: const Value(0),
        nextAttemptAt: const Value(null),
        lastError: const Value(null),
        recentChangeAt: Value(now),
      ),
    );
  }

  @override
  Future<List<OutboxEntry>> dueEntries({int limit = 50}) async {
    final now = epochMillis(clock());
    final rows =
        await (database.select(database.outboxEntries)
              ..where(
                (o) =>
                    o.vaultId.equals(vaultId) &
                    (o.nextAttemptAt.isNull() |
                        o.nextAttemptAt.isSmallerOrEqualValue(now)),
              )
              ..orderBy([(o) => OrderingTerm.asc(o.createdAt)])
              ..limit(limit))
            .get();
    return rows.map(_toEntry).toList();
  }

  @override
  Future<void> defer(int entryId, {required Duration delay}) async {
    await (database.update(
      database.outboxEntries,
    )..where((o) => o.id.equals(entryId))).write(
      OutboxEntriesCompanion(
        attempts: const Value(0),
        nextAttemptAt: Value(epochMillis(clock().add(delay))),
        lastError: const Value(null),
      ),
    );
  }

  @override
  Future<void> recordFailure(
    int entryId, {
    required Object error,
    required Duration delay,
  }) async {
    final row = await (database.select(
      database.outboxEntries,
    )..where((o) => o.id.equals(entryId))).getSingleOrNull();
    if (row == null) {
      return;
    }
    await (database.update(
      database.outboxEntries,
    )..where((o) => o.id.equals(entryId))).write(
      OutboxEntriesCompanion(
        attempts: Value(row.attempts + 1),
        nextAttemptAt: Value(epochMillis(clock().add(delay))),
        lastError: Value(error.toString()),
      ),
    );
  }

  @override
  Future<void> remove(int entryId) async {
    await (database.delete(
      database.outboxEntries,
    )..where((o) => o.id.equals(entryId))).go();
  }

  @override
  Future<int> pendingCount() async {
    final count = database.outboxEntries.id.count();
    final query = database.selectOnly(database.outboxEntries)
      ..addColumns([count])
      ..where(database.outboxEntries.vaultId.equals(vaultId));
    final row = await query.getSingle();
    return row.read(count) ?? 0;
  }

  @override
  Stream<int> watchPendingCount() {
    final count = database.outboxEntries.id.count();
    final query = database.selectOnly(database.outboxEntries)
      ..addColumns([count])
      ..where(database.outboxEntries.vaultId.equals(vaultId));
    return query.watchSingle().map((row) => row.read(count) ?? 0);
  }

  @override
  Future<void> clear() async {
    await (database.delete(
      database.outboxEntries,
    )..where((o) => o.vaultId.equals(vaultId))).go();
  }

  OutboxEntry _toEntry(OutboxEntryData row) {
    return OutboxEntry(
      id: row.id,
      vaultId: row.vaultId,
      entityType: row.entityType,
      entityRemoteId: row.entityRemoteId,
      operation: row.operation,
      attempts: row.attempts,
      nextAttemptAt: row.nextAttemptAt == null
          ? null
          : fromEpochMillis(row.nextAttemptAt!),
      lastError: row.lastError,
      createdAt: fromEpochMillis(row.createdAt),
      recentChangeAt: fromEpochMillis(row.recentChangeAt),
    );
  }
}
