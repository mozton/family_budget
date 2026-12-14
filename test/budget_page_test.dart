import 'package:family_budget/features/finance/accounts/domain/entities/account_entity.dart';
import 'package:family_budget/features/finance/accounts/domain/repositories/account_repository.dart';
import 'package:family_budget/features/finance/accounts/domain/usecases/delete_account.dart';
import 'package:family_budget/features/finance/accounts/domain/usecases/get_accounts.dart';
import 'package:family_budget/features/finance/accounts/domain/usecases/save_account.dart';
import 'package:family_budget/features/finance/accounts/domain/usecases/update_account.dart';
import 'package:family_budget/features/finance/accounts/presentation/bloc/account_bloc.dart';
import 'package:family_budget/features/finance/categories/domain/entities/category_entity.dart';
import 'package:family_budget/features/finance/currency/domain/entities/exchange_rate.dart';
import 'package:family_budget/features/finance/currency/domain/repositories/exchange_rate_repository.dart';
import 'package:family_budget/features/finance/categories/domain/repositories/category_reposiroty.dart';
import 'package:family_budget/features/finance/categories/domain/usercases/delete_category.dart';
import 'package:family_budget/features/finance/categories/domain/usercases/get_category.dart';
import 'package:family_budget/features/finance/categories/domain/usercases/save_category.dart';
import 'package:family_budget/features/finance/categories/domain/usercases/update_category.dart';
import 'package:family_budget/features/finance/categories/presentation/bloc/category_bloc.dart';
import 'package:family_budget/features/finance/categories/presentation/bloc/category_event.dart';
import 'package:family_budget/features/finance/categories/presentation/bloc/category_state.dart';
import 'package:family_budget/features/finance/categories/presentation/screens/budget_page.dart';
import 'package:family_budget/features/finance/transactions/domain/entities/expense_entity.dart';
import 'package:family_budget/features/finance/transactions/domain/entities/transaction_entity.dart';
import 'package:family_budget/features/finance/transactions/domain/repositories/transaction_repository.dart';
import 'package:family_budget/features/finance/transactions/domain/usecases/create_expense.dart';
import 'package:family_budget/features/finance/transactions/domain/usecases/create_income.dart';
import 'package:family_budget/features/finance/transactions/domain/usecases/create_transfer.dart';
import 'package:family_budget/features/finance/transactions/domain/usecases/delete_transaction.dart';
import 'package:family_budget/features/finance/transactions/domain/usecases/get_transactions.dart';
import 'package:family_budget/features/finance/transactions/domain/usecases/update_transaction.dart';
import 'package:family_budget/features/finance/transactions/presentation/bloc/transaction_bloc.dart';
import 'package:family_budget/features/finance/transactions/presentation/bloc/transaction_event.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';

