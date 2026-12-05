import 'package:family_budget/features/finance/sync/data/models/outbox_table.dart';
import 'package:family_budget/features/finance/sync/data/models/sync_payload.dart';

/// Puente entre una entidad local y su colección remota.
///
/// El motor de sincronización no conoce cuentas, categorías ni movimientos:
/// solo habla con estos adaptadores.
abstract class SyncTarget {
  OutboxEntityType get entityType;

  /// Estado actual de la fila para publicarla, o `null` si ya no existe.
  Future<SyncPayload?> readForSync(String remoteId);

  /// Marca la fila como sincronizada solo si sigue con el mismo sello.
  Future<bool> markSynced(String remoteId, int stampMillis);

  /// Escribe la entidad (o su tombstone) en Firestore.
  Future<void> push(SyncPayload payload);
}
