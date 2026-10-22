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

void main() {
  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  testWidgets('Movimientos sale del estado de carga y muestra el vacío', (
    tester,
  ) async {
    final repository = _EmptyTransactionRepository();
    final bloc = TransactionBloc(
      createIncome: CreateIncomeUseCase(repository),
      createExpense: CreateExpenseUseCase(repository),
      createTransfer: CreateTransferUseCase(repository),
      getTransactions: GetTransactionsUseCase(repository),
      updateTransaction: UpdateTransactionUseCase(repository),
      deleteTransaction: DeleteTransactionUseCase(repository),
    );
    addTearDown(bloc.close);

    await tester.pumpWidget(
      BlocProvider.value(
        value: bloc,
        child: const MaterialApp(home: MovementsView()),
      ),
    );

    bloc.add(const LoadTransactionsEvent());
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));

    expect(find.text('Movimientos'), findsOneWidget);
    expect(find.text('Aún no tienes movimientos'), findsOneWidget);
    expect(find.byType(CircularProgressIndicator), findsNothing);
  });
}

class _EmptyTransactionRepository implements TransactionRepository {
  @override
  Future<void> delete(String transactionId) async {}

  @override
  Future<List<TransactionEntity>> getAll() async => [];

  @override
  Future<TransactionEntity> getById(String transactionId) {
    throw UnimplementedError();
  }

  @override
  Future<void> save(TransactionEntity transaction) async {}

  @override
  Future<void> update(TransactionEntity transaction) async {}
}
