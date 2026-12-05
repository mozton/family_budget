import 'package:family_budget/features/finance/categories/domain/entities/category_entity.dart';
import 'package:family_budget/features/finance/sync/data/models/reconciliation_result.dart';
import 'package:family_budget/features/finance/sync/data/models/remote_snapshot.dart';
import 'package:family_budget/features/finance/sync/data/models/sync_payload.dart';

abstract class CategoryLocalDataSource {
  Future<List<CategoryEntity>> getCategories();
  Future<CategoryEntity?> getCategory(String id);
  Future<void> saveCategory(CategoryEntity category);
  Future<void> deleteCategory(String id);
  Future<CategoryEntity> updateCategory(CategoryEntity category);

  /// Aplica un snapshot remoto con resolución de conflictos y tombstones.
  Future<ReconciliationResult> applyRemoteCategories(
    RemoteSnapshot<CategoryEntity> snapshot,
  );

  Future<SyncPayload?> readForSync(String remoteId);

  Future<bool> markSynced(String remoteId, int stampMillis);
}
