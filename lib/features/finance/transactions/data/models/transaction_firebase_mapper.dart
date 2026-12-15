import 'package:family_budget/core/utils/firestore_dates.dart';
import 'package:family_budget/features/finance/transactions/domain/entities/expense_entity.dart';
import 'package:family_budget/features/finance/transactions/domain/entities/income_entity.dart';
import 'package:family_budget/features/finance/transactions/domain/entities/transaction_entity.dart';
import 'package:family_budget/features/finance/transactions/domain/entities/transfer_entity.dart';

extension TransactionFirebaseMapper on TransactionEntity {
  Map<String, dynamic> toFirebaseMap(
    String fallbackVaultId,
    String fallbackOwnerId,
  ) {
    final map = <String, dynamic>{
      'remoteId': remoteId,
      'vaultId': vaultId ?? fallbackVaultId,
      'ownerId': ownerId.isNotEmpty ? ownerId : fallbackOwnerId,
      'amount': amount,
      'note': note,
      'date': date.toIso8601String(),
      'isPrivate': isPrivate,
      // Solo lo llevan los aportes y retiros de una meta de ahorro.
      'goalId': goalRemoteId,
      'currency': currency,
      'fxRate': fxRate,
      'fxDate': serializeRemoteDate(fxDate),
      'toAmount': toAmount,
      'updatedAt': serializeRemoteDate(updatedAt ?? DateTime.now().toUtc()),
      'deletedAt': serializeRemoteDate(deletedAt),
    };

    if (this is ExpenseEntity) {
      final expense = this as ExpenseEntity;
      map
        ..['type'] = 'expense'
        ..['fromAccountId'] = expense.accountId
        ..['categoryId'] = expense.categoryId;
    } else if (this is IncomeEntity) {
      final income = this as IncomeEntity;
      map
        ..['type'] = 'income'
        ..['toAccountId'] = income.accountId
        ..['categoryId'] = income.categoryId;
    } else if (this is TransferEntity) {
      final transfer = this as TransferEntity;
      map
        ..['type'] = 'transfer'
        ..['fromAccountId'] = transfer.fromAccountId
        ..['toAccountId'] = transfer.toAccountId;
    } else {
      throw Exception('Tipo de transacción no soportado: $runtimeType');
    }

    return map;
  }

  static TransactionEntity fromFirebaseMap(
    Map<String, dynamic> map,
    String docId,
  ) {
    final remoteId = map['remoteId'] as String? ?? docId;
    final amount = (map['amount'] as num?)?.toDouble() ?? 0;
    final note = map['note'] as String? ?? '';
    final date =
        DateTime.tryParse(map['date'] as String? ?? '') ?? DateTime.now();
    final isPrivate = map['isPrivate'] as bool? ?? false;
    final ownerId = map['ownerId'] as String? ?? '';
    final vaultId = map['vaultId'] as String?;
    final updatedAt = parseRemoteDate(map['updatedAt']);
    final deletedAt = parseRemoteDate(map['deletedAt']);
    final goalRemoteId = map['goalId'] as String?;
    final currency = (map['currency'] as String?) ?? 'DOP';
    final fxRate = (map['fxRate'] as num?)?.toDouble() ?? 1.0;
    final fxDate = parseRemoteDate(map['fxDate']);
    final toAmount = (map['toAmount'] as num?)?.toDouble();

    switch (map['type'] as String?) {
      case 'expense':
        return ExpenseEntity(
          id: '',
          remoteId: remoteId,
          amount: amount,
          note: note,
          date: date,
          isPrivate: isPrivate,
          ownerId: ownerId,
          vaultId: vaultId,
          updatedAt: updatedAt,
          deletedAt: deletedAt,
          goalRemoteId: goalRemoteId,
          currency: currency,
          fxRate: fxRate,
          fxDate: fxDate,
          toAmount: toAmount,
          accountId: map['fromAccountId'] as String? ?? '',
          categoryId: map['categoryId'] as String? ?? '',
        );
      case 'income':
        return IncomeEntity(
          id: '',
          remoteId: remoteId,
          amount: amount,
          note: note,
          date: date,
          isPrivate: isPrivate,
          ownerId: ownerId,
          vaultId: vaultId,
          updatedAt: updatedAt,
          deletedAt: deletedAt,
          goalRemoteId: goalRemoteId,
          currency: currency,
          fxRate: fxRate,
          fxDate: fxDate,
          toAmount: toAmount,
          accountId: map['toAccountId'] as String? ?? '',
          categoryId: map['categoryId'] as String? ?? '',
        );
      case 'transfer':
        return TransferEntity(
          id: '',
          remoteId: remoteId,
          amount: amount,
          note: note,
          date: date,
          isPrivate: isPrivate,
          ownerId: ownerId,
          vaultId: vaultId,
          updatedAt: updatedAt,
          deletedAt: deletedAt,
          goalRemoteId: goalRemoteId,
          currency: currency,
          fxRate: fxRate,
          fxDate: fxDate,
          toAmount: toAmount,
          fromAccountId: map['fromAccountId'] as String? ?? '',
          toAccountId: map['toAccountId'] as String? ?? '',
        );
      default:
        throw Exception('Tipo de transacción desconocido en Firestore.');
    }
  }
}
