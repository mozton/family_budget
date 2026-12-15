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
      // Dos consultas (compartidas + propias), igual que cuentas y movimientos.
      final shared = await _categories
          .where('isPrivate', isEqualTo: false)
          .get();
      final own = fallbackOwnerId.isEmpty
          ? null
          : await _categories
                .where('ownerId', isEqualTo: fallbackOwnerId)
                .get();
      final documents = <String, DocumentSnapshot<Map<String, dynamic>>>{
        for (final doc in shared.docs) doc.id: doc,
        for (final doc in own?.docs ?? const []) doc.id: doc,
      };
      final items = documents.values
          .map(
            (doc) => CategoryFirebaseMapper.fromFirebaseMap(
              doc.data()!,
              doc.id,
            ),
          )
          .toList(growable: false);
      final fromCache =
          shared.metadata.isFromCache &&
          (own == null || own.metadata.isFromCache);
      return RemoteSnapshot(items, fromCache: fromCache);
    } catch (e) {
      debugPrint('Error al obtener categorías de Firestore: $e');
      throw Exception('Error de Firestore (Get): $e');
    }
  }
}
