import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:uuid/uuid.dart';
import 'package:family_budget/features/finance/transactions/presentation/bloc/transaction_event.dart';
import 'package:family_budget/features/finance/transactions/presentation/bloc/transaction_state.dart';
import 'package:family_budget/features/finance/transactions/domain/usecases/create_income.dart';
import 'package:family_budget/features/finance/transactions/domain/usecases/create_expense.dart';
import 'package:family_budget/features/finance/transactions/domain/usecases/create_transfer.dart';
import 'package:family_budget/features/finance/transactions/domain/usecases/get_transactions.dart';
import 'package:family_budget/features/finance/transactions/domain/usecases/update_transaction.dart';
import 'package:family_budget/features/finance/transactions/domain/usecases/delete_transaction.dart';
import 'package:family_budget/features/finance/transactions/domain/entities/income_entity.dart';
import 'package:family_budget/features/finance/transactions/domain/entities/expense_entity.dart';
import 'package:family_budget/features/finance/transactions/domain/entities/transfer_entity.dart';

class TransactionBloc extends Bloc<TransactionEvent, TransactionState> {
  final CreateIncomeUseCase createIncome;
  final CreateExpenseUseCase createExpense;
  final CreateTransferUseCase createTransfer;
  final GetTransactionsUseCase getTransactions;
  final UpdateTransactionUseCase updateTransaction;
  final DeleteTransactionUseCase deleteTransaction;

  final String ownerId;
  final String vaultId;

  TransactionBloc({
    required this.createIncome,
    required this.createExpense,
    required this.createTransfer,
    required this.getTransactions,
    required this.updateTransaction,
    required this.deleteTransaction,
    this.ownerId = 'zamir_uid',
    this.vaultId = '',
  }) : super(const TransactionState()) {
    on<LoadTransactionsEvent>(_onLoad);
    on<AddIncomeEvent>(_onAddIncome);
    on<AddExpenseEvent>(_onAddExpense);
    on<AddTransferEvent>(_onAddTransfer);
    on<UpdateTransactionEvent>(_onUpdate);
    on<DeleteTransactionEvent>(_onDelete);
  }

  Future<void> _onLoad(
    LoadTransactionsEvent event,
    Emitter<TransactionState> emit,
  ) async {
    await _reload(emit: emit, showSpinner: true);
  }

  Future<void> _onAddIncome(
    AddIncomeEvent event,
    Emitter<TransactionState> emit,
  ) async {
    final income = IncomeEntity(
      id: '',
      remoteId: event.remoteId ?? const Uuid().v4(),
      amount: event.amount,
      note: event.note,
      date: event.date,
      isPrivate: event.isPrivate,
      ownerId: ownerId,
      vaultId: vaultId,
      accountId: event.account.remoteId,
      categoryId: event.category.remoteId,
      currency: event.currency,
    );
    await _runMutation(
      emit: emit,
      mutation: TransactionMutation.created,
      action: () => createIncome.call(income),
    );
  }

  Future<void> _onAddExpense(
    AddExpenseEvent event,
    Emitter<TransactionState> emit,
  ) async {
    final expense = ExpenseEntity(
      id: '',
      remoteId: event.remoteId ?? const Uuid().v4(),
      amount: event.amount,
      note: event.note,
      date: event.date,
      isPrivate: event.isPrivate,
      ownerId: ownerId,
      vaultId: vaultId,
      accountId: event.account.remoteId,
      categoryId: event.category.remoteId,
      currency: event.currency,
    );
    await _runMutation(
      emit: emit,
      mutation: TransactionMutation.created,
      action: () => createExpense.call(expense),
    );
  }

  Future<void> _onAddTransfer(
    AddTransferEvent event,
    Emitter<TransactionState> emit,
  ) async {
    final transfer = TransferEntity(
      id: '',
      remoteId: event.remoteId ?? const Uuid().v4(),
      amount: event.amount,
      note: event.note,
      date: event.date,
      isPrivate: event.isPrivate,
      ownerId: ownerId,
      vaultId: vaultId,
      fromAccountId: event.sourceAccount.remoteId,
      toAccountId: event.destinationAccount.remoteId,
      currency: event.currency,
      toAmount: event.toAmount,
    );
    await _runMutation(
      emit: emit,
      mutation: TransactionMutation.created,
      action: () => createTransfer.call(transfer),
    );
  }

  Future<void> _onUpdate(
    UpdateTransactionEvent event,
    Emitter<TransactionState> emit,
  ) async {
    await _runMutation(
      emit: emit,
      mutation: TransactionMutation.updated,
      action: () => updateTransaction.call(event.transaction),
    );
  }

  Future<void> _onDelete(
    DeleteTransactionEvent event,
    Emitter<TransactionState> emit,
  ) async {
    final id = event.transaction.id.isNotEmpty
        ? event.transaction.id
        : event.transaction.remoteId;
    await _runMutation(
      emit: emit,
      mutation: TransactionMutation.deleted,
      action: () => deleteTransaction.call(id),
    );
  }

  Future<void> _runMutation({
    required Emitter<TransactionState> emit,
    required TransactionMutation mutation,
    required Future<void> Function() action,
  }) async {
    emit(state.copyWith(isLoading: true, clearError: true));
    try {
      await action();
      await _reload(emit: emit, mutation: mutation);
    } catch (e) {
      emit(
        state.copyWith(isLoading: false, errorMessage: _cleanErrorMessage(e)),
      );
    }
  }

  Future<void> _reload({
    required Emitter<TransactionState> emit,
    bool showSpinner = false,
    TransactionMutation mutation = TransactionMutation.none,
  }) async {
    if (showSpinner) {
      emit(state.copyWith(isLoading: true, clearError: true));
    }
    try {
      final transactions = await getTransactions.call();
      emit(
        state.copyWith(
          transactions: transactions,
          isLoading: false,
          clearError: true,
          mutationCount: mutation == TransactionMutation.none
              ? state.mutationCount
              : state.mutationCount + 1,
          lastMutation: mutation,
        ),
      );
    } catch (e) {
      emit(
        state.copyWith(isLoading: false, errorMessage: _cleanErrorMessage(e)),
      );
    }
  }

  String _cleanErrorMessage(Object error) {
    return error
        .toString()
        .replaceFirst('Exception: ', '')
        .replaceFirst('Invalid argument(s): ', '');
  }
}
