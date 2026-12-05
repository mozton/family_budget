import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:family_budget/features/finance/accounts/data/datasources/account_remote_datasource.dart';
import 'package:family_budget/features/finance/accounts/data/models/account_firebase_mapper.dart';
import 'package:family_budget/features/finance/accounts/domain/entities/account_entity.dart';
import 'package:family_budget/features/finance/sync/data/models/remote_snapshot.dart';
import 'package:flutter/foundation.dart';

class AccountRemoteDataSourceImpl implements AccountRemoteDataSource {
  final FirebaseFirestore firestore;
  final String vaultId;
  final String ownerId;

  AccountRemoteDataSourceImpl({
    required this.firestore,
    required this.vaultId,
    this.ownerId = '',
  });

  CollectionReference<Map<String, dynamic>> get _accounts {
    return firestore.collection('vaults').doc(vaultId).collection('accounts');
  }

  @override
  Future<void> upsertAccount(AccountEntity account) async {
    try {
      final documentId = account.remoteId.isNotEmpty
          ? account.remoteId
          : _accounts.doc().id;
      await _accounts
          .doc(documentId)
          .set(account.toFirebaseMap(vaultId, ownerId));
      debugPrint('Cuenta sincronizada en Firestore: $documentId');
    } catch (e) {
      debugPrint('Error al guardar la cuenta en Firestore: $e');
      throw Exception('Error de Firestore: $e');
    }
  }

  @override
  Future<RemoteSnapshot<AccountEntity>> fetchAccounts() async {
    try {
      final snapshot = await _accounts.get();
      final items = snapshot.docs
          .map((doc) {
            return AccountFirebaseMapper.fromFirebaseMap(doc.data(), doc.id);
          })
          .toList(growable: false);
      return RemoteSnapshot(items, fromCache: snapshot.metadata.isFromCache);
    } catch (e) {
      debugPrint('Error al obtener cuentas de Firestore: $e');
      throw Exception('Error de Firestore (Get): $e');
    }
  }
}
