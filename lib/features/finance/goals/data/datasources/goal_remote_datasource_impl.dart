import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:family_budget/features/finance/goals/data/datasources/goal_remote_datasource.dart';
import 'package:family_budget/features/finance/goals/data/models/goal_firebase_mapper.dart';
import 'package:family_budget/features/finance/goals/domain/entities/goal_entity.dart';
import 'package:family_budget/features/finance/sync/data/models/remote_snapshot.dart';
import 'package:flutter/foundation.dart';

class GoalRemoteDatasourceImpl implements GoalRemoteDatasource {
  final FirebaseFirestore firestore;
  final String vaultId;
  final String fallbackOwnerId;

  GoalRemoteDatasourceImpl({
    required this.firestore,
    required this.vaultId,
    required this.fallbackOwnerId,
  });

  CollectionReference<Map<String, dynamic>> get _goals {
    return firestore.collection('vaults').doc(vaultId).collection('goals');
  }

  @override
  Future<void> upsertGoal(GoalEntity goal) async {
    try {
      final documentId = goal.remoteId.isNotEmpty
          ? goal.remoteId
          : _goals.doc().id;
      await _goals
          .doc(documentId)
          .set(goal.toFirebaseMap(vaultId, fallbackOwnerId));
      debugPrint('Meta sincronizada en Firestore: $documentId');
    } catch (e) {
      debugPrint('Error al guardar la meta en Firestore: $e');
      throw Exception('Error de Firestore: $e');
    }
  }

  @override
  Future<RemoteSnapshot<GoalEntity>> fetchGoals() async {
    try {
      // Mismas dos consultas que los movimientos, y por la misma razón: las
      // reglas no filtran, niegan la consulta que podría devolver documentos
      // ajenos. Si la pareja tiene una meta privada, un `get()` sin filtros
      // falla entero (permission-denied) y no se sincroniza nada.
      final shared = await _goals.where('isPrivate', isEqualTo: false).get();
      final own = fallbackOwnerId.isEmpty
          ? null
          : await _goals
                .where('ownerId', isEqualTo: fallbackOwnerId)
                .get();

      final documents = <String, DocumentSnapshot<Map<String, dynamic>>>{
        for (final doc in shared.docs) doc.id: doc,
        for (final doc in own?.docs ?? const []) doc.id: doc,
      };

      final items = documents.values
          .map((doc) => GoalFirebaseMapper.fromFirebaseMap(doc.data()!, doc.id))
          .toList(growable: false);

      final fromCache =
          shared.metadata.isFromCache &&
          (own == null || own.metadata.isFromCache);
      return RemoteSnapshot(items, fromCache: fromCache);
    } catch (e) {
      debugPrint('Error al obtener las metas de Firestore: $e');
      rethrow;
    }
  }
}
