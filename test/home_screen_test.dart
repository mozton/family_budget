import 'package:family_budget/core/settings/app_settings.dart';
import 'package:family_budget/features/finance/accounts/domain/entities/account_entity.dart';
import 'package:family_budget/features/finance/accounts/domain/repositories/account_repository.dart';
import 'package:family_budget/features/finance/accounts/domain/usecases/delete_account.dart';
import 'package:family_budget/features/finance/accounts/domain/usecases/get_accounts.dart';
import 'package:family_budget/features/finance/accounts/domain/usecases/save_account.dart';
import 'package:family_budget/features/finance/accounts/domain/usecases/update_account.dart';
import 'package:family_budget/features/finance/accounts/presentation/bloc/account_bloc.dart';
import 'package:family_budget/features/finance/accounts/presentation/bloc/account_event.dart';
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
import 'package:family_budget/features/finance/transactions/domain/entities/expense_entity.dart';
import 'package:family_budget/features/finance/transactions/domain/entities/income_entity.dart';
import 'package:family_budget/features/finance/transactions/domain/entities/transaction_entity.dart';
import 'package:family_budget/features/finance/transactions/domain/entities/transfer_entity.dart';
import 'package:family_budget/features/finance/transactions/domain/repositories/transaction_repository.dart';
import 'package:family_budget/features/finance/transactions/domain/usecases/create_expense.dart';
import 'package:family_budget/features/finance/transactions/domain/usecases/create_income.dart';
import 'package:family_budget/features/finance/transactions/domain/usecases/create_transfer.dart';
import 'package:family_budget/features/finance/transactions/domain/usecases/delete_transaction.dart';
import 'package:family_budget/features/finance/transactions/domain/usecases/get_transactions.dart';
import 'package:family_budget/features/finance/transactions/domain/usecases/update_transaction.dart';
import 'package:family_budget/features/finance/transactions/presentation/bloc/transaction_bloc.dart';
import 'package:family_budget/features/finance/transactions/presentation/bloc/transaction_event.dart';
import 'package:family_budget/features/finance/transactions/presentation/screens/home_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:google_fonts/google_fonts.dart';

void main() {
  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  testWidgets('Inicio muestra balance, gráficos e historial real', (
    tester,
  ) async {
    final harness = _HomeHarness();

    await tester.pumpWidget(harness.build());
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.text('Hola, familia'), findsOneWidget);
    expect(find.text('BALANCE TOTAL'), findsOneWidget);
    expect(find.text('Resumen del mes'), findsOneWidget);
    expect(find.text('gastado'), findsOneWidget);
    expect(tester.takeException(), isNull);

    await tester.drag(find.byType(ListView), const Offset(0, -450));
    await tester.pump();

    expect(find.text('Últimos 7 días'), findsOneWidget);
    expect(find.text('Ingresos vs. gastos'), findsOneWidget);
    expect(tester.takeException(), isNull);

    await tester.drag(find.byType(ListView), const Offset(0, -500));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    expect(find.text('Actividad reciente'), findsOneWidget);
    expect(find.text('Comida'), findsWidgets);
    expect(find.text('Hoy • súper'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Inicio se actualiza cuando cargan los BLoC', (tester) async {
    final harness = _HomeHarness(loadInitially: false);

    await tester.pumpWidget(harness.build());
    await tester.pump();
    expect(find.text('DOP 0.00'), findsWidgets);

    harness.accountBloc.add(LoadAccountsEvent());
    harness.categoryBloc.add(LoadCategoriesEvent());
    harness.transactionBloc.add(const LoadTransactionsEvent());
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.text('DOP 2,800.00'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Inicio no desborda en una pantalla pequeña', (tester) async {
    tester.view.physicalSize = const Size(1125, 2436);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final harness = _HomeHarness();

    await tester.pumpWidget(harness.build());
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(tester.takeException(), isNull);

    await tester.drag(find.byType(ListView), const Offset(0, -600));
    await tester.pump();
    expect(tester.takeException(), isNull);

    await tester.drag(find.byType(ListView), const Offset(0, -700));
    await tester.pump();
    expect(tester.takeException(), isNull);
  });

  testWidgets('el título del gráfico abre la configuración de periodo y tipo', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final harness = _HomeHarness();
    await tester.pumpWidget(harness.build());
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    // La tarjeta del gráfico está más abajo en la pantalla.
    await tester.drag(find.byType(ListView), const Offset(0, -450));
    await tester.pumpAndSettle();

    // Por ahora el gráfico es de 7 días con barras.
    expect(find.text('Últimos 7 días'), findsOneWidget);

    // El título es un botón: abre la hoja de configuración.
    await tester.tap(find.text('Últimos 7 días'));
    await tester.pumpAndSettle();
    expect(find.text('Configurar gráfico'), findsOneWidget);

    await tester.tap(find.text('Este mes'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Línea'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Listo'));
    await tester.pumpAndSettle();

    expect(find.text('Este mes'), findsOneWidget);
    expect(find.text('Últimos 7 días'), findsNothing);
    expect(AppSettings.instance.dashboardRange, 'month');
    expect(AppSettings.instance.dashboardChart, 'line');

    // Se guardó en el dispositivo.
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString('dashboard_range'), 'month');
    expect(prefs.getString('dashboard_chart'), 'line');

    // Se deja como estaba para no afectar a otras pruebas.
    await AppSettings.instance.setDashboardRange('week');
    await AppSettings.instance.setDashboardChart('bars');
    expect(tester.takeException(), isNull);
  });
}