void main() {
  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  testWidgets('Presupuesto usa gastos reales del mes', (tester) async {
    final category = CategoryEntity(
      id: '1',
      remoteId: 'category-1',
      name: 'Comida',
      icon: Icons.restaurant,
      color: const Color(0xFFEF4444),
      type: CategoryType.expense,
      currentAmount: 250,
      targetAmount: 1000,
      ownerId: 'uid-1',
      vaultId: 'vault-1',
    );
    final categoryRepository = _FakeCategoryRepository([category]);
    final transactionRepository = _FakeTransactionRepository([
      ExpenseEntity(
        id: '1',
        remoteId: 'tx-1',
        amount: 250,
        note: 'súper',
        date: DateTime.now(),
        isPrivate: false,
        ownerId: 'uid-1',
        vaultId: 'vault-1',
        accountId: 'account-1',
        categoryId: 'category-1',
      ),
    ]);

    final categoryBloc = CategoryBloc(
      CategoryState(),
      SaveCategory(categoryRepository),
      GetCategories(categoryRepository),
      DeleteCategory(categoryRepository),
      UpdateCategory(categoryRepository),
    )..add(LoadCategoriesEvent());
    final transactionBloc = TransactionBloc(
      createIncome: CreateIncomeUseCase(transactionRepository),
      createExpense: CreateExpenseUseCase(transactionRepository),
      createTransfer: CreateTransferUseCase(transactionRepository),
      getTransactions: GetTransactionsUseCase(transactionRepository),
      updateTransaction: UpdateTransactionUseCase(transactionRepository),
      deleteTransaction: DeleteTransactionUseCase(transactionRepository),
    )..add(const LoadTransactionsEvent());

    final accountRepository = _FakeAccountRepository();
    final accountBloc = AccountBloc(
      getAccountsUseCase: GetAccountsUseCase(accountRepository),
      saveAccountUseCase: SaveAccountUseCase(accountRepository),
      updateAccountUseCase: UpdateAccountUseCase(accountRepository),
      deleteAccountUseCase: DeleteAccountUseCase(accountRepository),
    );
    await tester.pumpWidget(
      RepositoryProvider<ExchangeRateRepository>.value(
        value: _FakeExchangeRateRepository(),
        child: MultiBlocProvider(
          providers: [
            BlocProvider(create: (_) => categoryBloc),
            BlocProvider(create: (_) => transactionBloc),
            BlocProvider(create: (_) => accountBloc),
          ],
          child: const MaterialApp(home: BudgetPage()),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.text('GASTADO DEL PRESUPUESTO'), findsOneWidget);
    expect(find.text('Límite: \$1,000'), findsOneWidget);
    expect(find.text('Comida'), findsOneWidget);
    expect(find.text('\$250'), findsWidgets);
    expect(tester.takeException(), isNull);

    // La barra refleja la fracción consumida (250/1000 = 0.25), no el 100 %:
    // `budgetPercent()` devuelve 0–100 y usarlo como widthFactor pintaba
    // cualquier consumo ≥ 1 % como barra llena.
    final bars = tester
        .widgetList<FractionallySizedBox>(find.byType(FractionallySizedBox))
        .toList();
    expect(bars, isNotEmpty);
    expect(
      bars.any((bar) => (bar.widthFactor ?? -1) == 0.25),
      isTrue,
      reason: 'la barra de Comida debe ir al 25 %',
    );
    expect(
      bars.every((bar) => (bar.widthFactor ?? 0) <= 1.0),
      isTrue,
      reason: 'ninguna barra puede pasar del 100 %',
    );
  });

  testWidgets('una categoría con presupuesto 0 no cuenta ni avisa',
      (tester) async {
    final conPresupuesto = CategoryEntity(
      id: '1',
      remoteId: 'category-1',
      name: 'Comida',
      icon: Icons.restaurant,
      color: const Color(0xFFEF4444),
      type: CategoryType.expense,
      currentAmount: 250,
      targetAmount: 1000,
      ownerId: 'uid-1',
      vaultId: 'vault-1',
    );
    final sinPresupuesto = CategoryEntity(
      id: '2',
      remoteId: 'category-2',
      name: 'Ocio',
      icon: Icons.sports_esports,
      color: const Color(0xFF22C55E),
      type: CategoryType.expense,
      currentAmount: 300,
      targetAmount: 0,
      ownerId: 'uid-1',
      vaultId: 'vault-1',
    );
    final categoryRepository = _FakeCategoryRepository([
      conPresupuesto,
      sinPresupuesto,
    ]);
    final transactionRepository = _FakeTransactionRepository([
      ExpenseEntity(
        id: '1',
        remoteId: 'tx-1',
        amount: 250,
        note: 'súper',
        date: DateTime.now(),
        isPrivate: false,
        ownerId: 'uid-1',
        vaultId: 'vault-1',
        accountId: 'account-1',
        categoryId: 'category-1',
      ),
      ExpenseEntity(
        id: '2',
        remoteId: 'tx-2',
        amount: 300,
        note: 'cine',
        date: DateTime.now(),
        isPrivate: false,
        ownerId: 'uid-1',
        vaultId: 'vault-1',
        accountId: 'account-1',
        categoryId: 'category-2',
      ),
    ]);

    final categoryBloc = CategoryBloc(
      CategoryState(),
      SaveCategory(categoryRepository),
      GetCategories(categoryRepository),
      DeleteCategory(categoryRepository),
      UpdateCategory(categoryRepository),
    )..add(LoadCategoriesEvent());
    final transactionBloc = TransactionBloc(
      createIncome: CreateIncomeUseCase(transactionRepository),
      createExpense: CreateExpenseUseCase(transactionRepository),
      createTransfer: CreateTransferUseCase(transactionRepository),
      getTransactions: GetTransactionsUseCase(transactionRepository),
      updateTransaction: UpdateTransactionUseCase(transactionRepository),
      deleteTransaction: DeleteTransactionUseCase(transactionRepository),
    )..add(const LoadTransactionsEvent());

    final accountRepository = _FakeAccountRepository();
    final accountBloc = AccountBloc(
      getAccountsUseCase: GetAccountsUseCase(accountRepository),
      saveAccountUseCase: SaveAccountUseCase(accountRepository),
      updateAccountUseCase: UpdateAccountUseCase(accountRepository),
      deleteAccountUseCase: DeleteAccountUseCase(accountRepository),
    );
    await tester.pumpWidget(
      RepositoryProvider<ExchangeRateRepository>.value(
        value: _FakeExchangeRateRepository(),
        child: MultiBlocProvider(
          providers: [
            BlocProvider(create: (_) => categoryBloc),
            BlocProvider(create: (_) => transactionBloc),
            BlocProvider(create: (_) => accountBloc),
          ],
          child: const MaterialApp(home: BudgetPage()),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    // El total del presupuesto es solo lo gastado en Comida (250), no 550.
    expect(find.text('GASTADO DEL PRESUPUESTO'), findsOneWidget);
    expect(find.text('Límite: \$1,000'), findsOneWidget);
    expect(find.text('\$250'), findsWidgets);
    expect(find.text('\$550'), findsNothing);

    // Ocio no está presupuestada: no sale como categoría del tablero ni
    // dispara el aviso de límite excedido.
    expect(find.text('Comida'), findsOneWidget);
    expect(find.text('Ocio'), findsNothing);
    expect(find.text('¡Límite excedido!'), findsNothing);
    expect(find.textContaining('sin presupuesto'), findsOneWidget);
  });
}

class _FakeCategoryRepository implements CategoryRepository {
  final List<CategoryEntity> categories;

  _FakeCategoryRepository(this.categories);

  @override
  Future<void> deleteCategory(String id) async {}

  @override
  Future<List<CategoryEntity>> getCategories() async => List.of(categories);

  @override
  Future<void> saveCategory(CategoryEntity category) async {}

  @override
  Future<CategoryEntity> updateCategory(CategoryEntity category) async {
    return category;
  }
}

class _FakeTransactionRepository implements TransactionRepository {
  final List<TransactionEntity> transactions;

  _FakeTransactionRepository(this.transactions);

  @override
  Future<void> delete(String transactionId) async {}

  @override
  Future<List<TransactionEntity>> getAll() async => List.of(transactions);

  @override
  Future<TransactionEntity> getById(String transactionId) {
    throw UnimplementedError();
  }

  @override
  Future<void> save(TransactionEntity transaction) async {}

  @override
  Future<void> update(TransactionEntity transaction) async {}
}


class _FakeAccountRepository implements AccountRepository {
  @override
  Future<List<AccountEntity>> getAccounts() async => const [];

  @override
  Future<void> saveAccount(AccountEntity account) async {}

  @override
  Future<void> updateAccount(AccountEntity account) async {}

  @override
  Future<void> deleteAccount(String id) async {}
}

class _FakeExchangeRateRepository implements ExchangeRateRepository {
  @override
  Future<ExchangeRate?> usdToDop({bool forceRefresh = false}) async =>
      ExchangeRate(rate: 60, date: DateTime(2026, 12, 14), source: 'manual');

  @override
  Future<void> setManualRate(double rate) async {}

  @override
  Future<void> clearManualRate() async {}
}
