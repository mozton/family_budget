import 'package:family_budget/core/database/sync_columns.dart';
import 'package:family_budget/core/database/sync_metadata.dart';
import 'package:family_budget/features/finance/sync/data/sync_conflict_resolver.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final base = DateTime.utc(2026, 1, 1, 12);

  SyncMeta meta({
    required DateTime updatedAt,
    DateTime? deletedAt,
    SyncStatus status = SyncStatus.synced,
  }) {
    return SyncMeta(updatedAt: updatedAt, deletedAt: deletedAt, status: status);
  }

  group('decideRemoteApply', () {
    test('sin fila local siempre aplica el remoto', () {
      expect(
        decideRemoteApply(local: null, remoteUpdatedAt: base),
        RemoteApplyDecision.applyRemote,
      );
    });

    test('un sello local adelantado por el reloj bloquea al remoto más viejo '
        '(limitación conocida de LWW con relojes de cliente)', () {
      final local = meta(
        updatedAt: base.add(const Duration(hours: 1)),
        status: SyncStatus.synced,
      );
      expect(
        decideRemoteApply(local: local, remoteUpdatedAt: base),
        RemoteApplyDecision.keepLocal,
      );
    });

    test(
      'un remoto más viejo no pisa una fila sincronizada (caché offline)',
      () {
        final local = meta(updatedAt: base, status: SyncStatus.synced);
        expect(
          decideRemoteApply(
            local: local,
            remoteUpdatedAt: base.subtract(const Duration(minutes: 10)),
          ),
          RemoteApplyDecision.keepLocal,
        );
      },
    );

    test('un cambio local pendiente más nuevo gana', () {
      final local = meta(
        updatedAt: base.add(const Duration(minutes: 5)),
        status: SyncStatus.pendingUpdate,
      );
      expect(
        decideRemoteApply(local: local, remoteUpdatedAt: base),
        RemoteApplyDecision.keepLocal,
      );
    });

    test('un cambio remoto más nuevo gana sobre el pendiente local', () {
      final local = meta(updatedAt: base, status: SyncStatus.pendingUpdate);
      expect(
        decideRemoteApply(
          local: local,
          remoteUpdatedAt: base.add(const Duration(minutes: 1)),
        ),
        RemoteApplyDecision.applyRemote,
      );
    });

    test('en empate se conserva el cambio local pendiente', () {
      final local = meta(updatedAt: base, status: SyncStatus.pendingCreate);
      expect(
        decideRemoteApply(local: local, remoteUpdatedAt: base),
        RemoteApplyDecision.keepLocal,
      );
    });

    test('un tombstone local gana si el remoto no cambió después', () {
      final local = meta(
        updatedAt: base,
        deletedAt: base,
        status: SyncStatus.pendingDelete,
      );
      expect(
        decideRemoteApply(local: local, remoteUpdatedAt: base),
        RemoteApplyDecision.keepLocal,
      );
    });

    test('un remoto más nuevo que el tombstone resucita la fila', () {
      final local = meta(
        updatedAt: base,
        deletedAt: base,
        status: SyncStatus.pendingDelete,
      );
      expect(
        decideRemoteApply(
          local: local,
          remoteUpdatedAt: base.add(const Duration(seconds: 1)),
        ),
        RemoteApplyDecision.applyRemote,
      );
    });
  });

  group('nextSyncStamp', () {
    test('usa el reloj cuando no hay sello previo', () {
      expect(nextSyncStamp(null, base), base);
    });

    test('avanza un milisegundo si el reloj está atrasado', () {
      final current = base.add(const Duration(minutes: 10));
      expect(
        nextSyncStamp(current, base),
        current.add(const Duration(milliseconds: 1)),
      );
    });

    test('nunca retrocede respecto al sello actual', () {
      final current = base;
      expect(nextSyncStamp(current, base).isAfter(current), isTrue);
    });
  });
}
