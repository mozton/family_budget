import 'package:family_budget/features/finance/transactions/domain/entities/income_entity.dart';
import 'package:family_budget/features/finance/transactions/domain/repositories/transaction_repository.dart';

class CreateIncomeUseCase {
  final TransactionRepository repository;

  CreateIncomeUseCase(this.repository);

  Future<void> call(IncomeEntity income) async {
    return await repository.save(income);
  }
}
