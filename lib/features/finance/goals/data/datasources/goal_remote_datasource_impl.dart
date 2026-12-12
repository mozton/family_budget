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
      final snapshot = await _goals.get();
      final items = snapshot.docs
          .map((doc) => GoalFirebaseMapper.fromFirebaseMap(doc.data(), doc.id))
          .toList(growable: false);
      return RemoteSnapshot(items, fromCache: snapshot.metadata.isFromCache);
    } catch (e) {
      debugPrint('Error al obtener las metas de Firestore: $e');
      rethrow;
    }
  }
}
