import 'package:family_budget/features/finance/accounts/domain/entities/account_entity.dart';
import 'package:family_budget/features/finance/accounts/domain/repositories/account_repository.dart';
import 'package:flutter/material.dart';
import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:uuid/uuid.dart';

/// Devuelve la cuenta donde se guarda el ahorro de las metas, creándola la
/// primera vez.
///
/// Hoy hay **una** cuenta de ahorro por bóveda: si ya existe se reutiliza. La
/// restricción vive aquí y no en el esquema (la columna `is_savings` admite
/// varias), así que abrir la puerta a varias cuentas es cambiar este caso de
/// uso, sin migrar datos.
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

  Future<AccountEntity> call() async {
    final existing = await accounts.getAccounts();
    final savings = existing
        .where((account) => account.isSavings && !account.isDeleted)
        .toList(growable: false);
    if (savings.isNotEmpty) {
      return savings.first;
    }

    final account = AccountEntity(
      id: '',
      remoteId: const Uuid().v4(),
      name: defaultName,
      icon: TablerIcons.wallet,
      color: const Color(0xFF7C3AED),
      type: AccountType.bank,
      balance: 0,
      isSavings: true,
      isPrivate: false,
      ownerId: ownerId,
      vaultId: vaultId,
    );
    await accounts.saveAccount(account);
    return account;
  }
}
