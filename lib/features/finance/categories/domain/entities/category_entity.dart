import 'package:flutter/material.dart';

enum CategoryType { income, expense }

class CategoryEntity {
  final String id;
  final String remoteId;
  final String name;
  final IconData icon;
  final Color? color;
  final CategoryType? type;
  final double currentAmount;
  final double? targetAmount;
  final bool isPrivate;
  final String ownerId;
  final String? vaultId;

  /// Última modificación conocida (UTC).
  final DateTime? updatedAt;

  /// Fecha del borrado lógico, `null` si la categoría está viva.
  final DateTime? deletedAt;

  const CategoryEntity({
    required this.id,
    required this.name,
    required this.icon,
    this.color,
    this.type,
    required this.currentAmount,
    this.targetAmount,
    this.isPrivate = false,
    this.ownerId = '',
    required this.remoteId,
    this.vaultId,
    this.updatedAt,
    this.deletedAt,
  });

  bool get isDeleted => deletedAt != null;

  double budgetPercent() {
    if (targetAmount == null || currentAmount == 0) {
      return 0.0;
    }
    return (currentAmount / targetAmount!) * 100;
  }
}
