import 'package:drift/native.dart';
import 'package:family_budget/core/database/app_database.dart';
import 'package:family_budget/features/finance/accounts/data/datasources/account_local_datasource_impl.dart';
import 'package:family_budget/features/finance/accounts/domain/entities/account_entity.dart';
import 'package:family_budget/features/finance/categories/data/datasources/category_local_datasource_impl.dart';
import 'package:family_budget/features/finance/categories/domain/entities/category_entity.dart';
import 'package:family_budget/features/finance/transactions/data/datasources/transaction_local_datasource_impl.dart';
import 'package:family_budget/features/finance/transactions/domain/entities/income_entity.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late AppDatabase database;

  setUp(() {
    database = AppDatabase.forTesting(NativeDatabase.memory());
  });

  tearDown(() async {
    await database.close();
  });

  test('cuentas y categorías quedan aisladas por bóveda', () async {
    final accountA = AccountLocalDataSourceImpl(
      database: database,
      vaultId: 'vault-a',
    );
    final accountB = AccountLocalDataSourceImpl(
      database: database,
      vaultId: 'vault-b',
    );
    final categoryA = CategoryLocalDataSourceImpl(
      database: database,
      vaultId: 'vault-a',
    );
    final categoryB = CategoryLocalDataSourceImpl(
      database: database,
      vaultId: 'vault-b',
    );

    await accountA.saveAccount(_account('a', 'Cuenta A', 'vault-a'));
    await accountB.saveAccount(_account('b', 'Cuenta B', 'vault-b'));
    await categoryA.saveCategory(_category('a', 'Comida A', 'vault-a'));
    await categoryB.saveCategory(_category('b', 'Comida B', 'vault-b'));

    final accountsA = await accountA.getAccounts();
    final accountsB = await accountB.getAccounts();
    final categoriesA = await categoryA.getCategories();
    final categoriesB = await categoryB.getCategories();

    expect(accountsA.map((e) => e.name), ['Cuenta A']);
    expect(accountsB.map((e) => e.name), ['Cuenta B']);
    expect(categoriesA.map((e) => e.name), ['Comida A']);
    expect(categoriesB.map((e) => e.name), ['Comida B']);
  });

  test('las transacciones y sus efectos quedan aislados por bóveda', () async {
    final accountA = AccountLocalDataSourceImpl(
      database: database,
      vaultId: 'vault-a',
    );
    final accountB = AccountLocalDataSourceImpl(
      database: database,
      vaultId: 'vault-b',
    );
    final categoryA = CategoryLocalDataSourceImpl(
      database: database,
      vaultId: 'vault-a',
    );
    final categoryB = CategoryLocalDataSourceImpl(
      database: database,
      vaultId: 'vault-b',
    );

    await accountA.saveAccount(_account('a', 'Cuenta A', 'vault-a', 1000));
    await accountB.saveAccount(_account('b', 'Cuenta B', 'vault-b', 500));
    await categoryA.saveCategory(_category('a', 'Salario A', 'vault-a'));
    await categoryB.saveCategory(_category('b', 'Salario B', 'vault-b'));

    final transactionA = TransactionLocalDataSourceImpl(
      database: database,
      vaultId: 'vault-a',
    );
    final transactionB = TransactionLocalDataSourceImpl(
      database: database,
      vaultId: 'vault-b',
    );

    await transactionA.saveTransaction(
      IncomeEntity(
        id: '',
        remoteId: '',
        amount: 100,
        note: 'ingreso A',
        date: DateTime(2026, 1, 2),
        isPrivate: false,
        ownerId: 'user-a',
        vaultId: 'vault-a',
        accountId: 'account-a',
        categoryId: 'category-a',
      ),
    );
    await transactionB.saveTransaction(
      IncomeEntity(
        id: '',
        remoteId: '',
        amount: 50,
        note: 'ingreso B',
        date: DateTime(2026, 1, 3),
        isPrivate: false,
        ownerId: 'user-b',
        vaultId: 'vault-b',
        accountId: 'account-b',
        categoryId: 'category-b',
      ),
    );

    final transactionsA = await transactionA.getTransactions();
    final transactionsB = await transactionB.getTransactions();
    final accountsA = await accountA.getAccounts();
    final accountsB = await accountB.getAccounts();
    final categoriesA = await categoryA.getCategories();
    final categoriesB = await categoryB.getCategories();

    expect(transactionsA.map((e) => e.note), ['ingreso A']);
    expect(transactionsB.map((e) => e.note), ['ingreso B']);
    expect(accountsA.single.balance, 1100);
    expect(accountsB.single.balance, 550);
    expect(categoriesA.single.currentAmount, 100);
    expect(categoriesB.single.currentAmount, 50);
  });
}

AccountEntity _account(
  String id,
  String name,
  String vaultId, [
  double balance = 0,
]) {
  return AccountEntity(
    id: '',
    remoteId: 'account-$id',
    name: name,
    icon: Icons.account_balance,
    color: const Color(0xFF3B82F6),
    type: AccountType.bank,
    balance: balance,
    isPrivate: false,
    ownerId: 'user-$id',
    vaultId: vaultId,
  );
}

CategoryEntity _category(String id, String name, String vaultId) {
  return CategoryEntity(
    id: '',
    remoteId: 'category-$id',
    name: name,
    icon: Icons.attach_money,
    color: const Color(0xFF10B981),
    type: CategoryType.income,
    currentAmount: 0,
    targetAmount: 0,
    ownerId: 'user-$id',
    vaultId: vaultId,
  );
}
