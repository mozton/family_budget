import 'package:family_budget/features/finance/transactions/domain/entities/expense_entity.dart';
import 'package:family_budget/features/finance/transactions/domain/repositories/transaction_repository.dart';

class CreateExpenseUseCase {
  final TransactionRepository repository;

  CreateExpenseUseCase(this.repository);

  Future<void> call(ExpenseEntity expense) async {
    return await repository.save(expense);
  }
}
