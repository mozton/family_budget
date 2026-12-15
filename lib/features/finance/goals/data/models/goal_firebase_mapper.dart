import 'package:family_budget/core/utils/app_icons.dart';
import 'package:family_budget/core/utils/firestore_dates.dart';
import 'package:family_budget/features/finance/goals/domain/entities/goal_entity.dart';
import 'package:flutter/material.dart';

extension GoalFirebaseMapper on GoalEntity {
  Map<String, dynamic> toFirebaseMap(
    String fallbackVaultId,
    String fallbackOwnerId,
  ) {
    return {
      'remoteId': remoteId,
      'vaultId': vaultId ?? fallbackVaultId,
      'ownerId': ownerId.isNotEmpty ? ownerId : fallbackOwnerId,
      'name': name,
      'targetAmount': targetAmount,
      'targetDate': serializeRemoteDate(targetDate),
      'iconCode': icon.codePoint,
      'colorValue': color?.toARGB32() ?? 0xFF7C3AED,
      'isArchived': isArchived,
      'isPrivate': isPrivate,
      'currency': currency,
      'updatedAt': serializeRemoteDate(updatedAt ?? DateTime.now().toUtc()),
      'deletedAt': serializeRemoteDate(deletedAt),
    };
  }

  static GoalEntity fromFirebaseMap(Map<String, dynamic> map, String docId) {
    return GoalEntity(
      id: map['id']?.toString() ?? '',
      remoteId: map['remoteId'] as String? ?? docId,
      vaultId: map['vaultId'] as String?,
      ownerId: map['ownerId'] as String? ?? '',
      name: map['name'] as String? ?? 'Meta sin nombre',
      targetAmount: (map['targetAmount'] as num?)?.toDouble() ?? 0,
      targetDate: parseRemoteDate(map['targetDate']),
      icon: AppIcons.fromCodePoint(map['iconCode'] as int?),
      color: map['colorValue'] == null
          ? null
          : Color(map['colorValue'] as int),
      isArchived: map['isArchived'] as bool? ?? false,
      isPrivate: map['isPrivate'] as bool? ?? false,
      currency: (map['currency'] as String?) ?? 'DOP',
      updatedAt: parseRemoteDate(map['updatedAt']),
      deletedAt: parseRemoteDate(map['deletedAt']),
    );
  }
}
