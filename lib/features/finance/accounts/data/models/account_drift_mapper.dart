import 'package:drift/drift.dart' as drift;
import 'package:flutter/material.dart';
import 'package:uuid/uuid.dart';
import 'package:family_budget/core/database/app_database.dart';
import 'package:family_budget/features/finance/accounts/domain/entities/account_entity.dart';

extension AccountDataMapper on AccountData {
  AccountEntity toEntity() {
    return AccountEntity(
      id: id.toString(),
      remoteId: remoteId ?? const Uuid().v4(),
      name: name,
      icon: IconData(
        iconCodePoint,
        fontFamily: "tabler-icons",
        fontPackage: "flutter_tabler_icons",
      ),
      color: Color(colorValue),
      type: AccountType.values[type],
      balance: balance,
      isPrivate: isPrivate,
      ownerId: ownerId,
      vaultId: vaultId,
    );
  }
}

extension AccountEntityMapper on AccountEntity {
  AccountsCompanion toCompanion() {
    final parsedId = int.tryParse(id);
    return AccountsCompanion.insert(
      id: parsedId != null ? drift.Value(parsedId) : const drift.Value.absent(),
      remoteId: drift.Value(remoteId),
      name: name,
      iconCodePoint: icon.codePoint,
      colorValue: color.value,
      type: type.index,
      balance: drift.Value(balance),
      isPrivate: drift.Value(isPrivate),
      date: DateTime.now(),
      ownerId: ownerId,
      vaultId: drift.Value(vaultId ?? ''),
    );
  }
}