class _HomeHarness {
  final bool loadInitially;
  late final AccountBloc accountBloc;
  late final CategoryBloc categoryBloc;
  late final TransactionBloc transactionBloc;

  _HomeHarness({this.loadInitially = true}) {
    final now = DateTime.now();
    final accounts = [
      _account('1', 'Cuenta principal', 2500),
      _account('2', 'Ahorros', 300),
    ];
    final categories = [
      _category('1', 'Comida', CategoryType.expense, 250, 1000),
      _category('2', 'Salario', CategoryType.income, 500, 0),
    ];
    final transactions = <TransactionEntity>[
      IncomeEntity(
        id: '1',
        remoteId: 'tx-1',
        amount: 500,
        note: 'salario',
        date: now,
        isPrivate: false,
        ownerId: 'test',
        accountId: '1',
        categoryId: '2',
      ),
      ExpenseEntity(
        id: '2',
        remoteId: 'tx-2',
        amount: 250,
        note: 'súper',
        date: now,
        isPrivate: false,
        ownerId: 'test',
        accountId: '1',
        categoryId: '1',
      ),
      TransferEntity(
        id: '3',
        remoteId: 'tx-3',
        amount: 100,
        note: 'ahorro',
        date: now,
        isPrivate: false,
        ownerId: 'test',
        fromAccountId: '1',
        toAccountId: '2',
      ),
    ];

    final accountRepository = _FakeAccountRepository(accounts);
    final categoryRepository = _FakeCategoryRepository(categories);
    final transactionRepository = _FakeTransactionRepository(transactions);

    accountBloc = AccountBloc(
      getAccountsUseCase: GetAccountsUseCase(accountRepository),
      saveAccountUseCase: SaveAccountUseCase(accountRepository),
      updateAccountUseCase: UpdateAccountUseCase(accountRepository),
      deleteAccountUseCase: DeleteAccountUseCase(accountRepository),
    );

    categoryBloc = CategoryBloc(
      CategoryState(),
      SaveCategory(categoryRepository),
      GetCategories(categoryRepository),
      DeleteCategory(categoryRepository),
      UpdateCategory(categoryRepository),
    );

    transactionBloc = TransactionBloc(
      createIncome: CreateIncomeUseCase(transactionRepository),
      createExpense: CreateExpenseUseCase(transactionRepository),
      createTransfer: CreateTransferUseCase(transactionRepository),
      getTransactions: GetTransactionsUseCase(transactionRepository),
      updateTransaction: UpdateTransactionUseCase(transactionRepository),
      deleteTransaction: DeleteTransactionUseCase(transactionRepository),
    );

    if (loadInitially) {
      accountBloc.add(LoadAccountsEvent());
      categoryBloc.add(LoadCategoriesEvent());
      transactionBloc.add(const LoadTransactionsEvent());
    }
  }

