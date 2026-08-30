import 'package:family_budget/features/finance/categories/domain/entities/category_entity.dart';

abstract class CategoryLocalDataSource {
  Future<List<CategoryEntity>> getCategories();
  Future<CategoryEntity?> getCategory(String id);
  Future<void> saveCategory(CategoryEntity category);
  Future<void> deleteCategory(String id);
  Future<CategoryEntity> updateCategory(CategoryEntity category);
}
