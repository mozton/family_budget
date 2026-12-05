import 'package:drift/native.dart';
import 'package:family_budget/core/database/app_database.dart';
import 'package:family_budget/features/finance/accounts/data/datasources/account_local_datasource_impl.dart';
import 'package:family_budget/features/finance/accounts/domain/entities/account_entity.dart';
import 'package:family_budget/features/finance/transactions/data/datasources/transaction_local_datasource_impl.dart';
import 'package:family_budget/features/finance/transactions/domain/entities/income_entity.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('cada usuario solo ve sus transacciones privadas', () async {
    final database = AppDatabase.forTesting(NativeDatabase.memory());
    addTearDown(database.close);

    final accountLocal = AccountLocalDataSourceImpl(
      database: database,
      vaultId: 'vault-1',
    );
    await accountLocal.saveAccount(
      AccountEntity(
        id: '',
        remoteId: 'account-1',
        name: 'Cuenta compartida',
        icon: Icons.account_balance,
        color: const Color(0xFF3B82F6),
        type: AccountType.bank,
        balance: 1000,
        isPrivate: false,
        ownerId: 'user-a',
        vaultId: 'vault-1',
      ),
    );

    final userA = TransactionLocalDataSourceImpl(
      database: database,
      vaultId: 'vault-1',
      userId: 'user-a',
    );
    final userB = TransactionLocalDataSourceImpl(
      database: database,
      vaultId: 'vault-1',
      userId: 'user-b',
    );

    Future<void> save({
      required TransactionLocalDataSourceImpl source,
      required String remoteId,
      required String note,
      required String ownerId,
      required bool isPrivate,
    }) {
      return source.saveTransaction(
        IncomeEntity(
          id: '',
          remoteId: remoteId,
          amount: 10,
          note: note,
          date: DateTime(2026, 1, 2),
          isPrivate: isPrivate,
          ownerId: ownerId,
          vaultId: 'vault-1',
          accountId: 'account-1',
          categoryId: '',
        ),
      );
    }

    await save(
      source: userA,
      remoteId: 'shared',
      note: 'compartida',
      ownerId: 'user-a',
      isPrivate: false,
    );
    await save(
      source: userA,
      remoteId: 'private-a',
      note: 'privada de A',
      ownerId: 'user-a',
      isPrivate: true,
    );
    await save(
      source: userB,
      remoteId: 'private-b',
      note: 'privada de B',
      ownerId: 'user-b',
      isPrivate: true,
    );

    final visibleA = await userA.getTransactions();
    final visibleB = await userB.getTransactions();

    expect(
      visibleA.map((e) => e.note),
      containsAll(['compartida', 'privada de A']),
    );
    expect(visibleA.map((e) => e.note), isNot(contains('privada de B')));
    expect(
      visibleB.map((e) => e.note),
      containsAll(['compartida', 'privada de B']),
    );
    expect(visibleB.map((e) => e.note), isNot(contains('privada de A')));
  });
}
