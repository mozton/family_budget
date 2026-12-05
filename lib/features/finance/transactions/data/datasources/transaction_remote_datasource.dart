import 'package:family_budget/features/finance/sync/data/models/remote_snapshot.dart';
import 'package:family_budget/features/finance/transactions/domain/entities/transaction_entity.dart';

abstract class TransactionRemoteDataSource {
  /// Publica el estado actual del movimiento (o su tombstone).
  Future<void> upsertTransaction(TransactionEntity transaction);

  /// Descarga los movimientos visibles para el usuario actual.
  Future<RemoteSnapshot<TransactionEntity>> fetchTransactions();
}
