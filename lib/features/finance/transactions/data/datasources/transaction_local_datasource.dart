import 'package:family_budget/features/finance/transactions/domain/entities/transaction_entity.dart';

abstract class TransactionLocalDataSource {
  Future<void> saveTransaction(TransactionEntity transaction);
  Future<List<TransactionEntity>> getTransactions();
  Stream<List<TransactionEntity>> watchTransactions();
  Future<void> updateTransaction(TransactionEntity transaction);
  Future<void> deleteTransaction(String id);
}
