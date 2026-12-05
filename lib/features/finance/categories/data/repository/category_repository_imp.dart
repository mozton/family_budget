import 'package:family_budget/features/finance/categories/data/datasources/category_local_datasource.dart';
import 'package:family_budget/features/finance/categories/data/datasources/category_remote_datasource.dart';
import 'package:family_budget/features/finance/categories/domain/entities/category_entity.dart';
import 'package:family_budget/features/finance/categories/domain/repositories/category_reposiroty.dart';
import 'package:family_budget/features/finance/sync/data/sync_engine.dart';
import 'package:flutter/foundation.dart';

class CategoryRepositoryImpl implements CategoryRepository {
  final CategoryLocalDataSource categoryLocalDataSource;
  final CategoryRemoteDatasource categoryRemoteDatasource;
  final SyncEngine? syncEngine;

  /// El vaultId del grupo/familia al que pertenece el usuario actual.
  final String vaultId;

  CategoryRepositoryImpl({
    required this.categoryLocalDataSource,
    required this.categoryRemoteDatasource,
    required this.vaultId,
    this.syncEngine,
  });

  @override
  Future<List<CategoryEntity>> getCategories() async {
    if (vaultId.isNotEmpty) {
      try {
        final snapshot = await categoryRemoteDatasource.fetchCategories();
        final result = await categoryLocalDataSource.applyRemoteCategories(
          snapshot,
        );
        debugPrint('Categorías reconciliadas: $result');
      } catch (e) {
        debugPrint('No se pudo sincronizar categorías desde Firestore: $e');
      }
    }
    return categoryLocalDataSource.getCategories();
  }

  @override
  Future<void> saveCategory(CategoryEntity category) async {
    await categoryLocalDataSource.saveCategory(category);
    _requestSync();
  }

  @override
  Future<void> deleteCategory(String id) async {
    await categoryLocalDataSource.deleteCategory(id);
    _requestSync();
  }

  @override
  Future<CategoryEntity> updateCategory(CategoryEntity category) async {
    final updated = await categoryLocalDataSource.updateCategory(category);
    _requestSync();
    return updated;
  }

  void _requestSync() {
    try {
      syncEngine?.requestSync();
    } catch (e) {
      debugPrint('No se pudo programar la sincronización: $e');
    }
  }
}
