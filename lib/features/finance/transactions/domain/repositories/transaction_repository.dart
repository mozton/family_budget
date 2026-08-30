import 'package:family_budget/features/finance/transactions/domain/entities/transaction_entity.dart';

abstract class TransactionRepository {
  Future<void> save(TransactionEntity transaction);
  Future<List<TransactionEntity>> getAll();
  Future<TransactionEntity> getById(String transactionId);
  Future<void> update(TransactionEntity transaction);
  Future<void> delete(String transactionId);
}
