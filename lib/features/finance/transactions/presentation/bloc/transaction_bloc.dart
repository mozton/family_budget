import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:family_budget/features/finance/transactions/presentation/bloc/transaction_event.dart';
import 'package:family_budget/features/finance/transactions/presentation/bloc/transaction_state.dart';
import 'package:family_budget/features/finance/transactions/domain/usecases/create_income.dart';
import 'package:family_budget/features/finance/transactions/domain/usecases/create_expense.dart';
import 'package:family_budget/features/finance/transactions/domain/usecases/create_transfer.dart';
import 'package:family_budget/features/finance/transactions/domain/entities/income_entity.dart';
import 'package:family_budget/features/finance/transactions/domain/entities/expense_entity.dart';
import 'package:family_budget/features/finance/transactions/domain/entities/transfer_entity.dart';

class TransactionBloc extends Bloc<TransactionEvent, TransactionState> {
  final CreateIncomeUseCase createIncome;
  final CreateExpenseUseCase createExpense;
  final CreateTransferUseCase createTransfer;

  TransactionBloc({
    required this.createIncome,
    required this.createExpense,
    required this.createTransfer,
  }) : super(TransactionInitial()) {
    on<AddIncomeEvent>(_onAddIncome);
    on<AddExpenseEvent>(_onAddExpense);
    on<AddTransferEvent>(_onAddTransfer);
  }

  Future<void> _onAddIncome(
    AddIncomeEvent event,
    Emitter<TransactionState> emit,
  ) async {
    emit(TransactionLoading());
    try {
      final income = IncomeEntity(
        id: '',
        remoteId: '',
        amount: event.amount,
        note: event.note,
        date: event.date,
        isPrivate: event.isPrivate,
        ownerId: '',
        vaultId: event.vaultId.toString(),
        accountId: event.account.id,
        categoryId: event.category.id,
      );
      await createIncome.call(income);
      emit(TransactionSuccess());
    } catch (e) {
      emit(TransactionFailure(e.toString()));
    }
  }

  Future<void> _onAddExpense(
    AddExpenseEvent event,
    Emitter<TransactionState> emit,
  ) async {
    emit(TransactionLoading());
    try {
      final expense = ExpenseEntity(
        id: '',
        remoteId: '',
        amount: event.amount,
        note: event.note,
        date: event.date,
        isPrivate: event.isPrivate,
        ownerId: '',
        vaultId: event.vaultId.toString(),
        accountId: event.account.id,
        categoryId: event.category.id,
      );
      await createExpense.call(expense);
      emit(TransactionSuccess());
    } catch (e) {
      emit(TransactionFailure(e.toString()));
    }
  }

  Future<void> _onAddTransfer(
    AddTransferEvent event,
    Emitter<TransactionState> emit,
  ) async {
    emit(TransactionLoading());
    try {
      final transfer = TransferEntity(
        id: '',
        remoteId: '',
        amount: event.amount,
        note: event.note,
        date: event.date,
        isPrivate: event.isPrivate,
        ownerId: '',
        vaultId: event.vaultId.toString(),
        fromAccountId: event.sourceAccount.id,
        toAccountId: event.destinationAccount.id,
      );
      await createTransfer.call(transfer);
      emit(TransactionSuccess());
    } catch (e) {
      emit(TransactionFailure(e.toString()));
    }
  }
}
