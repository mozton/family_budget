import 'package:family_budget/features/profile/domain/repositories/account_deletion_repository.dart';

/// Elimina la cuenta del usuario autenticado y sus datos.
class DeleteAccount {
  final AccountDeletionRepository repository;

  DeleteAccount(this.repository);

  Future<void> call({required String password}) {
    return repository.deleteAccount(password: password);
  }
}
