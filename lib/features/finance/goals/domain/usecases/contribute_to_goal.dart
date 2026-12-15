import 'package:family_budget/features/finance/accounts/domain/entities/account_entity.dart';
import 'package:family_budget/features/finance/accounts/domain/repositories/account_repository.dart';
import 'package:family_budget/features/finance/goals/domain/entities/goal_entity.dart';
import 'package:family_budget/features/finance/goals/domain/usecases/ensure_savings_account.dart';
import 'package:family_budget/features/finance/transactions/domain/entities/transfer_entity.dart';
import 'package:family_budget/features/finance/transactions/domain/repositories/transaction_repository.dart';
import 'package:uuid/uuid.dart';

/// Aporta dinero a una meta: lo saca de una cuenta y lo deja en la cuenta de
/// ahorro, todo en una transferencia etiquetada con la meta.
///
/// El dinero se mueve de verdad: la cuenta de origen baja y «Ahorros» sube, así
/// que ese importe deja de estar disponible para gastar. La validación de saldo
/// no se repite aquí a propósito: la hace la capa de transferencias, que ya está
/// probada (`Saldo insuficiente en …`).
class ContributeToGoal {
  final TransactionRepository transactions;
  final AccountRepository accounts;
  final EnsureSavingsAccount ensureSavingsAccount;
  final String ownerId;
  final String vaultId;

  ContributeToGoal({
    required this.transactions,
    required this.accounts,
    required this.ensureSavingsAccount,
    required this.ownerId,
    required this.vaultId,
  });

  Future<TransferEntity> call({
    required GoalEntity goal,
    required String fromAccountRemoteId,
    required double amount,
    DateTime? date,
    String? note,
  }) async {
    if (amount <= 0) {
      throw ArgumentError('El aporte debe ser mayor que cero.');
    }
    if (goal.isArchived) {
      throw Exception(
        'La meta "${goal.name}" está archivada: desarchívala para aportar.',
      );
    }

    final source = await _findAccount(fromAccountRemoteId);
    if (source == null) {
      throw Exception('La cuenta de origen no existe.');
    }
    if (source.currency != goal.currency) {
      throw Exception(
        'La meta "${goal.name}" es en ${goal.currency}: elige una cuenta en '
        'esa moneda.',
      );
    }

    final savings = await ensureSavingsAccount(currency: goal.currency);
    if (fromAccountRemoteId == savings.remoteId) {
      throw ArgumentError(
        'Elige una cuenta distinta de "${savings.name}" para aportar.',
      );
    }

    final transfer = TransferEntity(
      id: '',
      remoteId: const Uuid().v4(),
      amount: amount,
      note: note ?? 'Meta: ${goal.name}',
      date: date ?? DateTime.now(),
      // Si la meta es privada, el movimiento también: si no, la pareja vería
      // en Movimientos un aporte a una meta que no debería conocer.
      isPrivate: goal.isPrivate,
      ownerId: ownerId,
      vaultId: vaultId,
      fromAccountId: fromAccountRemoteId,
      toAccountId: savings.remoteId,
      goalRemoteId: goal.remoteId,
    );

    await transactions.save(transfer);
    return transfer;
  }

  Future<AccountEntity?> _findAccount(String ref) async {
    final all = await accounts.getAccounts();
    for (final account in all) {
      if (!account.isDeleted &&
          (account.id == ref || account.remoteId == ref)) {
        return account;
      }
    }
    return null;
  }
}
