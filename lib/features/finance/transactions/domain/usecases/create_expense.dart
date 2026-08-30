import 'package:family_budget/features/finance/transactions/domain/repositories/transaction_repository.dart';

class CreateExpenseUsecase {
  final TransactionRepository repository;

  CreateExpenseUsecase({required this.repository});
}
