import 'package:family_budget/features/finance/categories/domain/entities/category_entity.dart';

import 'transaction_entity.dart';

class TransferEntity extends TransactionEntity {
  final String fromAccountId;
  final String toAccountId;

  const TransferEntity({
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
    super.updatedAt,
    super.deletedAt,
    required this.fromAccountId,
    required this.toAccountId,
  });

  @override
  CategoryType? get categoryType => null;

  @override
  TransferEntity copyWith({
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
    DateTime? updatedAt,
    DateTime? deletedAt,
    String? fromAccountId,
    String? toAccountId,
  }) {
    return TransferEntity(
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
      updatedAt: updatedAt ?? this.updatedAt,
      deletedAt: deletedAt ?? this.deletedAt,
      fromAccountId: fromAccountId ?? this.fromAccountId,
      toAccountId: toAccountId ?? this.toAccountId,
    );
  }
}
