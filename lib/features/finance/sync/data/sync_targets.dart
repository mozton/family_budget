import 'package:family_budget/features/finance/accounts/data/datasources/account_local_datasource.dart';
import 'package:family_budget/features/finance/accounts/data/datasources/account_remote_datasource.dart';
import 'package:family_budget/features/finance/accounts/domain/entities/account_entity.dart';
import 'package:family_budget/features/finance/categories/data/datasources/category_local_datasource.dart';
import 'package:family_budget/features/finance/categories/data/datasources/category_remote_datasource.dart';
import 'package:family_budget/features/finance/goals/data/datasources/goal_local_datasource.dart';
import 'package:family_budget/features/finance/goals/data/datasources/goal_remote_datasource.dart';
import 'package:family_budget/features/finance/goals/domain/entities/goal_entity.dart';
import 'package:family_budget/features/finance/categories/domain/entities/category_entity.dart';
import 'package:family_budget/features/finance/sync/data/models/outbox_table.dart';
import 'package:family_budget/features/finance/sync/data/models/sync_payload.dart';
import 'package:family_budget/features/finance/sync/data/sync_target.dart';
import 'package:family_budget/features/finance/transactions/data/datasources/transaction_local_datasource.dart';
import 'package:family_budget/features/finance/transactions/data/datasources/transaction_remote_datasource.dart';
import 'package:family_budget/features/finance/transactions/domain/entities/transaction_entity.dart';

class AccountSyncTarget implements SyncTarget {
  final AccountLocalDataSource local;
  final AccountRemoteDataSource remote;

  const AccountSyncTarget({required this.local, required this.remote});

  @override
  OutboxEntityType get entityType => OutboxEntityType.account;

  @override
  Future<SyncPayload?> readForSync(String remoteId) =>
      local.readForSync(remoteId);

  @override
  Future<bool> markSynced(String remoteId, int stampMillis) =>
      local.markSynced(remoteId, stampMillis);

  @override
  Future<void> push(SyncPayload payload) {
    final entity = payload.entity;
    if (entity is! AccountEntity) {
      throw StateError('Payload de cuenta inválido: ${entity.runtimeType}');
    }
    return remote.upsertAccount(entity);
  }
}

class CategorySyncTarget implements SyncTarget {
  final CategoryLocalDataSource local;
  final CategoryRemoteDatasource remote;

  const CategorySyncTarget({required this.local, required this.remote});

  @override
  OutboxEntityType get entityType => OutboxEntityType.category;

  @override
  Future<SyncPayload?> readForSync(String remoteId) =>
      local.readForSync(remoteId);

  @override
  Future<bool> markSynced(String remoteId, int stampMillis) =>
      local.markSynced(remoteId, stampMillis);

  @override
  Future<void> push(SyncPayload payload) {
    final entity = payload.entity;
    if (entity is! CategoryEntity) {
      throw StateError('Payload de categoría inválido: ${entity.runtimeType}');
    }
    return remote.upsertCategory(entity);
  }
}

class TransactionSyncTarget implements SyncTarget {
  final TransactionLocalDataSource local;
  final TransactionRemoteDataSource remote;

  const TransactionSyncTarget({required this.local, required this.remote});

  @override
  OutboxEntityType get entityType => OutboxEntityType.transaction;

  @override
  Future<SyncPayload?> readForSync(String remoteId) =>
      local.readForSync(remoteId);

  @override
  Future<bool> markSynced(String remoteId, int stampMillis) =>
      local.markSynced(remoteId, stampMillis);

  @override
  Future<void> push(SyncPayload payload) {
    final entity = payload.entity;
    if (entity is! TransactionEntity) {
      throw StateError('Payload de movimiento inválido: ${entity.runtimeType}');
    }
    return remote.upsertTransaction(entity);
  }
}

class GoalSyncTarget implements SyncTarget {
  final GoalLocalDataSource local;
  final GoalRemoteDatasource remote;

  const GoalSyncTarget({required this.local, required this.remote});

  @override
  OutboxEntityType get entityType => OutboxEntityType.goal;

  @override
  Future<SyncPayload?> readForSync(String remoteId) =>
      local.readForSync(remoteId);

  @override
  Future<bool> markSynced(String remoteId, int stampMillis) =>
      local.markSynced(remoteId, stampMillis);

  @override
  Future<void> push(SyncPayload payload) {
    final entity = payload.entity;
    if (entity is! GoalEntity) {
      throw StateError('Payload de meta inválido: ${entity.runtimeType}');
    }
    return remote.upsertGoal(entity);
  }
}
