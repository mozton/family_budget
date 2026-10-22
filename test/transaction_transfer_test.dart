import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:family_budget/core/database/app_database.dart';
import 'package:family_budget/features/finance/transactions/data/datasources/transaction_local_datasource_impl.dart';
import 'package:family_budget/features/finance/transactions/domain/entities/expense_entity.dart';
import 'package:family_budget/features/finance/transactions/domain/entities/income_entity.dart';
import 'package:family_budget/features/finance/transactions/domain/entities/transfer_entity.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late AppDatabase database;
  late TransactionLocalDataSourceImpl dataSource;

  setUp(() {
    database = AppDatabase.forTesting(NativeDatabase.memory());
    dataSource = TransactionLocalDataSourceImpl(database: database);
  });

  tearDown(() async {
    await database.close();
  });

  Future<int> createAccount(String name, double balance) {
    return database
        .into(database.accounts)
        .insert(
          AccountsCompanion.insert(
            name: name,
            iconCodePoint: 0xe000,
            colorValue: 0xFF000000,
            type: 1,
            date: DateTime(2026, 1, 1),
            ownerId: 'test',
            balance: Value(balance),
          ),
        );
  }

  Future<int> createCategory(String name, double currentAmount) {
    return database
        .into(database.categories)
        .insert(
          CategoriesCompanion.insert(
            name: name,
            iconCodePoint: 0xe000,
            colorValue: 0xFF000000,
            type: 1,
            date: DateTime(2026, 1, 1),
            ownerId: 'test',
            currentAmount: Value(currentAmount),
          ),
        );
  }

  Future<double> balanceOf(int accountId) async {
    final account = await (database.select(
      database.accounts,
    )..where((a) => a.id.equals(accountId))).getSingle();
    return account.balance;
  }

  Future<double> categoryAmountOf(int categoryId) async {
    final category = await (database.select(
      database.categories,
    )..where((c) => c.id.equals(categoryId))).getSingle();
    return category.currentAmount;
  }

  test('transferencia: aplica y al eliminarla revierte los saldos', () async {
    final fromId = await createAccount('Origen', 1000);
    final toId = await createAccount('Destino', 200);

    final transfer = TransferEntity(
      id: '',
      remoteId: '',
      amount: 300,
      note: 'prueba',
      date: DateTime(2026, 1, 2),
      isPrivate: false,
      ownerId: 'test',
      fromAccountId: fromId.toString(),
      toAccountId: toId.toString(),
    );

    await dataSource.saveTransaction(transfer);

    expect(await balanceOf(fromId), 700);
    expect(await balanceOf(toId), 500);

    final saved = await dataSource.getTransactions();
    expect(saved, hasLength(1));

    await dataSource.deleteTransaction(saved.single.id);

    expect(await balanceOf(fromId), 1000);
    expect(await balanceOf(toId), 200);
    expect(await dataSource.getTransactions(), isEmpty);
  });

  test(
    'transferencia: editar revierte la anterior y aplica la nueva',
    () async {
      final fromId = await createAccount('Origen', 1000);
      final toId = await createAccount('Destino', 0);

      await dataSource.saveTransaction(
        TransferEntity(
          id: '',
          remoteId: 'transfer-1',
          amount: 400,
          note: 'inicial',
          date: DateTime(2026, 1, 2),
          isPrivate: false,
          ownerId: 'test',
          fromAccountId: fromId.toString(),
          toAccountId: toId.toString(),
        ),
      );

      expect(await balanceOf(fromId), 600);
      expect(await balanceOf(toId), 400);

      final saved =
          (await dataSource.getTransactions()).single as TransferEntity;
      await dataSource.updateTransaction(
        saved.copyWith(amount: 150, note: 'editada'),
      );

      expect(await balanceOf(fromId), 850);
      expect(await balanceOf(toId), 150);
      expect((await dataSource.getTransactions()).single.amount, 150);
    },
  );

  test('transferencia sin saldo suficiente no modifica nada', () async {
    final fromId = await createAccount('Origen', 100);
    final toId = await createAccount('Destino', 0);

    await expectLater(
      dataSource.saveTransaction(
        TransferEntity(
          id: '',
          remoteId: '',
          amount: 500,
          note: 'sin fondos',
          date: DateTime(2026, 1, 2),
          isPrivate: false,
          ownerId: 'test',
          fromAccountId: fromId.toString(),
          toAccountId: toId.toString(),
        ),
      ),
      throwsA(isA<Exception>()),
    );

    expect(await balanceOf(fromId), 100);
    expect(await balanceOf(toId), 0);
    expect(await dataSource.getTransactions(), isEmpty);
  });

  test('gasto e ingreso actualizan cuenta y categoría', () async {
    final accountId = await createAccount('Cuenta', 1000);
    final expenseCategoryId = await createCategory('Comida', 0);
    final incomeCategoryId = await createCategory('Salario', 0);

    await dataSource.saveTransaction(
      ExpenseEntity(
        id: '',
        remoteId: '',
        amount: 250,
        note: 'súper',
        date: DateTime(2026, 1, 2),
        isPrivate: false,
        ownerId: 'test',
        accountId: accountId.toString(),
        categoryId: expenseCategoryId.toString(),
      ),
    );

    expect(await balanceOf(accountId), 750);
    expect(await categoryAmountOf(expenseCategoryId), 250);

    await dataSource.saveTransaction(
      IncomeEntity(
        id: '',
        remoteId: '',
        amount: 100,
        note: 'extra',
        date: DateTime(2026, 1, 3),
        isPrivate: false,
        ownerId: 'test',
        accountId: accountId.toString(),
        categoryId: incomeCategoryId.toString(),
      ),
    );

    expect(await balanceOf(accountId), 850);
    expect(await categoryAmountOf(incomeCategoryId), 100);

    // Borrar el gasto lo revierte.
    final expense = (await dataSource.getTransactions())
        .whereType<ExpenseEntity>()
        .single;
    await dataSource.deleteTransaction(expense.id);

    expect(await balanceOf(accountId), 1100);
    expect(await categoryAmountOf(expenseCategoryId), 0);
  });
}
