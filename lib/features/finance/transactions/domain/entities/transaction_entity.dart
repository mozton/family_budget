import 'package:family_budget/features/finance/categories/domain/entities/category_entity.dart';

abstract class TransactionEntity {
  final String id;
  final String remoteId;

  final double amount;
  final String note;
  final DateTime date;

  final bool isPrivate;

  final String ownerId;
  final String? vaultId;

  CategoryType? get categoryType;

  const TransactionEntity({
    required this.id,
    required this.remoteId,
    required this.amount,
    required this.note,
    required this.date,
    required this.isPrivate,
    required this.ownerId,
    this.vaultId,
  });

  TransactionEntity copyWith({
    final String? id,
    final String? remoteId,

    final double? amount,
    final String? note,
    final DateTime? date,

    final bool? isPrivate,

    final String? ownerId,
    final String? vaultId,
  });
}
