import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:family_budget/features/finance/sync/data/models/remote_snapshot.dart';
import 'package:family_budget/features/finance/transactions/data/datasources/transaction_remote_datasource.dart';
import 'package:family_budget/features/finance/transactions/data/models/transaction_firebase_mapper.dart';
import 'package:family_budget/features/finance/transactions/domain/entities/transaction_entity.dart';
import 'package:flutter/foundation.dart';

class TransactionRemoteDatasourceImpl implements TransactionRemoteDataSource {
  final FirebaseFirestore firestore;
  final String vaultId;
  final String ownerId;

  TransactionRemoteDatasourceImpl({
    required this.firestore,
    required this.vaultId,
    required this.ownerId,
  });

  CollectionReference<Map<String, dynamic>> get _transactions {
    return firestore
        .collection('vaults')
        .doc(vaultId)
        .collection('transactions');
  }

  @override
  Future<void> upsertTransaction(TransactionEntity transaction) async {
    try {
      final documentId = transaction.remoteId.isNotEmpty
          ? transaction.remoteId
          : _transactions.doc().id;
      await _transactions
          .doc(documentId)
          .set(transaction.toFirebaseMap(vaultId, ownerId));
      debugPrint('Transacción sincronizada en Firestore: $documentId');
    } catch (e) {
      debugPrint('Error al guardar la transacción en Firestore: $e');
      throw Exception('Error de Firestore: $e');
    }
  }

  @override
  Future<RemoteSnapshot<TransactionEntity>> fetchTransactions() async {
    try {
      // La unión de estas dos consultas es exactamente el conjunto visible:
      // todo lo compartido más lo privado del usuario actual.
      final shared = await _transactions
          .where('isPrivate', isEqualTo: false)
          .get();
      final own = ownerId.isEmpty
          ? null
          : await _transactions.where('ownerId', isEqualTo: ownerId).get();

      final documents = <String, QueryDocumentSnapshot<Map<String, dynamic>>>{
        for (final doc in shared.docs) doc.id: doc,
        for (final doc in own?.docs ?? const []) doc.id: doc,
      };

      final items = documents.values
          .map((doc) {
            return TransactionFirebaseMapper.fromFirebaseMap(
              doc.data(),
              doc.id,
            );
          })
          .toList(growable: false);

      return RemoteSnapshot(
        items,
        fromCache:
            shared.metadata.isFromCache || (own?.metadata.isFromCache ?? false),
      );
    } catch (e) {
      debugPrint('Error al obtener transacciones de Firestore: $e');
      throw Exception('Error de Firestore (Get): $e');
    }
  }
}
