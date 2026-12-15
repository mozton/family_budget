import 'package:family_budget/core/currency/currency.dart';
import 'package:family_budget/features/finance/accounts/domain/entities/account_entity.dart';
import 'package:family_budget/features/finance/accounts/domain/repositories/account_repository.dart';
import 'package:flutter/material.dart';
import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:uuid/uuid.dart';

/// Devuelve la cuenta donde se guarda el ahorro de las metas, creándola la
/// primera vez.
///
/// Hay **una cuenta de ahorro por moneda** (una en pesos y, si hay metas en
/// dólares, una en USD): si ya existe se reutiliza. La restricción vive aquí y
/// no en el esquema (la columna `is_savings` admite varias).
class EnsureSavingsAccount {
  final AccountRepository accounts;
  final String ownerId;
  final String vaultId;

  EnsureSavingsAccount({
    required this.accounts,
    required this.ownerId,
    required this.vaultId,
  });

  static const String defaultName = 'Ahorros';

  Future<AccountEntity> call({String currency = Currencies.dop}) async {
    final existing = await accounts.getAccounts();
    final savings = existing
        .where(
          (account) =>
              account.isSavings &&
              !account.isDeleted &&
              account.currency == currency,
        )
        .toList(growable: false);
    if (savings.isNotEmpty) {
      return savings.first;
    }

    final account = AccountEntity(
      id: '',
      remoteId: const Uuid().v4(),
      name: currency == Currencies.dop ? defaultName : 'Ahorros $currency',
      icon: TablerIcons.wallet,
      color: const Color(0xFF7C3AED),
      type: AccountType.bank,
      balance: 0,
      currency: currency,
      isSavings: true,
      isPrivate: false,
      ownerId: ownerId,
      vaultId: vaultId,
    );
    await accounts.saveAccount(account);
    return account;
  }
}
