import 'package:drift/drift.dart' as drift;
import 'package:family_budget/features/finance/transactions/data/models/transaction_table.dart';
import 'package:uuid/uuid.dart';
import 'package:family_budget/core/database/app_database.dart';
import 'package:family_budget/core/database/sync_columns.dart';
import 'package:family_budget/features/finance/transactions/domain/entities/expense_entity.dart';
import 'package:family_budget/features/finance/transactions/domain/entities/income_entity.dart';
import 'package:family_budget/features/finance/transactions/domain/entities/transaction_entity.dart';
import 'package:family_budget/features/finance/transactions/domain/entities/transfer_entity.dart';

// ------------------------------------------------------------
// 1. De Drift a Entidad
// ------------------------------------------------------------
extension TransactionDataMapper on TransactionData {
  TransactionEntity toEntity() {
    final updated = fromEpochMillis(updatedAt);
    final deleted = deletedAt == null ? null : fromEpochMillis(deletedAt!);

    // Según el tipo de transacción, creamos la subclase correspondiente
    switch (type) {
      case TransactionType.expense:
        return ExpenseEntity(
          id: id.toString(),
          remoteId: remoteId ?? const Uuid().v4(),
          amount: amount,
          note: note,
          date: date,
          isPrivate: isPrivate,
          ownerId: ownerId,
          vaultId: vaultId,
          goalRemoteId: goalRemoteId,
          currency: currency,
          fxRate: fxRate,
          fxDate: fxDate == null ? null : fromEpochMillis(fxDate!),
          toAmount: toAmount,
          updatedAt: updated,
          deletedAt: deleted,
          accountId: fromAccountId ?? '', // En gastos, usamos fromAccountId
          categoryId: categoryId ?? '',
        );
      case TransactionType.income:
        return IncomeEntity(
          id: id.toString(),
          remoteId: remoteId ?? const Uuid().v4(),
          amount: amount,
          note: note,
          date: date,
          isPrivate: isPrivate,
          ownerId: ownerId,
          vaultId: vaultId,
          goalRemoteId: goalRemoteId,
          currency: currency,
          fxRate: fxRate,
          fxDate: fxDate == null ? null : fromEpochMillis(fxDate!),
          toAmount: toAmount,
          updatedAt: updated,
          deletedAt: deleted,
          accountId: toAccountId ?? '', // En ingresos, usamos toAccountId
          categoryId: categoryId ?? '',
        );
      case TransactionType.transfer:
        return TransferEntity(
          id: id.toString(),
          remoteId: remoteId ?? const Uuid().v4(),
          amount: amount,
          note: note,
          date: date,
          isPrivate: isPrivate,
          ownerId: ownerId,
          vaultId: vaultId,
          goalRemoteId: goalRemoteId,
          currency: currency,
          fxRate: fxRate,
          fxDate: fxDate == null ? null : fromEpochMillis(fxDate!),
          toAmount: toAmount,
          updatedAt: updated,
          deletedAt: deleted,
          fromAccountId: fromAccountId ?? '',
          toAccountId: toAccountId ?? '',
        );
    }
  }
}

// ------------------------------------------------------------
// 2. De Entidad a Drift (Companion)
// ------------------------------------------------------------
extension TransactionEntityMapper on TransactionEntity {
  /// Ver [AccountEntityMapper.toCompanion] para el criterio de los metadatos.
  TransactionsCompanion toCompanion({
    required SyncStatus syncStatus,
    required int updatedAtMillis,
  }) {
    // Intentamos parsear el id si es numérico
    final parsedId = int.tryParse(id);
    final updatedAtValue = drift.Value(updatedAtMillis);
    final deletedAtValue = drift.Value(
      deletedAt == null ? null : epochMillis(deletedAt!),
    );
    final syncStatusValue = drift.Value(syncStatus);

    // Si es un ExpenseEntity
    if (this is ExpenseEntity) {
      final e = this as ExpenseEntity;
      return TransactionsCompanion.insert(
        id: parsedId != null
            ? drift.Value(parsedId)
            : const drift.Value.absent(),
        remoteId: drift.Value(remoteId),
        amount: drift.Value(amount),
        note: note,
        date: date,
        isPrivate: drift.Value(isPrivate),
        ownerId: ownerId,
        vaultId: drift.Value(vaultId ?? ''),
        goalRemoteId: drift.Value(goalRemoteId),
        currency: drift.Value(currency),
        fxRate: drift.Value(fxRate),
        fxDate: drift.Value(fxDate == null ? null : epochMillis(fxDate!)),
        toAmount: drift.Value(toAmount),
        type: TransactionType.expense,
        fromAccountId: drift.Value(e.accountId),
        toAccountId: const drift.Value.absent(),
        categoryId: drift.Value(e.categoryId),
        updatedAt: updatedAtValue,
        deletedAt: deletedAtValue,
        syncStatus: syncStatusValue,
      );
    }

    // Si es IncomeEntity
    if (this is IncomeEntity) {
      final e = this as IncomeEntity;
      return TransactionsCompanion.insert(
        id: parsedId != null
            ? drift.Value(parsedId)
            : const drift.Value.absent(),
        remoteId: drift.Value(remoteId),
        amount: drift.Value(amount),
        note: note,
        date: date,
        isPrivate: drift.Value(isPrivate),
        ownerId: ownerId,
        vaultId: drift.Value(vaultId ?? ''),
        goalRemoteId: drift.Value(goalRemoteId),
        currency: drift.Value(currency),
        fxRate: drift.Value(fxRate),
        fxDate: drift.Value(fxDate == null ? null : epochMillis(fxDate!)),
        toAmount: drift.Value(toAmount),
        type: TransactionType.income,
        fromAccountId: const drift.Value.absent(),
        toAccountId: drift.Value(e.accountId),
        categoryId: drift.Value(e.categoryId),
        updatedAt: updatedAtValue,
        deletedAt: deletedAtValue,
        syncStatus: syncStatusValue,
      );
    }

    // Si es TransferEntity
    if (this is TransferEntity) {
      final e = this as TransferEntity;
      return TransactionsCompanion.insert(
        id: parsedId != null
            ? drift.Value(parsedId)
            : const drift.Value.absent(),
        remoteId: drift.Value(remoteId),
        amount: drift.Value(amount),
        note: note,
        date: date,
        isPrivate: drift.Value(isPrivate),
        ownerId: ownerId,
        vaultId: drift.Value(vaultId ?? ''),
        goalRemoteId: drift.Value(goalRemoteId),
        currency: drift.Value(currency),
        fxRate: drift.Value(fxRate),
        fxDate: drift.Value(fxDate == null ? null : epochMillis(fxDate!)),
        toAmount: drift.Value(toAmount),
        type: TransactionType.transfer,
        fromAccountId: drift.Value(e.fromAccountId),
        toAccountId: drift.Value(e.toAccountId),
        categoryId: const drift.Value.absent(),
        updatedAt: updatedAtValue,
        deletedAt: deletedAtValue,
        syncStatus: syncStatusValue,
      );
    }

    // Fallback (no debería ocurrir)
    throw Exception('Tipo de transacción no soportado: $runtimeType');
  }
}
