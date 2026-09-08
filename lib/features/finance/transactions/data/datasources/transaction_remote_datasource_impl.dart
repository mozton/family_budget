import 'package:family_budget/features/finance/transactions/data/datasources/transaction_remote_datasource.dart';
import 'package:family_budget/features/finance/transactions/domain/entities/transaction_entity.dart';

class TransactionRemoteDatasourceImpl implements TransactionRemoteDataSource {
  @override
  Future<void> saveTransaction(TransactionEntity transaction) async {
    // TODO: Implement saveTransaction in Firestore
  }

  @override
  Future<List<TransactionEntity>> getTransactionsByOwner(String ownerId) async {
    // TODO: Implement getTransactionsByOwner from Firestore
    return [];
  }

  @override
  Future<void> updateTransaction(TransactionEntity transaction) async {
    // TODO: Implement updateTransaction in Firestore
  }

  @override
  Future<void> deleteTransaction(String transactionId) async {
    // TODO: Implement deleteTransaction in Firestore
  }
}
