import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:family_budget/core/database/app_database.dart';
import 'package:family_budget/features/finance/accounts/domain/entities/account_entity.dart';
import 'package:family_budget/features/finance/categories/domain/entities/category_entity.dart';
import 'package:family_budget/features/finance/transactions/data/datasources/transaction_local_datasource_impl.dart';
import 'package:family_budget/features/finance/transactions/data/repositories/transaction_repository_impl.dart';
import 'package:family_budget/features/finance/transactions/domain/usecases/create_expense.dart';
import 'package:family_budget/features/finance/transactions/domain/usecases/create_income.dart';
import 'package:family_budget/features/finance/transactions/domain/usecases/create_transfer.dart';
import 'package:family_budget/features/finance/transactions/domain/usecases/delete_transaction.dart';
import 'package:family_budget/features/finance/transactions/domain/usecases/get_transactions.dart';
import 'package:family_budget/features/finance/transactions/domain/usecases/update_transaction.dart';
import 'package:family_budget/features/finance/transactions/presentation/bloc/transaction_bloc.dart';
import 'package:family_budget/features/finance/transactions/presentation/bloc/transaction_event.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late AppDatabase database;
  late TransactionBloc bloc;
  late int accountId;
  late int destinationId;
  late int incomeCategoryId;
  late int expenseCategoryId;

  setUp(() async {
    database = AppDatabase.forTesting(NativeDatabase.memory());
    final dataSource = TransactionLocalDataSourceImpl(database: database);
    final repository = TransactionRepositoryImpl(localDataSource: dataSource);

    bloc = TransactionBloc(
      createIncome: CreateIncomeUseCase(repository),
      createExpense: CreateExpenseUseCase(repository),
      createTransfer: CreateTransferUseCase(repository),
      getTransactions: GetTransactionsUseCase(repository),
      updateTransaction: UpdateTransactionUseCase(repository),
      deleteTransaction: DeleteTransactionUseCase(repository),
    );

    accountId = await database
        .into(database.accounts)
        .insert(
          AccountsCompanion.insert(
            remoteId: const Value('account-1'),
            name: 'Cuenta principal',
            iconCodePoint: 0xe000,
            colorValue: 0xFF000000,
            type: 1,
            date: DateTime(2026, 1, 1),
            ownerId: 'test',
            balance: const Value(1000),
          ),
        );
    destinationId = await database
        .into(database.accounts)
        .insert(
          AccountsCompanion.insert(
            remoteId: const Value('account-2'),
            name: 'Ahorros',
            iconCodePoint: 0xe000,
            colorValue: 0xFF000000,
            type: 1,
            date: DateTime(2026, 1, 1),
            ownerId: 'test',
          ),
        );
    incomeCategoryId = await database
        .into(database.categories)
        .insert(
          CategoriesCompanion.insert(
            remoteId: const Value('category-1'),
            name: 'Salario',
            iconCodePoint: 0xe000,
            colorValue: 0xFF000000,
            type: 0,
            date: DateTime(2026, 1, 1),
            ownerId: 'test',
          ),
        );
    expenseCategoryId = await database
        .into(database.categories)
        .insert(
          CategoriesCompanion.insert(
            remoteId: const Value('category-2'),
            name: 'Comida',
            iconCodePoint: 0xe000,
            colorValue: 0xFF000000,
            type: 1,
            date: DateTime(2026, 1, 1),
            ownerId: 'test',
          ),
        );

    // Deja el BLoC listo para recibir los eventos de creación.
    final loaded = bloc.stream.firstWhere((state) => !state.isLoading);
    bloc.add(const LoadTransactionsEvent());
    await loaded;
  });

  tearDown(() async {
    await bloc.close();
    await database.close();
  });

  AccountEntity account(int id, String name) {
    return AccountEntity(
      id: id.toString(),
      remoteId: 'account-$id',
      name: name,
      icon: Icons.account_balance,
      color: const Color(0xFF3B82F6),
      type: AccountType.bank,
      balance: 0,
      isPrivate: false,
      ownerId: 'test',
    );
  }

  CategoryEntity category(int id, String name, CategoryType type) {
    return CategoryEntity(
      id: id.toString(),
      remoteId: 'category-$id',
      name: name,
      icon: Icons.category,
      color: const Color(0xFF9333EA),
      type: type,
      currentAmount: 0,
      targetAmount: 0,
      ownerId: 'test',
    );
  }

  Future<double> balanceOf(int id) async {
    final row = await (database.select(
      database.accounts,
    )..where((a) => a.id.equals(id))).getSingle();
    return row.balance;
  }

  Future<double> categoryAmountOf(int id) async {
    final row = await (database.select(
      database.categories,
    )..where((c) => c.id.equals(id))).getSingle();
    return row.currentAmount;
  }

  test('flujo completo: ingreso, gasto y transferencia', () async {
    final incomeCreated = bloc.stream.firstWhere(
      (state) => state.transactions.length == 1 && !state.isLoading,
    );
    bloc.add(
      AddIncomeEvent(
        amount: 500,
        note: 'salario',
        date: DateTime(2026, 1, 2),
        isPrivate: false,
        icon: Icons.attach_money,
        color: Colors.green,
        category: category(incomeCategoryId, 'Salario', CategoryType.income),
        account: account(accountId, 'Cuenta principal'),
        vaultId: 0,
      ),
    );
    await incomeCreated;

    expect(await balanceOf(accountId), 1500);
    expect(await categoryAmountOf(incomeCategoryId), 500);

    final expenseCreated = bloc.stream.firstWhere(
      (state) => state.transactions.length == 2 && !state.isLoading,
    );
    bloc.add(
      AddExpenseEvent(
        amount: 200,
        note: 'súper',
        date: DateTime(2026, 1, 3),
        isPrivate: false,
        icon: Icons.shopping_cart,
        color: Colors.red,
        category: category(expenseCategoryId, 'Comida', CategoryType.expense),
        account: account(accountId, 'Cuenta principal'),
        vaultId: 0,
      ),
    );
    await expenseCreated;

    expect(await balanceOf(accountId), 1300);
    expect(await categoryAmountOf(expenseCategoryId), 200);

    final transferCreated = bloc.stream.firstWhere(
      (state) => state.transactions.length == 3 && !state.isLoading,
    );
    bloc.add(
      AddTransferEvent(
        amount: 300,
        note: 'ahorro',
        date: DateTime(2026, 1, 4),
        isPrivate: false,
        icon: Icons.swap_horiz,
        color: Colors.blue,
        sourceAccount: account(accountId, 'Cuenta principal'),
        destinationAccount: account(destinationId, 'Ahorros'),
        vaultId: 0,
      ),
    );
    await transferCreated;

    expect(await balanceOf(accountId), 1000);
    expect(await balanceOf(destinationId), 300);
    expect(bloc.state.transactions, hasLength(3));
  });
}
