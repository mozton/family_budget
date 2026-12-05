import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:family_budget/features/finance/categories/data/datasources/category_remote_datasource.dart';
import 'package:family_budget/features/finance/categories/data/models/category_firebase_mapper.dart';
import 'package:family_budget/features/finance/categories/domain/entities/category_entity.dart';
import 'package:family_budget/features/finance/sync/data/models/remote_snapshot.dart';
import 'package:flutter/foundation.dart';

class CategoryRemoteDatasourceImpl implements CategoryRemoteDatasource {
  final FirebaseFirestore firestore;
  final String vaultId;
  final String fallbackOwnerId;

  CategoryRemoteDatasourceImpl({
    required this.firestore,
    required this.vaultId,
    required this.fallbackOwnerId,
  });

  CollectionReference<Map<String, dynamic>> get _categories {
    return firestore.collection('vaults').doc(vaultId).collection('categories');
  }

  @override
  Future<void> upsertCategory(CategoryEntity category) async {
    try {
      final documentId = category.remoteId.isNotEmpty
          ? category.remoteId
          : _categories.doc().id;
      await _categories
          .doc(documentId)
          .set(category.toFirebaseMap(vaultId, fallbackOwnerId));
      debugPrint('Categoría sincronizada en Firestore: $documentId');
    } catch (e) {
      debugPrint('Error al guardar la categoría en Firestore: $e');
      throw Exception('Error de Firestore: $e');
    }
  }

  @override
  Future<RemoteSnapshot<CategoryEntity>> fetchCategories() async {
    try {
      final snapshot = await _categories.get();
      final items = snapshot.docs
          .map((doc) {
            return CategoryFirebaseMapper.fromFirebaseMap(doc.data(), doc.id);
          })
          .toList(growable: false);
      return RemoteSnapshot(items, fromCache: snapshot.metadata.isFromCache);
    } catch (e) {
      debugPrint('Error al obtener categorías de Firestore: $e');
      throw Exception('Error de Firestore (Get): $e');
    }
  }
}
