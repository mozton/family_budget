import 'package:family_budget/features/finance/sync/data/models/outbox_table.dart';

/// Intención pendiente de publicar en Firestore.
///
/// El payload no se guarda: el motor de sincronización lo reconstruye desde la
/// fila local en el momento del envío.
class OutboxEntry {
  final int id;
  final String vaultId;
  final OutboxEntityType entityType;
  final String entityRemoteId;
  final OutboxOperation operation;
  final int attempts;
  final DateTime? nextAttemptAt;
  final String? lastError;
  final DateTime createdAt;
  final DateTime recentChangeAt;

  const OutboxEntry({
    required this.id,
    required this.vaultId,
    required this.entityType,
    required this.entityRemoteId,
    required this.operation,
    required this.attempts,
    required this.createdAt,
    required this.recentChangeAt,
    this.nextAttemptAt,
    this.lastError,
  });

  bool get isDelete => operation == OutboxOperation.delete;

  @override
  String toString() =>
      'OutboxEntry($entityType/$entityRemoteId, $operation, attempts: $attempts)';
}
