import 'package:family_budget/features/finance/transactions/domain/repositories/transaction_repository.dart';

class DeleteTransactionUseCase {
  final TransactionRepository repository;

  DeleteTransactionUseCase(this.repository);

  Future<void> call(String transactionId) async {
    return await repository.delete(transactionId);
  }
}
