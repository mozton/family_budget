import 'package:family_budget/features/finance/transactions/data/datasources/transaction_local_datasource.dart';
import 'package:family_budget/features/finance/transactions/domain/entities/transaction_entity.dart';
import 'package:family_budget/features/finance/transactions/domain/repositories/transaction_repository.dart';

class TransactionRepositoryImpl implements TransactionRepository {
  final TransactionLocalDataSource localDataSource;
  // TODO: Add TransactionRemoteDataSource when ready

  TransactionRepositoryImpl({
    required this.localDataSource,
  });

  @override
  Future<void> save(TransactionEntity transaction) async {
    await localDataSource.saveTransaction(transaction);
    // TODO: Publish to RemoteDataSource
  }

  @override
  Future<List<TransactionEntity>> getAll() async {
    // TODO: Sync with RemoteDataSource
    return await localDataSource.getTransactions();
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
    // TODO: Publish to RemoteDataSource
  }

  @override
  Future<void> delete(String transactionId) async {
    await localDataSource.deleteTransaction(transactionId);
    // TODO: Publish to RemoteDataSource
  }
}
