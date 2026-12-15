import 'package:family_budget/core/utils/app_icons.dart';
import 'package:family_budget/core/utils/firestore_dates.dart';
import 'package:family_budget/features/finance/accounts/domain/entities/account_entity.dart';
import 'package:flutter/material.dart';

extension AccountFirebaseMapper on AccountEntity {
  Map<String, dynamic> toFirebaseMap(
    String fallbackVaultId,
    String fallbackOwnerId,
  ) {
    return {
      'remoteId': remoteId,
      'vaultId': vaultId ?? fallbackVaultId,
      'ownerId': ownerId.isNotEmpty ? ownerId : fallbackOwnerId,
      'name': name,
      'iconCode': icon.codePoint,
      'colorHex': color.toARGB32().toRadixString(16),
      'balance': balance,
      'usdBalance': usdBalance,
      'currency': currency,
      'type': type.name,
      'isSavings': isSavings,
      'isPrivate': isPrivate,
      'updatedAt': serializeRemoteDate(updatedAt ?? DateTime.now().toUtc()),
      'deletedAt': serializeRemoteDate(deletedAt),
    };
  }

  static AccountEntity fromFirebaseMap(Map<String, dynamic> map, String docId) {
    return AccountEntity(
      id: map['id'] ?? '',
      remoteId: map['remoteId'] ?? docId,
      vaultId: map['vaultId'],
      ownerId: map['ownerId'] ?? '',
      name: map['name'] ?? 'Cuenta sin nombre',
      icon: AppIcons.fromCodePoint(map['iconCode'] as int?),
      color: Color(int.parse(map['colorHex'] ?? 'FF9E9E9E', radix: 16)),
      balance: (map['balance'] ?? 0).toDouble(),
      usdBalance: (map['usdBalance'] as num?)?.toDouble() ?? 0,
      currency: (map['currency'] as String?) ?? 'DOP',
      type: AccountType.values.firstWhere(
        (e) => e.name == map['type'],
        orElse: () => AccountType.cash,
      ),
      isSavings: map['isSavings'] ?? false,
      isPrivate: map['isPrivate'] ?? false,
      updatedAt: parseRemoteDate(map['updatedAt']),
      deletedAt: parseRemoteDate(map['deletedAt']),
    );
  }
}
