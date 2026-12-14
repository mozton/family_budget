import 'package:flutter/material.dart';

enum AccountType { cash, bank, creditCard }

class AccountEntity {
  final String id;
  final String remoteId;
  final String name;
  final IconData icon;
  final Color color;
  final AccountType type;
  final double balance;

  /// Moneda de la cuenta ('DOP', 'USD'…). El saldo está en esta moneda.
  final String currency;

  /// Cuenta donde aterriza el ahorro de las metas.
  final bool isSavings;
  final bool isPrivate;
  final String ownerId;
  final String? vaultId;

  /// Última modificación conocida (UTC). `null` en entidades nuevas: la capa
  /// de datos la sella al persistir.
  final DateTime? updatedAt;

  /// Fecha del borrado lógico, `null` si la cuenta está viva.
  final DateTime? deletedAt;

  const AccountEntity({
    required this.id,
    required this.remoteId,
    required this.name,
    required this.icon,
    required this.color,
    required this.type,
    required this.balance,
    this.currency = 'DOP',
    this.isSavings = false,
    required this.isPrivate,
    required this.ownerId,
    this.vaultId,
    this.updatedAt,
    this.deletedAt,
  });

  bool get isDeleted => deletedAt != null;
}
