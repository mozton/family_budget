import 'package:family_budget/features/finance/sync/data/models/reconciliation_result.dart';
import 'package:family_budget/features/finance/sync/data/models/remote_snapshot.dart';
import 'package:family_budget/features/finance/sync/data/models/sync_payload.dart';
import 'package:family_budget/features/finance/transactions/domain/entities/transaction_entity.dart';

abstract class TransactionLocalDataSource {
  Future<void> saveTransaction(TransactionEntity transaction);

  /// Aplica un snapshot remoto con resolución de conflictos, tombstones y
  /// detección de movimientos borrados en otro dispositivo.
  ///
  /// No toca saldos: los saldos de las cuentas llegan en su propio snapshot,
  /// ya calculados por el dispositivo que originó cada movimiento.
  Future<ReconciliationResult> applyRemoteTransactions(
    RemoteSnapshot<TransactionEntity> snapshot,
  );

  Future<List<TransactionEntity>> getTransactions();
  Stream<List<TransactionEntity>> watchTransactions();
  Future<void> updateTransaction(TransactionEntity transaction);
  Future<void> deleteTransaction(String id);

  Future<SyncPayload?> readForSync(String remoteId);

  Future<bool> markSynced(String remoteId, int stampMillis);
}
