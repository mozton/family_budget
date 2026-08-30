import 'package:family_budget/features/finance/accounts/domain/repositories/account_repository.dart';
import 'package:family_budget/features/finance/categories/domain/repositories/category_reposiroty.dart';
import 'package:family_budget/features/finance/transactions/domain/entities/transaction_entity.dart';

class TransactionEffectService {
  final AccountRepository accountRepository;
  final CategoryRepository categoryRepository;

  TransactionEffectService({
    required this.accountRepository,
    required this.categoryRepository,
  });

  Future<void> apply(TransactionEntity transaction) async {}

  Future<void> revert(TransactionEntity transaction) async {}
}
