import 'package:drift/drift.dart';
import 'package:family_budget/core/database/app_database.dart';
import 'package:family_budget/features/finance/categories/data/datasources/category_local_datasource.dart';
import 'package:family_budget/features/finance/categories/data/models/category_drift_mapper.dart';
import 'package:family_budget/features/finance/categories/domain/entities/category_entity.dart';

class CategoryLocalDataSourceImpl implements CategoryLocalDataSource {
  final AppDatabase database;

  CategoryLocalDataSourceImpl({required this.database});

  @override
  Future<List<CategoryEntity>> getCategories() async {
    final list = await database.select(database.categories).get();
    return list.map((e) => e.toEntity()).toList();
  }

  @override
  Future<void> deleteCategory(String id) async {
    final parsedId = int.tryParse(id);
    if (parsedId != null) {
      await (database.delete(
        database.categories,
      )..where((t) => t.id.equals(parsedId))).go();
    } else {
      await (database.delete(
        database.categories,
      )..where((t) => t.remoteId.equals(id))).go();
    }
  }

  @override
  Future<CategoryEntity?> getCategory(String id) async {
    final parsedId = int.tryParse(id);
    CategoryData? categoryData;
    if (parsedId != null) {
      categoryData = await (database.select(
        database.categories,
      )..where((t) => t.id.equals(parsedId))).getSingleOrNull();
    } else {
      categoryData = await (database.select(
        database.categories,
      )..where((t) => t.remoteId.equals(id))).getSingleOrNull();
    }
    return categoryData?.toEntity();
  }

  @override
  Future<void> saveCategory(CategoryEntity category) async {
    await database
        .into(database.categories)
        .insert(category.toCompanion(), mode: InsertMode.insertOrReplace);
  }

  @override
  Future<CategoryEntity> updateCategory(CategoryEntity category) async {
    final parsedId = int.tryParse(category.id);
    if (parsedId != null) {
      await (database.update(
        database.categories,
      )..where((t) => t.id.equals(parsedId))).write(category.toCompanion());
    } else {
      await (database.update(database.categories)
            ..where((t) => t.remoteId.equals(category.remoteId)))
          .write(category.toCompanion());
    }
    return category;
  }
}
