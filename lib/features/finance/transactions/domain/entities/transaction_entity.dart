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

  /// Última modificación conocida (UTC).
  final DateTime? updatedAt;

  /// Fecha del borrado lógico, `null` si el movimiento está vivo.
  final DateTime? deletedAt;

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
    this.updatedAt,
    this.deletedAt,
  });

  bool get isDeleted => deletedAt != null;

  TransactionEntity copyWith({
    final String? id,
    final String? remoteId,

    final double? amount,
    final String? note,
    final DateTime? date,

    final bool? isPrivate,

    final String? ownerId,
    final String? vaultId,
    final DateTime? updatedAt,
    final DateTime? deletedAt,
  });
}
