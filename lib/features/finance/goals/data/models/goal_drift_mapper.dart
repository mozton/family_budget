import 'package:drift/drift.dart' as drift;
import 'package:family_budget/core/database/app_database.dart';
import 'package:family_budget/core/database/sync_columns.dart';
import 'package:family_budget/core/utils/app_icons.dart';
import 'package:family_budget/features/finance/goals/domain/entities/goal_entity.dart';
import 'package:flutter/material.dart';
import 'package:uuid/uuid.dart';

extension GoalDataMapper on GoalData {
  /// [savedAmount] lo aporta el datasource: es un dato calculado a partir de
  /// los movimientos etiquetados, no una columna.
  GoalEntity toEntity({double savedAmount = 0}) {
    return GoalEntity(
      id: id.toString(),
      remoteId: remoteId ?? const Uuid().v4(),
      name: name,
      targetAmount: targetAmount,
      targetDate: targetDate,
      // Instancia const del catálogo: el release necesita `const IconData`
      // para poder hacer tree-shaking del font.
      icon: AppIcons.fromCodePoint(iconCodePoint),
      color: Color(colorValue),
      isArchived: isArchived,
      isPrivate: isPrivate,
      currency: currency,
      ownerId: ownerId,
      vaultId: vaultId,
      updatedAt: fromEpochMillis(updatedAt),
      deletedAt: deletedAt == null ? null : fromEpochMillis(deletedAt!),
      savedAmount: savedAmount,
    );
  }
}

extension GoalEntityMapper on GoalEntity {
  /// Construye el companion de la fila.
  ///
  /// [syncStatus] y [updatedAtMillis] los decide el datasource: un cambio del
  /// usuario se marca como pendiente con un sello nuevo, mientras que una fila
  /// que llega del remoto se guarda como sincronizada con el sello remoto.
  GoalsCompanion toCompanion({
    required SyncStatus syncStatus,
    required int updatedAtMillis,
  }) {
    final parsedId = int.tryParse(id);
    return GoalsCompanion.insert(
      id: parsedId != null
          ? drift.Value(parsedId)
          : const drift.Value.absent(),
      remoteId: drift.Value(remoteId),
      name: name,
      targetAmount: targetAmount,
      targetDate: drift.Value(targetDate),
      iconCodePoint: icon.codePoint,
      colorValue: color?.toARGB32() ?? 0xFF7C3AED,
      isArchived: drift.Value(isArchived),
      isPrivate: drift.Value(isPrivate),
      currency: drift.Value(currency),
      ownerId: ownerId,
      vaultId: drift.Value(vaultId ?? ''),
      date: DateTime.now(),
      updatedAt: drift.Value(updatedAtMillis),
      deletedAt: drift.Value(
        deletedAt == null ? null : epochMillis(deletedAt!),
      ),
      syncStatus: drift.Value(syncStatus),
    );
  }
}