  Widget build() {
    return RepositoryProvider<ExchangeRateRepository>.value(
      value: _FakeExchangeRateRepository(),
      child: MultiBlocProvider(
        providers: [
          BlocProvider(create: (_) => accountBloc),
          BlocProvider(create: (_) => categoryBloc),
          BlocProvider(create: (_) => transactionBloc),
        ],
        child: const MaterialApp(home: HomeScreen()),
      ),
    );
  }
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

AccountEntity _account(String id, String name, double balance) {
  return AccountEntity(
    id: id,
    remoteId: 'account-$id',
    name: name,
    icon: Icons.account_balance,
    color: const Color(0xFF3B82F6),
    type: AccountType.bank,
    balance: balance,
    isPrivate: false,
    ownerId: 'test',
  );
}

CategoryEntity _category(
  String id,
  String name,
  CategoryType type,
  double currentAmount,
  double targetAmount,
) {
  return CategoryEntity(
    id: id,
    remoteId: 'category-$id',
    name: name,
    icon: type == CategoryType.expense
        ? Icons.shopping_cart
        : Icons.attach_money,
    color: type == CategoryType.expense
        ? const Color(0xFFEF4444)
        : const Color(0xFF10B981),
    type: type,
    currentAmount: currentAmount,
    targetAmount: targetAmount,
    ownerId: 'test',
  );
}

class _FakeAccountRepository implements AccountRepository {
  final List<AccountEntity> accounts;

  _FakeAccountRepository(this.accounts);

  @override
  Future<void> deleteAccount(String id) async {
    accounts.removeWhere((a) => a.id == id || a.remoteId == id);
  }

  @override
  Future<List<AccountEntity>> getAccounts() async => List.of(accounts);

  @override
  Future<void> saveAccount(AccountEntity account) async =>
      accounts.add(account);

  @override
  Future<void> updateAccount(AccountEntity account) async {}
}

class _FakeCategoryRepository implements CategoryRepository {
  final List<CategoryEntity> categories;

  _FakeCategoryRepository(this.categories);

  @override
  Future<void> deleteCategory(String id) async {
    categories.removeWhere((c) => c.id == id || c.remoteId == id);
  }

  @override
  Future<List<CategoryEntity>> getCategories() async => List.of(categories);

  @override
  Future<void> saveCategory(CategoryEntity category) async {
    categories.add(category);
  }

  @override
  Future<CategoryEntity> updateCategory(CategoryEntity category) async {
    return category;
  }
}

class _FakeTransactionRepository implements TransactionRepository {
  final List<TransactionEntity> transactions;

  _FakeTransactionRepository(this.transactions);

  @override
  Future<void> delete(String transactionId) async {
    transactions.removeWhere(
      (t) => t.id == transactionId || t.remoteId == transactionId,
    );
  }

  @override
  Future<List<TransactionEntity>> getAll() async => List.of(transactions);

  @override
  Future<TransactionEntity> getById(String transactionId) async {
    return transactions.firstWhere(
      (t) => t.id == transactionId || t.remoteId == transactionId,
    );
  }

  @override
  Future<void> save(TransactionEntity transaction) async {
    transactions.add(transaction);
  }

  @override
  Future<void> update(TransactionEntity transaction) async {}
}
