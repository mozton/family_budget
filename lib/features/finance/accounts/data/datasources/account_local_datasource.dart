import 'package:family_budget/features/finance/accounts/domain/entities/account_entity.dart';

abstract class AccountLocalDataSource {
  Future<void> saveAccount(AccountEntity account);
  Future<List<AccountEntity>> getAccounts();
  Future<void> deleteAccount(String id);
  Future<void> updateAccount(AccountEntity account);
}
