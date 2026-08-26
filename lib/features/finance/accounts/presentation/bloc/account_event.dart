import 'package:family_budget/features/finance/accounts/domain/entities/account_entity.dart';

abstract class AccountEvent {}

class LoadAccountsEvent extends AccountEvent {}

class CreateAccountEvent extends AccountEvent {
  final AccountEntity account;
  CreateAccountEvent(this.account);
}

class UpdateAccountEvent extends AccountEvent {
  final AccountEntity account;
  UpdateAccountEvent(this.account);
}

class DeleteAccountEvent extends AccountEvent {
  final String accountRemoteId;
  DeleteAccountEvent(this.accountRemoteId);
}

class SelectAccountEvent extends AccountEvent {
  final String accountName;
  SelectAccountEvent(this.accountName);
}

class SelectToAccountEven extends AccountEvent {
  final String toAccountName;
  SelectToAccountEven(this.toAccountName);
}
