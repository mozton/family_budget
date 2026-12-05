import 'dart:async';

import 'package:family_budget/core/database/app_database.dart';
import 'package:family_budget/core/database/sync_columns.dart';
import 'package:family_budget/features/finance/sync/data/datasources/outbox_local_datasource.dart';
import 'package:family_budget/features/finance/sync/data/models/outbox_table.dart';
import 'package:family_budget/features/finance/sync/data/sync_target.dart';
import 'package:flutter/foundation.dart';

/// Resultado de una pasada del motor de sincronización.
class SyncDrainSummary {
  final int pushed;
  final int failed;
  final int deferred;
  final int discarded;
  final int purgedTombstones;

  const SyncDrainSummary({
    this.pushed = 0,
    this.failed = 0,
    this.deferred = 0,
    this.discarded = 0,
    this.purgedTombstones = 0,
  });

  bool get didSomething =>
      pushed > 0 || failed > 0 || deferred > 0 || discarded > 0;

  @override
  String toString() =>
      'SyncDrainSummary(pushed: $pushed, failed: $failed, deferred: $deferred, '
      'discarded: $discarded, purged: $purgedTombstones)';
}

/// Publica la cola de salida local en Firestore con reintentos controlados.
///
/// Diseño:
/// - La intención se registra en la misma transacción que el cambio local, así
///   que nunca hay estado local sin intención de sincronizar.
/// - El payload se reconstruye desde la fila local en el momento del envío;
///   si la fila cambió mientras se enviaba, el sello no coincide, la entrada se
///   aplaza y se reenvía el estado nuevo (nunca se publica algo obsoleto).
/// - Los fallos se reintentan con backoff exponencial y quedan visibles en
///   `pendingCount`; no se descartan intenciones.
class SyncEngine {
  /// Primer reintento: 2s, luego 4s, 8s... hasta [maxRetryDelay].
  static const Duration retryBaseDelay = Duration(seconds: 2);

  /// Tope del backoff. Pasado ese punto se sigue reintentando sin crecer.
  static const Duration maxRetryDelay = Duration(minutes: 15);

  /// Antigüedad mínima de un tombstone ya sincronizado para purgarlo localmente.
  ///
  /// El remoto conserva su tombstone más tiempo: la purga local solo libera
  /// espacio de filas que ya no pueden resucitar.
  static const Duration tombstoneRetention = Duration(days: 30);

  static const Duration _drainDebounce = Duration(milliseconds: 300);
  static const Duration _retryInterval = Duration(seconds: 20);

  final AppDatabase database;
  final OutboxLocalDataSource outbox;
  final Clock clock;

  final Map<OutboxEntityType, SyncTarget> _targets;

  Timer? _debounce;
  Timer? _retryTimer;
  Future<SyncDrainSummary>? _inFlight;
  bool _disposed = false;

  SyncEngine({
    required this.database,
    required this.outbox,
    required List<SyncTarget> targets,
    this.clock = systemClock,
  }) : _targets = {for (final target in targets) target.entityType: target};

  int get pendingCount => _pendingCount;
  int _pendingCount = 0;

  /// Arranca el reintento periódico y hace una primera pasada.
  void start() {
    if (_disposed) {
      return;
    }
    _retryTimer ??= Timer.periodic(_retryInterval, (_) => requestSync());
    requestSync();
  }

  /// Pide una pasada con debounce: los guardados en ráfaga se agrupan.
  void requestSync() {
    if (_disposed) {
      return;
    }
    _debounce?.cancel();
    _debounce = Timer(_drainDebounce, () {
      unawaited(drain());
    });
  }

  /// Ejecuta una pasada. Las llamadas concurrentes comparten la misma pasada.
  Future<SyncDrainSummary> drain() {
    final inFlight = _inFlight;
    if (inFlight != null) {
      return inFlight;
    }
    final future = _drain();
    _inFlight = future;
    return future.whenComplete(() {
      _inFlight = null;
    });
  }

  Future<SyncDrainSummary> _drain() async {
    var pushed = 0;
    var failed = 0;
    var deferred = 0;
    var discarded = 0;
    var purged = 0;

    final entries = await outbox.dueEntries(limit: 100);
    for (final entry in entries) {
      if (_disposed) {
        break;
      }
      final target = _targets[entry.entityType];
      if (target == null) {
        await outbox.remove(entry.id);
        discarded++;
        continue;
      }

      final payload = await target.readForSync(entry.entityRemoteId);
      if (payload == null) {
        // La fila local ya no existe: la intención quedó obsoleta.
        await outbox.remove(entry.id);
        discarded++;
        continue;
      }

      try {
        await target.push(payload);
        final applied = await target.markSynced(
          payload.remoteId,
          payload.stampMillis,
        );
        if (applied) {
          await outbox.remove(entry.id);
          pushed++;
        } else {
          final current = await target.readForSync(payload.remoteId);
          if (current == null) {
            await outbox.remove(entry.id);
            discarded++;
          } else {
            // Cambió durante el envío: se reenvía el estado nuevo.
            await outbox.defer(entry.id, delay: retryBaseDelay);
            deferred++;
          }
        }
      } catch (error) {
        failed++;
        debugPrint(
          'No se pudo sincronizar ${entry.entityType.name} '
          '${entry.entityRemoteId}: $error',
        );
        await outbox.recordFailure(
          entry.id,
          error: error,
          delay: retryDelayFor(entry.attempts + 1),
        );
      }
    }

    try {
      purged = await database.purgeSyncTombstones(
        olderThan: clock().subtract(tombstoneRetention),
      );
    } catch (error) {
      debugPrint('No se pudieron purgar los tombstones locales: $error');
    }

    await refreshPendingCount();
    return SyncDrainSummary(
      pushed: pushed,
      failed: failed,
      deferred: deferred,
      discarded: discarded,
      purgedTombstones: purged,
    );
  }

  /// Backoff exponencial determinista (sin jitter) para que sea verificable.
  Duration retryDelayFor(int attempts) {
    var millis = retryBaseDelay.inMilliseconds;
    for (var i = 1; i < attempts; i++) {
      if (millis >= maxRetryDelay.inMilliseconds) {
        return maxRetryDelay;
      }
      millis *= 2;
    }
    return millis >= maxRetryDelay.inMilliseconds
        ? maxRetryDelay
        : Duration(milliseconds: millis);
  }

  Future<int> refreshPendingCount() async {
    try {
      _pendingCount = await outbox.pendingCount();
    } catch (error) {
      debugPrint('No se pudo contar la cola de sincronización: $error');
    }
    return _pendingCount;
  }

  Stream<int> watchPendingCount() => outbox.watchPendingCount();

  /// Libera los temporizadores. Se llama al desmontar el ámbito del vault.
  Future<void> dispose() async {
    _disposed = true;
    _debounce?.cancel();
    _retryTimer?.cancel();
    _debounce = null;
    _retryTimer = null;
    final inFlight = _inFlight;
    if (inFlight != null) {
      try {
        await inFlight;
      } catch (_) {
        // El error ya se registró en la cola.
      }
    }
  }
}
