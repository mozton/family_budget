import 'package:family_budget/features/finance/goals/domain/entities/goal_entity.dart';
import 'package:family_budget/features/finance/goals/domain/usecases/ensure_savings_account.dart';
import 'package:family_budget/features/finance/transactions/domain/entities/transfer_entity.dart';
import 'package:family_budget/features/finance/transactions/domain/repositories/transaction_repository.dart';
import 'package:uuid/uuid.dart';

/// Retira dinero de una meta: lo devuelve de la cuenta de ahorro a la cuenta
/// que el usuario elija, con la transferencia etiquetada en sentido contrario.
class WithdrawFromGoal {
  final TransactionRepository transactions;
  final EnsureSavingsAccount ensureSavingsAccount;
  final String ownerId;
  final String vaultId;

  WithdrawFromGoal({
    required this.transactions,
    required this.ensureSavingsAccount,
    required this.ownerId,
    required this.vaultId,
  });

  Future<TransferEntity> call({
    required GoalEntity goal,
    required String toAccountRemoteId,
    required double amount,
    DateTime? date,
    String? note,
  }) async {
    if (amount <= 0) {
      throw ArgumentError('El retiro debe ser mayor que cero.');
    }

    // No se puede sacar de una meta más de lo que tiene ahorrado: ese dinero
    // podría ser de otra meta que comparte la misma cuenta de ahorro.
    if (amount - 0.001 > goal.savedAmount) {
      throw Exception(
        'La meta "${goal.name}" tiene '
        '${goal.savedAmount.toStringAsFixed(2)} ahorrado; no puedes retirar '
        '${amount.toStringAsFixed(2)}.',
      );
    }

    final savings = await ensureSavingsAccount(currency: goal.currency);
    if (toAccountRemoteId == savings.remoteId) {
      throw ArgumentError(
        'Elige una cuenta distinta de "${savings.name}" para retirar.',
      );
    }

    final transfer = TransferEntity(
      id: '',
      remoteId: const Uuid().v4(),
      amount: amount,
      note: note ?? 'Retiro de meta: ${goal.name}',
      date: date ?? DateTime.now(),
      isPrivate: goal.isPrivate,
      currency: goal.currency,
      ownerId: ownerId,
      vaultId: vaultId,
      fromAccountId: savings.remoteId,
      toAccountId: toAccountRemoteId,
      goalRemoteId: goal.remoteId,
    );

    await transactions.save(transfer);
    return transfer;
  }
}
