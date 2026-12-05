import 'package:family_budget/features/finance/sync/data/models/outbox_entry.dart';
import 'package:family_budget/features/finance/sync/data/models/outbox_table.dart';

/// Cola de salida local.
///
/// Todas las escrituras de un datasource local enqueuean dentro de la misma
/// transacción de Drift, de modo que nunca queda estado local sin intención de
/// sincronizar (patrón transactional outbox).
abstract class OutboxLocalDataSource {
  /// Registra (o coalesce) la intención pendiente de una entidad.
  Future<void> enqueue({
    required OutboxEntityType entityType,
    required String entityRemoteId,
    required OutboxOperation operation,
  });

  /// Entradas listas para enviar, en orden de llegada.
  Future<List<OutboxEntry>> dueEntries({int limit = 50});

  /// Reintenta más tarde sin consumir intento (la fila cambió durante el envío).
  Future<void> defer(int entryId, {required Duration delay});

  /// Registra un fallo de envío y programa el siguiente intento.
  Future<void> recordFailure(
    int entryId, {
    required Object error,
    required Duration delay,
  });

  Future<void> remove(int entryId);

  Future<int> pendingCount();

  Stream<int> watchPendingCount();

  Future<void> clear();
}
