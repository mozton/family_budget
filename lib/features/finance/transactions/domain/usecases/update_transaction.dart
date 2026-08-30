import 'package:family_budget/features/finance/transactions/domain/entities/transaction_entity.dart';
import 'package:family_budget/features/finance/transactions/domain/repositories/transaction_repository.dart';

class UpdateTransactionUsecase {
  final TransactionRepository repository;

  UpdateTransactionUsecase(this.repository);

  Future<void> call(TransactionEntity transaction) async {
    return await repository.update(transaction);
  }
}
