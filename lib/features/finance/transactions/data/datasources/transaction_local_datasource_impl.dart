import 'package:drift/drift.dart';
import 'package:family_budget/core/database/app_database.dart';
import 'package:family_budget/features/finance/transactions/data/datasources/transaction_local_datasource.dart';
import 'package:family_budget/features/finance/transactions/data/models/transaction_drift_mapper.dart';
import 'package:family_budget/features/finance/transactions/domain/entities/expense_entity.dart';
import 'package:family_budget/features/finance/transactions/domain/entities/income_entity.dart';
import 'package:family_budget/features/finance/transactions/domain/entities/transaction_entity.dart';
import 'package:family_budget/features/finance/transactions/domain/entities/transfer_entity.dart';

class TransactionLocalDataSourceImpl implements TransactionLocalDataSource {
  final AppDatabase database;

  TransactionLocalDataSourceImpl({required this.database});

  @override
  Future<void> saveTransaction(TransactionEntity transaction) async {
    // Atomic transaction ensures that both the transaction record
    // and the account balances are updated successfully or not at all.
    await database.transaction(() async {
      // Insert or replace the transaction
      await database
          .into(database.transactions)
          .insert(transaction.toCompanion(), mode: InsertMode.insertOrReplace);
          
      // TODO: Update account balances and category current amounts based on the transaction type
      await _applyTransactionEffects(transaction, isReverting: false);
    });
  }

  @override
  Future<List<TransactionEntity>> getTransactions() async {
    final transactionList = await database.select(database.transactions).get();
    return transactionList.map((e) => e.toEntity()).toList();
  }

  @override
  Stream<List<TransactionEntity>> watchTransactions() {
    return database
        .select(database.transactions)
        .watch()
        .map((list) => list.map((e) => e.toEntity()).toList());
  }

  @override
  Future<void> updateTransaction(TransactionEntity transaction) async {
    await database.transaction(() async {
      // 1. Get the old transaction to revert its effects
      final parsedId = int.tryParse(transaction.id);
      TransactionData? oldData;
      
      if (parsedId != null) {
        oldData = await (database.select(database.transactions)
              ..where((t) => t.id.equals(parsedId)))
            .getSingleOrNull();
      } else {
        oldData = await (database.select(database.transactions)
              ..where((t) => t.remoteId.equals(transaction.remoteId)))
            .getSingleOrNull();
      }

      if (oldData != null) {
        final oldEntity = oldData.toEntity();
        // Revert old effects
        await _applyTransactionEffects(oldEntity, isReverting: true);
      }

      // 2. Apply new transaction and its effects
      if (parsedId != null) {
        await (database.update(database.transactions)
              ..where((t) => t.id.equals(parsedId)))
            .write(transaction.toCompanion());
      } else {
        await (database.update(database.transactions)
              ..where((t) => t.remoteId.equals(transaction.remoteId)))
            .write(transaction.toCompanion());
      }

      await _applyTransactionEffects(transaction, isReverting: false);
    });
  }

  @override
  Future<void> deleteTransaction(String id) async {
    await database.transaction(() async {
      final parsedId = int.tryParse(id);
      TransactionData? oldData;

      if (parsedId != null) {
        oldData = await (database.select(database.transactions)
              ..where((t) => t.id.equals(parsedId)))
            .getSingleOrNull();
      } else {
        oldData = await (database.select(database.transactions)
              ..where((t) => t.remoteId.equals(id)))
            .getSingleOrNull();
      }

      if (oldData != null) {
        final oldEntity = oldData.toEntity();
        // Revert old effects before deleting
        await _applyTransactionEffects(oldEntity, isReverting: true);
      }

      if (parsedId != null) {
        await (database.delete(database.transactions)
              ..where((t) => t.id.equals(parsedId)))
            .go();
      } else {
        await (database.delete(database.transactions)
              ..where((t) => t.remoteId.equals(id)))
            .go();
      }
    });
  }

  Future<void> _applyTransactionEffects(TransactionEntity transaction, {required bool isReverting}) async {
    final multiplier = isReverting ? -1.0 : 1.0;
    
    if (transaction is ExpenseEntity) {
      // Decrease account balance
      await _updateAccountBalance(transaction.accountId, -transaction.amount * multiplier);
      // Increase category currentAmount (amount spent)
      await _updateCategoryAmount(transaction.categoryId, transaction.amount * multiplier);
    } else if (transaction is IncomeEntity) {
      // Increase account balance
      await _updateAccountBalance(transaction.accountId, transaction.amount * multiplier);
      // Decrease category currentAmount (amount spent is negative if it's an income applied to category, or usually incomes don't affect expense categories in the same way, but let's apply if categoryId is provided)
      if (transaction.categoryId.isNotEmpty) {
        await _updateCategoryAmount(transaction.categoryId, -transaction.amount * multiplier);
      }
    } else if (transaction is TransferEntity) {
      // Decrease fromAccount, Increase toAccount
      await _updateAccountBalance(transaction.fromAccountId, -transaction.amount * multiplier);
      await _updateAccountBalance(transaction.toAccountId, transaction.amount * multiplier);
    }
  }

  Future<void> _updateAccountBalance(String accountId, double amountChange) async {
    final parsedId = int.tryParse(accountId);
    if (parsedId != null) {
      final account = await (database.select(database.accounts)..where((a) => a.id.equals(parsedId))).getSingleOrNull();
      if (account != null) {
        await (database.update(database.accounts)..where((a) => a.id.equals(parsedId)))
            .write(account.copyWith(balance: account.balance + amountChange));
      }
    } else {
      final account = await (database.select(database.accounts)..where((a) => a.remoteId.equals(accountId))).getSingleOrNull();
      if (account != null) {
        await (database.update(database.accounts)..where((a) => a.remoteId.equals(accountId)))
            .write(account.copyWith(balance: account.balance + amountChange));
      }
    }
  }

  Future<void> _updateCategoryAmount(String categoryId, double amountChange) async {
    final parsedId = int.tryParse(categoryId);
    if (parsedId != null) {
      final category = await (database.select(database.categories)..where((c) => c.id.equals(parsedId))).getSingleOrNull();
      if (category != null) {
        await (database.update(database.categories)..where((c) => c.id.equals(parsedId)))
            .write(category.copyWith(currentAmount: category.currentAmount + amountChange));
      }
    } else {
      final category = await (database.select(database.categories)..where((c) => c.remoteId.equals(categoryId))).getSingleOrNull();
      if (category != null) {
        await (database.update(database.categories)..where((c) => c.remoteId.equals(categoryId)))
            .write(category.copyWith(currentAmount: category.currentAmount + amountChange));
      }
    }
  }
}
