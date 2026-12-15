import 'package:equatable/equatable.dart';
import 'package:flutter/material.dart';
import 'package:family_budget/features/finance/categories/domain/entities/category_entity.dart';
import 'package:family_budget/features/finance/accounts/domain/entities/account_entity.dart';
import 'package:family_budget/features/finance/transactions/domain/entities/transaction_entity.dart';

abstract class TransactionEvent extends Equatable {
  const TransactionEvent();

  @override
  List<Object?> get props => [];
}

/// Carga la lista de movimientos desde la base local.
class LoadTransactionsEvent extends TransactionEvent {
  const LoadTransactionsEvent();
}

class AddIncomeEvent extends TransactionEvent {
  final double amount;

  /// Id remoto a usar (la voz lo genera para poder deshacer con su id).
  final String? remoteId;

  /// Moneda del importe (se elige en la pantalla; 'DOP' o 'USD').
  final String currency;
  final String note;
  final DateTime date;
  final bool isPrivate;
  final IconData icon;
  final Color color;
  final CategoryEntity category;
  final AccountEntity account;
  final int vaultId;

  const AddIncomeEvent({
    required this.amount,
    this.remoteId,
    this.currency = 'DOP',
    required this.note,
    required this.date,
    required this.isPrivate,
    required this.icon,
    required this.color,
    required this.category,
    required this.account,
    required this.vaultId,
  });

  @override
  List<Object?> get props => [
    amount,
    note,
    date,
    isPrivate,
    icon,
    color,
    category,
    account,
    vaultId,
  ];
}

class AddExpenseEvent extends TransactionEvent {
  final double amount;

  /// Id remoto a usar (la voz lo genera para poder deshacer con su id).
  final String? remoteId;

  /// Moneda del importe (se elige en la pantalla; 'DOP' o 'USD').
  final String currency;
  final String note;
  final DateTime date;
  final bool isPrivate;
  final IconData icon;
  final Color color;
  final CategoryEntity category;
  final AccountEntity account;
  final int vaultId;

  const AddExpenseEvent({
    required this.amount,
    this.remoteId,
    this.currency = 'DOP',
    required this.note,
    required this.date,
    required this.isPrivate,
    required this.icon,
    required this.color,
    required this.category,
    required this.account,
    required this.vaultId,
  });

  @override
  List<Object?> get props => [
    amount,
    note,
    date,
    isPrivate,
    icon,
    color,
    category,
    account,
    vaultId,
  ];
}

class AddTransferEvent extends TransactionEvent {
  final double amount;

  /// Id remoto a usar (la voz lo genera para poder deshacer con su id).
  final String? remoteId;

  /// Moneda del monto que sale (y del monto que entra, salvo `toAmount`).
  final String currency;

  /// Monto que recibe la cuenta de destino (solo entre monedas distintas).
  final double? toAmount;
  final String note;
  final DateTime date;
  final bool isPrivate;
  final IconData icon;
  final Color color;
  final CategoryEntity? category;
  final AccountEntity sourceAccount;
  final AccountEntity destinationAccount;
  final int vaultId;

  const AddTransferEvent({
    required this.amount,
    this.remoteId,
    this.currency = 'DOP',
    this.toAmount,
    required this.note,
    required this.date,
    required this.isPrivate,
    required this.icon,
    required this.color,
    this.category,
    required this.sourceAccount,
    required this.destinationAccount,
    required this.vaultId,
  });

  @override
  List<Object?> get props => [
    amount,
    toAmount,
    note,
    date,
    isPrivate,
    icon,
    color,
    category,
    sourceAccount,
    destinationAccount,
    vaultId,
  ];
}

/// Actualiza un movimiento existente. El repositorio revierte los efectos
/// anteriores y aplica los nuevos de forma atómica.
class UpdateTransactionEvent extends TransactionEvent {
  final TransactionEntity transaction;

  const UpdateTransactionEvent(this.transaction);

  @override
  List<Object?> get props => [transaction];
}

/// Elimina un movimiento. Si es una transferencia, sus efectos se revierten
/// antes de borrar el registro.
class DeleteTransactionEvent extends TransactionEvent {
  final TransactionEntity transaction;

  const DeleteTransactionEvent(this.transaction);

  @override
  List<Object?> get props => [transaction];
}
