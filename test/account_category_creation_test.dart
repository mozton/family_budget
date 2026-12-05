import 'package:drift/native.dart';
import 'package:family_budget/core/database/app_database.dart';
import 'package:family_budget/core/utils/amount_parser.dart';
import 'package:family_budget/features/finance/accounts/data/datasources/account_local_datasource_impl.dart';
import 'package:family_budget/features/finance/accounts/domain/entities/account_entity.dart';
import 'package:family_budget/features/finance/categories/data/datasources/category_local_datasource_impl.dart';
import 'package:family_budget/features/finance/categories/domain/entities/category_entity.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('parseAmount', () {
    test('interpreta montos con separadores de miles y decimales', () {
      expect(parseAmount('5,000.00'), 5000);
      expect(parseAmount('5.000,00'), 5000);
      expect(parseAmount(r'$ 1,250.50'), 1250.5);
      expect(parseAmount('5,50'), 5.5);
      expect(parseAmount('-500'), -500);
      expect(parseAmount(''), 0);
      expect(parseAmount('abc'), 0);
    });
  });

  group('creación local de cuentas y categorías', () {
    late AppDatabase database;
    late AccountLocalDataSourceImpl accountDataSource;
    late CategoryLocalDataSourceImpl categoryDataSource;

    setUp(() {
      database = AppDatabase.forTesting(NativeDatabase.memory());
      accountDataSource = AccountLocalDataSourceImpl(
        database: database,
        vaultId: 'vault_12345',
      );
      categoryDataSource = CategoryLocalDataSourceImpl(
        database: database,
        vaultId: 'vault_12345',
      );
    });

    tearDown(() async {
      await database.close();
    });

    test('guarda y lee una cuenta con su vaultId', () async {
      final account = AccountEntity(
        id: '',
        remoteId: 'account-1',
        name: 'Banco Principal',
        icon: Icons.account_balance,
        color: const Color(0xFF3B82F6),
        type: AccountType.bank,
        balance: 1500.50,
        isPrivate: false,
        ownerId: 'test',
        vaultId: 'vault_12345',
      );

      await accountDataSource.saveAccount(account);

      final accounts = await accountDataSource.getAccounts();
      expect(accounts, hasLength(1));
      expect(accounts.single.name, 'Banco Principal');
      expect(accounts.single.balance, 1500.50);
      expect(accounts.single.vaultId, 'vault_12345');
      expect(accounts.single.remoteId, 'account-1');

      await accountDataSource.deleteAccount('account-1');
      expect(await accountDataSource.getAccounts(), isEmpty);
    });

    test('guarda y lee una categoría con presupuesto', () async {
      final category = CategoryEntity(
        id: '',
        remoteId: 'category-1',
        name: 'Comida',
        icon: Icons.restaurant,
        color: const Color(0xFFEF4444),
        type: CategoryType.expense,
        currentAmount: 0,
        targetAmount: 5000,
        ownerId: 'test',
        vaultId: 'vault_12345',
      );

      await categoryDataSource.saveCategory(category);

      final categories = await categoryDataSource.getCategories();
      expect(categories, hasLength(1));
      expect(categories.single.name, 'Comida');
      expect(categories.single.targetAmount, 5000);
      expect(categories.single.vaultId, 'vault_12345');
      expect(categories.single.remoteId, 'category-1');

      await categoryDataSource.deleteCategory('category-1');
      expect(await categoryDataSource.getCategories(), isEmpty);
    });
  });
}
