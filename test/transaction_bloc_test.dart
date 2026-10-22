import 'package:family_budget/features/finance/accounts/domain/entities/account_entity.dart';
import 'package:family_budget/features/finance/categories/domain/entities/category_entity.dart';
import 'package:family_budget/features/finance/transactions/domain/entities/expense_entity.dart';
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
import 'package:family_budget/features/finance/transactions/presentation/bloc/transaction_state.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late _FakeTransactionRepository repository;
  late TransactionBloc bloc;

  setUp(() {
    repository = _FakeTransactionRepository();
    bloc = TransactionBloc(
      createIncome: CreateIncomeUseCase(repository),
      createExpense: CreateExpenseUseCase(repository),
      createTransfer: CreateTransferUseCase(repository),
      getTransactions: GetTransactionsUseCase(repository),
      updateTransaction: UpdateTransactionUseCase(repository),
      deleteTransaction: DeleteTransactionUseCase(repository),
    );
  });

  tearDown(() async {
    await bloc.close();
  });

  test('crea un gasto con remoteId único y recarga la lista', () async {
    final saved = bloc.stream.firstWhere(
      (state) => state.transactions.length == 1,
    );

    bloc.add(
      AddExpenseEvent(
        amount: 250,
        note: 'súper',
        date: DateTime(2026, 1, 2),
        isPrivate: false,
        icon: Icons.shopping_cart,
        color: Colors.red,
        category: _category('Comida'),
        account: _account('Cuenta'),
        vaultId: 0,
      ),
    );

    final state = await saved;
    expect(state.transactions, hasLength(1));
    expect(state.transactions.single.remoteId, isNotEmpty);
    expect(state.lastMutation, TransactionMutation.created);
    expect(state.mutationCount, 1);
    expect(repository.transactions.single, isA<ExpenseEntity>());
  });

  test('elimina un movimiento y notifica la mutación', () async {
    repository.transactions.add(_transfer());
    final loaded = bloc.stream.firstWhere(
      (state) => state.transactions.length == 1,
    );
    bloc.add(const LoadTransactionsEvent());
    await loaded;

    final deleted = bloc.stream.firstWhere(
      (state) => state.transactions.isEmpty && !state.isLoading,
    );
    bloc.add(DeleteTransactionEvent(repository.transactions.single));
    final state = await deleted;

    expect(repository.transactions, isEmpty);
    expect(state.lastMutation, TransactionMutation.deleted);
    expect(state.mutationCount, 1);
  });

  test('actualiza una transferencia existente', () async {
    repository.transactions.add(_transfer());
    final loaded = bloc.stream.firstWhere(
      (state) => state.transactions.length == 1,
    );
    bloc.add(const LoadTransactionsEvent());
    final initialState = await loaded;

    final updatedTransfer = (initialState.transactions.single as TransferEntity)
        .copyWith(amount: 150);
    final updated = bloc.stream.firstWhere(
      (state) => state.transactions.single.amount == 150,
    );
    bloc.add(UpdateTransactionEvent(updatedTransfer));
    final state = await updated;

    expect(state.lastMutation, TransactionMutation.updated);
    expect(repository.transactions.single.amount, 150);
  });
}

AccountEntity _account(String name) {
  return AccountEntity(
    id: '1',
    remoteId: 'remote-1',
    name: name,
    icon: Icons.account_balance,
    color: const Color(0xFF3B82F6),
    type: AccountType.bank,
    balance: 1000,
    isPrivate: false,
    ownerId: 'test',
  );
}

CategoryEntity _category(String name) {
  return CategoryEntity(
    id: '1',
    remoteId: 'remote-cat-1',
    name: name,
    icon: Icons.shopping_cart,
    color: const Color(0xFFEF4444),
    type: CategoryType.expense,
    currentAmount: 0,
    targetAmount: 500,
    ownerId: 'test',
  );
}

TransferEntity _transfer() {
  return TransferEntity(
    id: '1',
    remoteId: 'transfer-1',
    amount: 300,
    note: 'Ahorro',
    date: DateTime(2026, 1, 15),
    isPrivate: false,
    ownerId: 'test',
    fromAccountId: '1',
    toAccountId: '2',
  );
}

class _FakeTransactionRepository implements TransactionRepository {
  final List<TransactionEntity> transactions = [];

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
  Future<void> update(TransactionEntity transaction) async {
    final index = transactions.indexWhere(
      (t) => t.id == transaction.id || t.remoteId == transaction.remoteId,
    );
    if (index >= 0) {
      transactions[index] = transaction;
    }
  }
}
