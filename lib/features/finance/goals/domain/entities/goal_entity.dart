import 'package:flutter/material.dart';

/// Meta de ahorro de la bóveda.
///
/// La meta no guarda dinero: guarda el objetivo. El ahorro está en una cuenta
/// real y cada aporte es una transferencia etiquetada con [remoteId].
class GoalEntity {
  final String id;
  final String remoteId;
  final String name;
  final double targetAmount;

  /// Fecha objetivo, opcional. No bloquea ni vence nada: es una referencia.
  final DateTime? targetDate;

  final IconData icon;
  final Color? color;

  /// Cumplida o abandonada: deja de pedir aportes. Nunca mueve dinero.
  final bool isArchived;
  final bool isPrivate;

  /// Moneda de la meta ('DOP' o 'USD'). El objetivo y el ahorro están en esta
  /// moneda; los aportes van a la cuenta de ahorro de la misma moneda.
  final String currency;

  final String ownerId;
  final String? vaultId;

  /// Última modificación conocida (UTC).
  final DateTime? updatedAt;

  /// Fecha del borrado lógico, `null` si la meta está viva.
  final DateTime? deletedAt;

  /// Ahorrado hasta ahora.
  ///
  /// **No se persiste**: lo calcula el datasource sumando los movimientos
  /// etiquetados con esta meta (hacia una cuenta de ahorro suma, desde ella
  /// resta). Así la meta y el saldo de la cuenta de ahorro no pueden
  /// contradecirse nunca.
  final double savedAmount;

  const GoalEntity({
    required this.id,
    required this.remoteId,
    required this.name,
    required this.targetAmount,
    this.targetDate,
    required this.icon,
    this.color,
    this.isArchived = false,
    this.isPrivate = false,
    this.currency = 'DOP',
    this.ownerId = '',
    this.vaultId,
    this.updatedAt,
    this.deletedAt,
    this.savedAmount = 0,
  });

  bool get isDeleted => deletedAt != null;

  GoalEntity copyWith({
    String? id,
    String? remoteId,
    String? name,
    double? targetAmount,
    DateTime? targetDate,
    IconData? icon,
    Color? color,
    bool? isArchived,
    bool? isPrivate,
    String? currency,
    String? ownerId,
    String? vaultId,
    DateTime? updatedAt,
    DateTime? deletedAt,
    double? savedAmount,
  }) {
    return GoalEntity(
      id: id ?? this.id,
      remoteId: remoteId ?? this.remoteId,
      name: name ?? this.name,
      targetAmount: targetAmount ?? this.targetAmount,
      targetDate: targetDate ?? this.targetDate,
      icon: icon ?? this.icon,
      color: color ?? this.color,
      isArchived: isArchived ?? this.isArchived,
      isPrivate: isPrivate ?? this.isPrivate,
      currency: currency ?? this.currency,
      ownerId: ownerId ?? this.ownerId,
      vaultId: vaultId ?? this.vaultId,
      updatedAt: updatedAt ?? this.updatedAt,
      deletedAt: deletedAt ?? this.deletedAt,
      savedAmount: savedAmount ?? this.savedAmount,
    );
  }

  /// Progreso entre 0 y 1, listo para una barra.
  double get progress {
    if (targetAmount <= 0) {
      return 0;
    }
    final ratio = savedAmount / targetAmount;
    if (ratio <= 0) {
      return 0;
    }
    return ratio >= 1 ? 1 : ratio;
  }

  bool get isAchieved => targetAmount > 0 && savedAmount >= targetAmount;

  /// Lo que falta para cumplirla (nunca negativo).
  double get remaining {
    final left = targetAmount - savedAmount;
    return left > 0 ? left : 0;
  }
}
