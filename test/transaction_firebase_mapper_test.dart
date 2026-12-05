import 'package:family_budget/features/finance/transactions/data/models/transaction_firebase_mapper.dart';
import 'package:family_budget/features/finance/transactions/domain/entities/expense_entity.dart';
import 'package:family_budget/features/finance/transactions/domain/entities/income_entity.dart';
import 'package:family_budget/features/finance/transactions/domain/entities/transfer_entity.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('mapea un ingreso a Firestore y de vuelta', () {
    final income = IncomeEntity(
      id: '1',
      remoteId: 'remote-income',
      amount: 500,
      note: 'salario',
      date: DateTime(2026, 1, 2),
      isPrivate: false,
      ownerId: 'uid-1',
      vaultId: 'vault-1',
      accountId: 'account-1',
      categoryId: 'category-1',
    );

    final map = income.toFirebaseMap('fallback', 'fallback-owner');
    final restored = TransactionFirebaseMapper.fromFirebaseMap(
      map,
      'remote-income',
    );

    expect(restored, isA<IncomeEntity>());
    expect(restored.remoteId, 'remote-income');
    expect(restored.amount, 500);
    expect(restored.note, 'salario');
    expect(restored.ownerId, 'uid-1');
    expect(restored.vaultId, 'vault-1');
    final restoredIncome = restored as IncomeEntity;
    expect(restoredIncome.accountId, 'account-1');
    expect(restoredIncome.categoryId, 'category-1');
  });

  test('mapea un gasto y una transferencia con sus cuentas', () {
    final expense = ExpenseEntity(
      id: '2',
      remoteId: 'remote-expense',
      amount: 200,
      note: 'súper',
      date: DateTime(2026, 1, 3),
      isPrivate: true,
      ownerId: 'uid-1',
      vaultId: 'vault-1',
      accountId: 'account-1',
      categoryId: 'category-2',
    );

    final expenseMap = expense.toFirebaseMap('fallback', 'fallback-owner');
    final restoredExpense =
        TransactionFirebaseMapper.fromFirebaseMap(expenseMap, 'remote-expense')
            as ExpenseEntity;
    expect(restoredExpense.accountId, 'account-1');
    expect(restoredExpense.categoryId, 'category-2');
    expect(restoredExpense.isPrivate, isTrue);

    final transfer = TransferEntity(
      id: '3',
      remoteId: 'remote-transfer',
      amount: 100,
      note: 'ahorro',
      date: DateTime(2026, 1, 4),
      isPrivate: false,
      ownerId: 'uid-1',
      vaultId: 'vault-1',
      fromAccountId: 'account-1',
      toAccountId: 'account-2',
    );

    final transferMap = transfer.toFirebaseMap('fallback', 'fallback-owner');
    final restoredTransfer =
        TransactionFirebaseMapper.fromFirebaseMap(
              transferMap,
              'remote-transfer',
            )
            as TransferEntity;
    expect(restoredTransfer.fromAccountId, 'account-1');
    expect(restoredTransfer.toAccountId, 'account-2');
  });
}
