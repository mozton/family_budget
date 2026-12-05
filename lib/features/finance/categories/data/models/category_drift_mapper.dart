import 'package:drift/drift.dart' as drift;
import 'package:flutter/material.dart';
import 'package:uuid/uuid.dart';
import 'package:family_budget/core/database/app_database.dart';
import 'package:family_budget/core/database/sync_columns.dart';
import 'package:family_budget/features/finance/categories/domain/entities/category_entity.dart';

extension CategoryDataMapper on CategoryData {
  CategoryEntity toEntity() {
    return CategoryEntity(
      id: id.toString(),
      remoteId: remoteId ?? const Uuid().v4(),
      name: name,
      icon: IconData(
        iconCodePoint,
        fontFamily: "tabler-icons",
        fontPackage: "flutter_tabler_icons",
      ),
      color: Color(colorValue),
      type: CategoryType.values[type],
      currentAmount: currentAmount,
      targetAmount: targetAmount,
      isPrivate: isPrivate,
      ownerId: ownerId,
      vaultId: vaultId,
      updatedAt: fromEpochMillis(updatedAt),
      deletedAt: deletedAt == null ? null : fromEpochMillis(deletedAt!),
    );
  }
}

extension CategoryEntityMapper on CategoryEntity {
  /// Ver [AccountEntityMapper.toCompanion] para el criterio de los metadatos.
  CategoriesCompanion toCompanion({
    required SyncStatus syncStatus,
    required int updatedAtMillis,
  }) {
    final parsedId = int.tryParse(id);
    return CategoriesCompanion.insert(
      id: parsedId != null ? drift.Value(parsedId) : const drift.Value.absent(),
      remoteId: drift.Value(remoteId),
      name: name,
      iconCodePoint: icon.codePoint,
      colorValue: color?.toARGB32() ?? 0xFF9E9E9E,
      type: type?.index ?? CategoryType.expense.index,
      currentAmount: drift.Value(currentAmount),
      targetAmount: drift.Value(targetAmount ?? 0.0),
      date: DateTime.now(),
      isPrivate: drift.Value(isPrivate),
      ownerId: ownerId,
      vaultId: drift.Value(vaultId ?? ''),
      updatedAt: drift.Value(updatedAtMillis),
      deletedAt: drift.Value(
        deletedAt == null ? null : epochMillis(deletedAt!),
      ),
      syncStatus: drift.Value(syncStatus),
    );
  }
}
