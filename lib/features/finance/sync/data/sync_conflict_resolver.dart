import 'package:family_budget/core/database/sync_metadata.dart';

/// Decisión de reconciliación entre una fila local y su documento remoto.
enum RemoteApplyDecision {
  /// El remoto es más nuevo (o no hay conflicto): se copia sobre la fila local.
  applyRemote,

  /// La fila local tiene un cambio más reciente sin publicar: se conserva.
  keepLocal,
}

/// Reglas de resolución de conflictos (last-write-wins por `updatedAt`).
///
/// - Sin fila local: se aplica el remoto.
/// - Fila local sin cambios pendientes y viva: gana el más reciente. Así un
///   snapshot viejo (caché offline de Firestore) no pisa datos ya
///   sincronizados, y en empate se acepta el remoto porque la fila local ya
///   venía de ahí.
/// - Fila local con cambios pendientes o con tombstone: gana el más reciente.
///   Empate => gana lo local, porque ese cambio todavía no se publicó.
RemoteApplyDecision decideRemoteApply({
  required SyncMeta? local,
  required DateTime remoteUpdatedAt,
}) {
  if (local == null) {
    return RemoteApplyDecision.applyRemote;
  }
  final remoteIsNewer = remoteUpdatedAt.isAfter(local.updatedAt);
  if (!local.hasPendingChanges && !local.isDeleted) {
    // Fila ya sincronizada: el empate es "mismo documento", no un conflicto.
    return remoteIsNewer || remoteUpdatedAt.isAtSameMomentAs(local.updatedAt)
        ? RemoteApplyDecision.applyRemote
        : RemoteApplyDecision.keepLocal;
  }
  return remoteIsNewer
      ? RemoteApplyDecision.applyRemote
      : RemoteApplyDecision.keepLocal;
}

/// Calcula el siguiente sello de sincronización.
///
/// Siempre avanza: si el reloj del dispositivo está atrasado respecto al sello
/// que se adoptó del remoto (o al que dejó otro dispositivo), se suma un
/// milisegundo para que la edición local no pierda el conflicto por el reloj.
DateTime nextSyncStamp(DateTime? current, DateTime now) {
  if (current == null) {
    return now;
  }
  final utcNow = now.toUtc();
  if (!utcNow.isAfter(current)) {
    return current.add(const Duration(milliseconds: 1));
  }
  return utcNow;
}
