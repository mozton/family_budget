import 'package:equatable/equatable.dart';
import 'package:flutter/material.dart';
import 'package:family_budget/features/finance/categories/domain/entities/category_entity.dart';
import 'package:family_budget/features/finance/accounts/domain/entities/account_entity.dart';

abstract class TransactionEvent extends Equatable {
  const TransactionEvent();

  @override
  List<Object?> get props => [];
}

class AddIncomeEvent extends TransactionEvent {
  final double amount;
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
  List<Object?> get props => [amount, note, date, isPrivate, icon, color, category, account, vaultId];
}

class AddExpenseEvent extends TransactionEvent {
  final double amount;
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
  List<Object?> get props => [amount, note, date, isPrivate, icon, color, category, account, vaultId];
}

class AddTransferEvent extends TransactionEvent {
  final double amount;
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
  List<Object?> get props => [amount, note, date, isPrivate, icon, color, category, sourceAccount, destinationAccount, vaultId];
}
