import 'dart:math';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:family_budget/features/auth/domain/entities/app_user.dart';
import 'package:family_budget/features/vault/domain/entities/vault_entity.dart';
import 'package:family_budget/features/vault/domain/repositories/vault_repository.dart';
import 'package:shared_preferences/shared_preferences.dart';

class FirebaseVaultRepository implements VaultRepository {
  final FirebaseFirestore _firestore;

  FirebaseVaultRepository({required FirebaseFirestore firestore})
    : _firestore = firestore;

  static const _inviteAlphabet = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';

  @override
  Stream<VaultsSnapshot> watchUserVaults(String userId) {
    return _firestore
        .collection('vaults')
        .where('memberIds', arrayContains: userId)
        .snapshots(includeMetadataChanges: true)
        .map(
          (snapshot) => VaultsSnapshot(
            vaults: snapshot.docs
                .map((doc) => _fromDocument(doc))
                .toList(growable: false),
            fromCache: snapshot.metadata.isFromCache,
          ),
        );
  }

  @override
  Future<VaultEntity?> getVault(String vaultId) async {
    try {
      final snapshot = await _firestore.collection('vaults').doc(vaultId).get();
      if (!snapshot.exists) {
        return null;
      }
      return _fromDocument(snapshot);
    } on FirebaseException catch (e) {
      throw VaultException(_friendlyMessage(e));
    }
  }

  @override
  Future<VaultEntity> createVault({
    required String name,
    required AppUser owner,
  }) async {
    final trimmedName = name.trim();
    if (trimmedName.isEmpty) {
      throw const VaultException('Escribe un nombre para la bóveda.');
    }

    try {
      final vaultRef = _firestore.collection('vaults').doc();
      final inviteCode = _generateInviteCode();
      final now = FieldValue.serverTimestamp();
      final expiresAt = Timestamp.fromDate(
        DateTime.now().add(const Duration(days: 30)),
      );
      final batch = _firestore.batch();

      batch.set(vaultRef, {
        'name': trimmedName,
        'ownerId': owner.uid,
        'memberIds': [owner.uid],
        'inviteCode': inviteCode,
        'currency': 'DOP',
        'createdAt': now,
        'updatedAt': now,
      });

      batch.set(_firestore.collection('vaultInvites').doc(inviteCode), {
        'vaultId': vaultRef.id,
        'ownerId': owner.uid,
        'createdAt': now,
        'expiresAt': expiresAt,
      });

      batch.set(_firestore.collection('users').doc(owner.uid), {
        'displayName': owner.displayName ?? '',
        'email': owner.email ?? '',
        'photoUrl': owner.photoUrl ?? '',
        'activeVaultId': vaultRef.id,
        'updatedAt': now,
      }, SetOptions(merge: true));

      batch.set(vaultRef.collection('members').doc(owner.uid), {
        'role': 'owner',
        'displayName': owner.displayName ?? '',
        'email': owner.email ?? '',
        'joinedAt': now,
      });

      await batch.commit();
      await _saveActiveVaultId(owner.uid, vaultRef.id);

      return VaultEntity(
        id: vaultRef.id,
        name: trimmedName,
        ownerId: owner.uid,
        memberIds: [owner.uid],
        inviteCode: inviteCode,
        createdAt: DateTime.now(),
      );
    } on FirebaseException catch (e) {
      throw VaultException(_friendlyMessage(e));
    } catch (_) {
      throw const VaultException(
        'No se pudo crear la bóveda. Revisa tu conexión e inténtalo de nuevo.',
      );
    }
  }

