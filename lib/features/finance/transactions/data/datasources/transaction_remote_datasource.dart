import 'package:family_budget/features/finance/transactions/domain/entities/transaction_entity.dart';

abstract class TransactionRemoteDataSource {
  Future<void> saveTransaction(TransactionEntity transaction);
  Future<List<TransactionEntity>> getTransactionsByOwner(String ownerId);
  Future<void> updateTransaction(TransactionEntity transaction);
  Future<void> deleteTransaction(String transactionId);
}
