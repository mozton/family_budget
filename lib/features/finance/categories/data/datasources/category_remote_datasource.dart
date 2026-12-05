import 'package:family_budget/features/finance/categories/domain/entities/category_entity.dart';
import 'package:family_budget/features/finance/sync/data/models/remote_snapshot.dart';

abstract class CategoryRemoteDatasource {
  /// Publica el estado actual de la categoría (o su tombstone).
  Future<void> upsertCategory(CategoryEntity category);

  /// Descarga la colección completa con metadatos de origen.
  Future<RemoteSnapshot<CategoryEntity>> fetchCategories();
}
