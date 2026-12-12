import 'package:family_budget/core/database/app_database.dart';
import 'package:family_budget/core/database/sync_columns.dart';

/// Vista inmutable de los metadatos de sincronización de una fila local.
///
/// Vive en la capa de datos: el dominio solo conoce `updatedAt`/`deletedAt`
/// en las entidades, no el estado de la cola ni de la sincronización.
class SyncMeta {
  final DateTime updatedAt;
  final DateTime? deletedAt;
  final SyncStatus status;

  const SyncMeta({
    required this.updatedAt,
    this.deletedAt,
    this.status = SyncStatus.synced,
  });

  bool get isDeleted => deletedAt != null;

  bool get hasPendingChanges => status != SyncStatus.synced;

  int get updatedAtMillis => epochMillis(updatedAt);

  @override
  String toString() =>
      'SyncMeta(updatedAt: $updatedAt, deletedAt: $deletedAt, status: $status)';
}

SyncMeta _readSyncMeta(int updatedAt, int? deletedAt, SyncStatus status) {
  return SyncMeta(
    updatedAt: fromEpochMillis(updatedAt),
    deletedAt: deletedAt == null ? null : fromEpochMillis(deletedAt),
    status: status,
  );
}

extension AccountDataSync on AccountData {
  SyncMeta get syncMeta => _readSyncMeta(updatedAt, deletedAt, syncStatus);
}

extension CategoryDataSync on CategoryData {
  SyncMeta get syncMeta => _readSyncMeta(updatedAt, deletedAt, syncStatus);
}

extension TransactionDataSync on TransactionData {
  SyncMeta get syncMeta => _readSyncMeta(updatedAt, deletedAt, syncStatus);
}

extension GoalDataSync on GoalData {
  SyncMeta get syncMeta => _readSyncMeta(updatedAt, deletedAt, syncStatus);
}