  @override
  Future<VaultEntity> joinVault({
    required String code,
    required AppUser user,
  }) async {
    final normalizedCode = code.trim().toUpperCase();
    if (normalizedCode.isEmpty) {
      throw const VaultException('Escribe el código de invitación.');
    }

    try {
      final inviteSnapshot = await _firestore
          .collection('vaultInvites')
          .doc(normalizedCode)
          .get();
      if (!inviteSnapshot.exists) {
        throw const VaultException('El código de invitación no es válido.');
      }

      final invite = inviteSnapshot.data() ?? const <String, dynamic>{};
      final vaultId = invite['vaultId'] as String?;
      final expiresAt = invite['expiresAt'];
      if (vaultId == null || vaultId.isEmpty) {
        throw const VaultException('El código de invitación no es válido.');
      }
      if (expiresAt is Timestamp &&
          expiresAt.toDate().isBefore(DateTime.now())) {
        throw const VaultException('El código de invitación ya expiró.');
      }

      final vaultRef = _firestore.collection('vaults').doc(vaultId);
      final vaultSnapshot = await vaultRef.get();
      if (!vaultSnapshot.exists) {
        throw const VaultException('La bóveda ya no existe.');
      }

      final vault = _fromDocument(vaultSnapshot);
      if (!vault.isMember(user.uid)) {
        final batch = _firestore.batch();
        batch.update(vaultRef, {
          'memberIds': FieldValue.arrayUnion([user.uid]),
          'lastJoinCode': normalizedCode,
          'updatedAt': FieldValue.serverTimestamp(),
        });
        batch.set(vaultRef.collection('members').doc(user.uid), {
          'role': 'member',
          'displayName': user.displayName ?? '',
          'email': user.email ?? '',
          'joinedAt': FieldValue.serverTimestamp(),
        });
        batch.set(_firestore.collection('users').doc(user.uid), {
          'displayName': user.displayName ?? '',
          'email': user.email ?? '',
          'photoUrl': user.photoUrl ?? '',
          'activeVaultId': vaultId,
          'updatedAt': FieldValue.serverTimestamp(),
        }, SetOptions(merge: true));
        await batch.commit();
      }

      await _saveActiveVaultId(user.uid, vaultId);
      final updated = await vaultRef.get();
      return _fromDocument(updated);
    } on VaultException {
      rethrow;
    } on FirebaseException catch (e) {
      throw VaultException(_friendlyMessage(e));
    } catch (_) {
      throw const VaultException(
        'No se pudo unir a la bóveda. Revisa el código e inténtalo de nuevo.',
      );
    }
  }

  @override
  Future<void> setActiveVaultId({
    required String userId,
    required String vaultId,
  }) async {
    await _saveActiveVaultId(userId, vaultId);
    try {
      await _firestore.collection('users').doc(userId).set({
        'activeVaultId': vaultId,
        'updatedAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));
    } on FirebaseException catch (e) {
      throw VaultException(_friendlyMessage(e));
    }
  }

  @override
  Future<String?> getActiveVaultId(String userId) async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_activeVaultKey(userId));
  }

  @override
  Future<void> forgetActiveVault(String userId) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_activeVaultKey(userId));
  }

  Future<void> _saveActiveVaultId(String userId, String vaultId) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_activeVaultKey(userId), vaultId);
  }

  String _activeVaultKey(String userId) => 'active_vault_$userId';

  VaultEntity _fromDocument(DocumentSnapshot<Map<String, dynamic>> document) {
    final data = document.data() ?? const <String, dynamic>{};
    final createdAt = data['createdAt'];
    return VaultEntity.fromMap(document.id, {
      ...data,
      if (createdAt is Timestamp) 'createdAt': createdAt.toDate(),
    });
  }

  String _generateInviteCode() {
    final random = Random.secure();
    return List<String>.generate(
      8,
      (_) => _inviteAlphabet[random.nextInt(_inviteAlphabet.length)],
    ).join();
  }

  String _friendlyMessage(FirebaseException error) {
    switch (error.code) {
      case 'permission-denied':
        return 'No tienes permiso para realizar esta acción.';
      case 'unavailable':
        return 'No hay conexión con el servidor. Inténtalo de nuevo.';
      case 'not-found':
        return 'La bóveda o el código ya no existe.';
      case 'failed-precondition':
        return 'La operación no está disponible en este momento.';
      default:
        return 'Ocurrió un error con la bóveda. Inténtalo de nuevo.';
    }
  }
}
