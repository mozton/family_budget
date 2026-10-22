import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:family_budget/core/database/app_database.dart';
import 'package:family_budget/features/finance/transactions/data/datasources/transaction_local_datasource_impl.dart';
import 'package:family_budget/features/finance/transactions/domain/entities/expense_entity.dart';
import 'package:family_budget/features/finance/transactions/domain/entities/income_entity.dart';
import 'package:family_budget/features/finance/transactions/domain/entities/transfer_entity.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test(
    'una base v1 sin transactions migra y permite ingresos, gastos y transferencias',
    () async {
      final native = NativeDatabase.memory(
        setup: (db) {
          // Esquema equivalente al que tenían las instalaciones antiguas:
          // solo accounts y categories, sin transactions.
          db.execute('''
            CREATE TABLE accounts (
              id INTEGER NOT NULL PRIMARY KEY AUTOINCREMENT,
              remote_id TEXT NULL UNIQUE,
              name TEXT NOT NULL,
              icon_code_point INTEGER NOT NULL,
              color_value INTEGER NOT NULL,
              type INTEGER NOT NULL,
              balance REAL NOT NULL DEFAULT 0.0,
              is_private INTEGER NOT NULL DEFAULT 0
                CHECK (is_private IN (0, 1)),
              date INTEGER NOT NULL,
              owner_id TEXT NOT NULL,
              vault_id TEXT NOT NULL DEFAULT ''
            )
          ''');
          db.execute('''
            CREATE TABLE categories (
              id INTEGER NOT NULL PRIMARY KEY AUTOINCREMENT,
              remote_id TEXT NULL UNIQUE,
              name TEXT NOT NULL,
              icon_code_point INTEGER NOT NULL,
              color_value INTEGER NOT NULL,
              type INTEGER NOT NULL,
              current_amount REAL NOT NULL DEFAULT 0.0,
              target_amount REAL NOT NULL DEFAULT 0.0,
              date INTEGER NOT NULL,
              is_private INTEGER NOT NULL DEFAULT 0
                CHECK (is_private IN (0, 1)),
              owner_id TEXT NOT NULL,
              vault_id TEXT NOT NULL DEFAULT ''
            )
          ''');
          db.execute('PRAGMA user_version = 1');
        },
      );

      final database = AppDatabase.forTesting(native);
      addTearDown(database.close);

      final table = await database
          .customSelect(
            "SELECT name FROM sqlite_master "
            "WHERE type = 'table' AND name = 'transactions'",
          )
          .get();
      expect(
        table,
        hasLength(1),
        reason: 'La migración debe crear transactions',
      );

      final accountId = await database
          .into(database.accounts)
          .insert(
            AccountsCompanion.insert(
              name: 'Cuenta',
              iconCodePoint: 0xe000,
              colorValue: 0xFF000000,
              type: 1,
              date: DateTime(2026, 1, 1),
              ownerId: 'test',
              balance: const Value(1000),
            ),
          );
      final categoryId = await database
          .into(database.categories)
          .insert(
            CategoriesCompanion.insert(
              name: 'Salario',
              iconCodePoint: 0xe000,
              colorValue: 0xFF000000,
              type: 0,
              date: DateTime(2026, 1, 1),
              ownerId: 'test',
            ),
          );

      final dataSource = TransactionLocalDataSourceImpl(database: database);
      await dataSource.saveTransaction(
        IncomeEntity(
          id: '',
          remoteId: '',
          amount: 500,
          note: 'salario',
          date: DateTime(2026, 1, 2),
          isPrivate: false,
          ownerId: 'test',
          accountId: accountId.toString(),
          categoryId: categoryId.toString(),
        ),
      );

      final account = await (database.select(
        database.accounts,
      )..where((a) => a.id.equals(accountId))).getSingle();
      final category = await (database.select(
        database.categories,
      )..where((c) => c.id.equals(categoryId))).getSingle();

      expect(account.balance, 1500);
      expect(category.currentAmount, 500);

      // Gasto: resta saldo y suma al gastado de su categoría.
      final expenseCategoryId = await database
          .into(database.categories)
          .insert(
            CategoriesCompanion.insert(
              name: 'Comida',
              iconCodePoint: 0xe000,
              colorValue: 0xFF000000,
              type: 1,
              date: DateTime(2026, 1, 1),
              ownerId: 'test',
            ),
          );
      await dataSource.saveTransaction(
        ExpenseEntity(
          id: '',
          remoteId: '',
          amount: 200,
          note: 'súper',
          date: DateTime(2026, 1, 3),
          isPrivate: false,
          ownerId: 'test',
          accountId: accountId.toString(),
          categoryId: expenseCategoryId.toString(),
        ),
      );

      // Transferencia: mueve saldo entre cuentas.
      final destinationId = await database
          .into(database.accounts)
          .insert(
            AccountsCompanion.insert(
              name: 'Destino',
              iconCodePoint: 0xe000,
              colorValue: 0xFF000000,
              type: 1,
              date: DateTime(2026, 1, 1),
              ownerId: 'test',
            ),
          );
      await dataSource.saveTransaction(
        TransferEntity(
          id: '',
          remoteId: '',
          amount: 300,
          note: 'ahorro',
          date: DateTime(2026, 1, 4),
          isPrivate: false,
          ownerId: 'test',
          fromAccountId: accountId.toString(),
          toAccountId: destinationId.toString(),
        ),
      );

      final updatedAccount = await (database.select(
        database.accounts,
      )..where((a) => a.id.equals(accountId))).getSingle();
      final destination = await (database.select(
        database.accounts,
      )..where((a) => a.id.equals(destinationId))).getSingle();
      final expenseCategory = await (database.select(
        database.categories,
      )..where((c) => c.id.equals(expenseCategoryId))).getSingle();

      expect(updatedAccount.balance, 1000); // 1500 - 200 - 300
      expect(destination.balance, 300);
      expect(expenseCategory.currentAmount, 200);
      expect(await dataSource.getTransactions(), hasLength(3));
    },
  );
}
