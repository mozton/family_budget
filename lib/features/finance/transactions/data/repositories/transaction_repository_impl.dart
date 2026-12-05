import 'package:family_budget/features/finance/sync/data/sync_engine.dart';
import 'package:family_budget/features/finance/transactions/data/datasources/transaction_local_datasource.dart';
import 'package:family_budget/features/finance/transactions/data/datasources/transaction_remote_datasource.dart';
import 'package:family_budget/features/finance/transactions/domain/entities/transaction_entity.dart';
import 'package:family_budget/features/finance/transactions/domain/repositories/transaction_repository.dart';
import 'package:flutter/foundation.dart';

class TransactionRepositoryImpl implements TransactionRepository {
  final TransactionLocalDataSource localDataSource;
  final TransactionRemoteDataSource? remoteDataSource;

  /// Motor que publica la cola de salida. Opcional para poder usar el
  /// repositorio en modo local puro (pruebas y arranque sin vault).
  final SyncEngine? syncEngine;
  final String vaultId;
  final String ownerId;

  TransactionRepositoryImpl({
    required this.localDataSource,
    this.remoteDataSource,
    this.syncEngine,
    this.vaultId = '',
    this.ownerId = '',
  });

  bool get _syncEnabled => remoteDataSource != null && vaultId.isNotEmpty;

  @override
  Future<void> save(TransactionEntity transaction) async {
    await localDataSource.saveTransaction(transaction);
    _requestSync();
  }

  @override
  Future<List<TransactionEntity>> getAll() async {
    await _pullRemote();
    return localDataSource.getTransactions();
  }

  @override
  Future<TransactionEntity> getById(String transactionId) async {
    final transactions = await localDataSource.getTransactions();
    return transactions.firstWhere(
      (t) => t.id == transactionId || t.remoteId == transactionId,
      orElse: () => throw Exception('Transaction not found'),
    );
  }

  @override
  Future<void> update(TransactionEntity transaction) async {
    await localDataSource.updateTransaction(transaction);
    _requestSync();
  }

  @override
  Future<void> delete(String transactionId) async {
    await localDataSource.deleteTransaction(transactionId);
    _requestSync();
  }

  /// Descarga el snapshot remoto y lo reconcilia con la caché local.
  ///
  /// Nunca interrumpe la lectura: si Firestore falla se usa lo que hay en
  /// disco, que es la fuente de verdad de la app mientras no haya red.
  Future<void> _pullRemote() async {
    if (!_syncEnabled) {
      return;
    }
    try {
      final snapshot = await remoteDataSource!.fetchTransactions();
      final result = await localDataSource.applyRemoteTransactions(snapshot);
      debugPrint('Transacciones reconciliadas: $result');
    } catch (e) {
      debugPrint('No se pudo sincronizar transacciones desde Firestore: $e');
    }
  }

  void _requestSync() {
    try {
      syncEngine?.requestSync();
    } catch (e) {
      debugPrint('No se pudo programar la sincronización: $e');
    }
  }
}
