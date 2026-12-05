import 'package:family_budget/features/finance/sync/data/models/outbox_table.dart';

/// Una entidad local lista para publicarse en Firestore.
class SyncPayload {
  final OutboxEntityType entityType;
  final String remoteId;

  /// Sello (`updatedAt` en ms) de la fila cuando se leyó. Se usa para no marcar
  /// como sincronizada una fila que cambió mientras se enviaba.
  final int stampMillis;

  /// `true` cuando la fila es un tombstone y el remoto debe recibir el borrado.
  final bool isDeleted;

  /// Entidad de dominio ya mapeada (`AccountEntity`, `CategoryEntity` o
  /// `TransactionEntity`).
  final Object entity;

  const SyncPayload({
    required this.entityType,
    required this.remoteId,
    required this.stampMillis,
    required this.isDeleted,
    required this.entity,
  });

  @override
  String toString() =>
      'SyncPayload($entityType/$remoteId, deleted: $isDeleted, stamp: $stampMillis)';
}
