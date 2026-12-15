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

  /// Meta de ahorro a la que pertenece este movimiento, si aporta a una meta o
  /// retira de ella. `null` en los movimientos normales.
  final String? goalRemoteId;

  /// Moneda del importe (la de la cuenta).
  final String currency;

  /// Tasa usada: cuántos DOP valía 1 USD al registrarlo. 1 en pesos.
  final double fxRate;

  /// Fecha de la tasa usada (`null` en pesos).
  final DateTime? fxDate;

  /// En una transferencia entre monedas: cuánto recibe la cuenta de destino.
  /// `null` = mismo importe que [amount] (misma moneda).
  final double? toAmount;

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
    this.goalRemoteId,
    this.currency = 'DOP',
    this.fxRate = 1.0,
    this.fxDate,
    this.toAmount,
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
    final String? goalRemoteId,
    final String? currency,
    final double? fxRate,
    final DateTime? fxDate,
    final double? toAmount,
    final DateTime? updatedAt,
    final DateTime? deletedAt,
  });
}
