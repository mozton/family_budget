import 'package:family_budget/features/finance/accounts/domain/entities/account_entity.dart';
import 'package:family_budget/features/finance/accounts/domain/repositories/account_repository.dart';
import 'package:family_budget/features/finance/accounts/domain/usecases/delete_account.dart';
import 'package:family_budget/features/finance/accounts/domain/usecases/get_accounts.dart';
import 'package:family_budget/features/finance/accounts/domain/usecases/save_account.dart';
import 'package:family_budget/features/finance/accounts/domain/usecases/update_account.dart';
import 'package:family_budget/features/finance/accounts/presentation/bloc/account_bloc.dart';
import 'package:family_budget/features/finance/accounts/presentation/bloc/account_event.dart';
import 'package:family_budget/features/finance/categories/domain/entities/category_entity.dart';
import 'package:family_budget/features/finance/categories/domain/repositories/category_reposiroty.dart';
import 'package:family_budget/features/finance/categories/domain/usercases/delete_category.dart';
import 'package:family_budget/features/finance/categories/domain/usercases/get_category.dart';
import 'package:family_budget/features/finance/categories/domain/usercases/save_category.dart';
import 'package:family_budget/features/finance/categories/domain/usercases/update_category.dart';
import 'package:family_budget/features/finance/categories/presentation/bloc/category_bloc.dart';
import 'package:family_budget/features/finance/categories/presentation/bloc/category_event.dart';
import 'package:family_budget/features/finance/categories/presentation/bloc/category_state.dart';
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
import 'package:family_budget/features/finance/transactions/presentation/screens/movements_view.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';

const _account = AccountEntity(
  id: 'acc-1',
  remoteId: 'acc-1',
  name: 'Banco',
  icon: IconData(0xe000),
  color: Color(0xFF000000),
  type: AccountType.bank,
  balance: 1000,
  isPrivate: false,
  ownerId: 'uid-1',
);

CategoryEntity _category(String id, String name, double target) => CategoryEntity(
  id: id,
  remoteId: id,
  name: name,
  icon: const IconData(0xe000),
  color: const Color(0xFF9333EA),
  type: CategoryType.expense,
  currentAmount: 0,
  targetAmount: target,
  ownerId: 'uid-1',
);

ExpenseEntity _expense(
  String id,
  String categoryId,
  double amount,
  DateTime date,
) => ExpenseEntity(
  id: '',
  remoteId: id,
  amount: amount,
  note: '',
  date: date,
  isPrivate: false,
  ownerId: 'uid-1',
  accountId: 'acc-1',
  categoryId: categoryId,
);

void main() {
  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  testWidgets('Movimientos filtra por categoría y por fecha', (tester) async {
    // Ventana alta y ancha: la fuente de pruebas (Ahem) es más ancha que la
    // real y en el tamaño por defecto (800×600) las filas desbordarían.
    tester.view.physicalSize = const Size(2400, 2400);
    tester.view.devicePixelRatio = 2.0;
    addTearDown(tester.view.reset);

    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day, 10);
    final yesterday = today.subtract(const Duration(days: 1));

    final transactions = _TransactionRepository([
      _expense('t1', 'cat-food', 100, today),
      _expense('t2', 'cat-trans', 50, yesterday),
    ]);
    final accounts = _AccountRepository([_account]);
    final categories = _CategoryRepository([
      _category('cat-food', 'Comida', 500),
      _category('cat-trans', 'Transporte', 300),
    ]);

    final transactionBloc = TransactionBloc(
      createIncome: CreateIncomeUseCase(transactions),
      createExpense: CreateExpenseUseCase(transactions),
      createTransfer: CreateTransferUseCase(transactions),
      getTransactions: GetTransactionsUseCase(transactions),
      updateTransaction: UpdateTransactionUseCase(transactions),
      deleteTransaction: DeleteTransactionUseCase(transactions),
    )..add(const LoadTransactionsEvent());
    final accountBloc = AccountBloc(
      getAccountsUseCase: GetAccountsUseCase(accounts),
      saveAccountUseCase: SaveAccountUseCase(accounts),
      updateAccountUseCase: UpdateAccountUseCase(accounts),
      deleteAccountUseCase: DeleteAccountUseCase(accounts),
    )..add(LoadAccountsEvent());
    final categoryBloc = CategoryBloc(
      CategoryState(),
      SaveCategory(categories),
      GetCategories(categories),
      DeleteCategory(categories),
      UpdateCategory(categories),
    )..add(LoadCategoriesEvent());
    addTearDown(transactionBloc.close);
    addTearDown(accountBloc.close);
    addTearDown(categoryBloc.close);

    await tester.pumpWidget(
      MultiBlocProvider(
        providers: [
          BlocProvider.value(value: transactionBloc),
          BlocProvider.value(value: accountBloc),
          BlocProvider.value(value: categoryBloc),
        ],
        child: const MaterialApp(home: MovementsView()),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    // Sin filtros se ven los dos movimientos (el título de cada uno es su
    // categoría).
    expect(find.text('Comida'), findsOneWidget);
    expect(find.text('Transporte'), findsOneWidget);

    // Filtrar por categoría «Comida».
    await tester.tap(find.text('Categoría'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Comida').last);
    await tester.pumpAndSettle();

    expect(find.text('Comida'), findsWidgets);
    expect(find.text('Transporte'), findsNothing);

    // Quitar filtros y filtrar por fecha «Hoy».
    await tester.tap(find.text('Limpiar filtros'));
    await tester.pumpAndSettle();
    expect(find.text('Transporte'), findsOneWidget);

    await tester.tap(find.text('Fecha'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Hoy').last);
    await tester.pumpAndSettle();

    expect(find.text('Comida'), findsOneWidget);
    expect(find.text('Transporte'), findsNothing);
  });
}

class _AccountRepository implements AccountRepository {
  final List<AccountEntity> accounts;
  _AccountRepository(this.accounts);

  @override
  Future<void> deleteAccount(String id) async =>
      accounts.removeWhere((a) => a.id == id || a.remoteId == id);

  @override
  Future<List<AccountEntity>> getAccounts() async => List.of(accounts);

  @override
  Future<void> saveAccount(AccountEntity account) async => accounts.add(account);

  @override
  Future<void> updateAccount(AccountEntity account) async {}
}

class _CategoryRepository implements CategoryRepository {
  final List<CategoryEntity> categories;
  _CategoryRepository(this.categories);

  @override
  Future<void> deleteCategory(String id) async =>
      categories.removeWhere((c) => c.id == id || c.remoteId == id);

  @override
  Future<List<CategoryEntity>> getCategories() async => List.of(categories);

  @override
  Future<void> saveCategory(CategoryEntity category) async =>
      categories.add(category);

  @override
  Future<CategoryEntity> updateCategory(CategoryEntity category) async =>
      category;
}

class _TransactionRepository implements TransactionRepository {
  final List<TransactionEntity> transactions;
  _TransactionRepository(this.transactions);

  @override
  Future<void> delete(String transactionId) async => transactions.removeWhere(
    (t) => t.id == transactionId || t.remoteId == transactionId,
  );

  @override
  Future<List<TransactionEntity>> getAll() async => List.of(transactions);

  @override
  Future<TransactionEntity> getById(String transactionId) async =>
      transactions.firstWhere(
        (t) => t.id == transactionId || t.remoteId == transactionId,
      );

  @override
  Future<void> save(TransactionEntity transaction) async =>
      transactions.add(transaction);

  @override
  Future<void> update(TransactionEntity transaction) async {}
}
