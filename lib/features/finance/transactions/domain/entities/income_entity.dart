import 'package:family_budget/features/finance/categories/domain/entities/category_entity.dart';

import 'transaction_entity.dart';

/// Representa un ingreso.
///
/// Un ingreso:
/// - Entra en una cuenta.
/// - Pertenece a una categoría de tipo income.
class IncomeEntity extends TransactionEntity {
  final String accountId;
  final String categoryId;

  const IncomeEntity({
    required super.id,
    required super.remoteId,
    required super.amount,
    required super.note,
    required super.date,
    required super.isPrivate,
    required super.ownerId,
    super.vaultId,
    super.goalRemoteId,
    super.currency,
    super.fxRate,
    super.fxDate,
    super.toAmount,
    super.updatedAt,
    super.deletedAt,
    required this.accountId,
    required this.categoryId,
  });

  @override
  CategoryType get categoryType => CategoryType.income;

  @override
  IncomeEntity copyWith({
    String? id,
    String? remoteId,
    double? amount,
    String? note,
    DateTime? date,
    bool? isPrivate,
    String? ownerId,
    String? vaultId,
    String? goalRemoteId,
    String? currency,
    double? fxRate,
    DateTime? fxDate,
    double? toAmount,
    DateTime? updatedAt,
    DateTime? deletedAt,
    String? accountId,
    String? categoryId,
  }) {
    return IncomeEntity(
      id: id ?? this.id,
      remoteId: remoteId ?? this.remoteId,
      amount: amount ?? this.amount,
      note: note ?? this.note,
      date: date ?? this.date,
      isPrivate: isPrivate ?? this.isPrivate,
      ownerId: ownerId ?? this.ownerId,
      vaultId: vaultId ?? this.vaultId,
      goalRemoteId: goalRemoteId ?? this.goalRemoteId,
      currency: currency ?? this.currency,
      fxRate: fxRate ?? this.fxRate,
      fxDate: fxDate ?? this.fxDate,
      toAmount: toAmount ?? this.toAmount,
      updatedAt: updatedAt ?? this.updatedAt,
      deletedAt: deletedAt ?? this.deletedAt,
      accountId: accountId ?? this.accountId,
      categoryId: categoryId ?? this.categoryId,
    );
  }
}
