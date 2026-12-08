import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:family_budget/core/database/app_database.dart';
import 'package:family_budget/features/profile/domain/repositories/account_deletion_repository.dart';
import 'package:family_budget/features/vault/domain/repositories/vault_repository.dart';
import 'package:family_budget/features/vault/domain/services/vault_exit_policy.dart';
import 'package:flutter/foundation.dart';

/// Borrado real de la cuenta: datos remotos, caché local y cuenta de Firebase.
///
/// El orden importa y no es casual:
/// 1. reautenticación — demuestra que quien borra es el dueño de la cuenta y
///    habilita `User.delete()` (Firebase exige una sesión reciente);
/// 2. datos en Firestore — se borran **antes** de la cuenta porque las reglas
///    exigen sesión activa; si algo falla aquí, la cuenta sigue existiendo y el
///    usuario puede reintentar;
/// 3. caché local — el dispositivo también guarda datos suyos;
/// 4. cuenta de autenticación — al final, porque `authStateChanges()` expulsa
///    al usuario de la app y ya no habría forma de autenticarse para limpiar.
class FirebaseAccountDeletionRepository implements AccountDeletionRepository {
  final FirebaseAuth _auth;
  final FirebaseFirestore _firestore;
  final AppDatabase _database;
  final VaultRepository _vaultRepository;

  FirebaseAccountDeletionRepository({
    required FirebaseAuth auth,
    required FirebaseFirestore firestore,
    required AppDatabase database,
    required VaultRepository vaultRepository,
  }) : _auth = auth,
       _firestore = firestore,
       _database = database,
       _vaultRepository = vaultRepository;

  /// Firestore admite 500 escrituras por batch; dejamos margen para crecer.
  static const _maxWritesPerBatch = 400;

  /// Subcolecciones de una bóveda que se vacían cuando la bóveda desaparece.
  static const _vaultCollections = ['transactions', 'accounts', 'categories'];

  /// Identificador del proveedor de correo/contraseña en Firebase Auth.
  static const _passwordProviderId = 'password';

  @override
  Future<void> deleteAccount({required String password}) async {
    final user = _auth.currentUser;
    if (user == null) {
      throw const AccountDeletionException('No hay una sesión activa.');
    }
    if (password.isEmpty) {
      throw const AccountDeletionException(
        'Escribe tu contraseña para confirmar.',
      );
    }

    await _reauthenticate(user, password);
    final uid = user.uid;

    try {
      await _deleteRemoteData(uid);
    } on FirebaseException catch (error) {
      debugPrint('Borrado de cuenta: fallo en Firestore (${error.code})');
      throw AccountDeletionException(_friendlyFirestoreMessage(error));
    }

    await _database.clearLocalCache();
    await _vaultRepository.forgetActiveVault(uid);

    try {
      await user.delete();
      debugPrint('Borrado de cuenta: cuenta de Firebase eliminada ($uid)');
    } on FirebaseAuthException catch (error) {
      throw AccountDeletionException(_friendlyAuthMessage(error));
    }
  }

  // ---------------------------------------------------------------
  // Servidor
  // ---------------------------------------------------------------

  Future<void> _deleteRemoteData(String uid) async {
    final vaults = await _firestore
        .collection('vaults')
        .where('memberIds', arrayContains: uid)
        .get();

    for (final vault in vaults.docs) {
      await _detachFromVault(vault, uid);
    }

    // Las invitaciones que creó llevan su uid y dejan códigos vivos apuntando
    // a bóvedas ajenas: se van con la cuenta.
    final invites = await _firestore
        .collection('vaultInvites')
        .where('ownerId', isEqualTo: uid)
        .get();
    await _deleteAll(invites.docs.map((doc) => doc.reference));

    await _firestore.collection('users').doc(uid).delete();
  }

  Future<void> _detachFromVault(
    DocumentSnapshot<Map<String, dynamic>> vault,
    String uid,
  ) async {
    final data = vault.data() ?? const <String, dynamic>{};
    final ownerId = (data['ownerId'] as String?) ?? '';
    final memberIds = (data['memberIds'] as List<dynamic>? ?? const <dynamic>[])
        .whereType<String>()
        .toList(growable: false);
    final vaultRef = vault.reference;

    final decision = decideVaultExit(
      userId: uid,
      ownerId: ownerId,
      memberIds: memberIds,
    );

    switch (decision.action) {
      case VaultExitAction.deleteVault:
        // Nadie queda en la bóveda: se borra entera, con sus movimientos.
        await _deleteVault(vaultRef);
        break;

      case VaultExitAction.transferOwnership:
        await _deleteOwnPrivateTransactions(vaultRef, uid);
        await _transferOwnership(vaultRef, uid, decision.newOwnerId!);
        break;

      case VaultExitAction.leaveVault:
        await _deleteOwnPrivateTransactions(vaultRef, uid);
        await _leaveVault(vaultRef, uid);
        break;
    }
  }

  /// Borra los movimientos que solo el usuario podía ver.
  ///
  /// Al salir de la bóveda esas filas quedarían huérfanas (nadie, ni el dueño,
  /// puede leer un movimiento privado ajeno), así que son datos personales que
  /// hay que eliminar. Los movimientos compartidos se quedan: son del hogar.
  Future<void> _deleteOwnPrivateTransactions(
    DocumentReference<Map<String, dynamic>> vaultRef,
    String uid,
  ) async {
    // Se filtra por `ownerId` en la consulta (índice automático de un campo) y
    // por `isPrivate` en cliente: la combinación de los dos exigiría un índice
    // compuesto que el proyecto no tiene desplegado.
    final snapshot = await vaultRef
        .collection('transactions')
        .where('ownerId', isEqualTo: uid)
        .get();

    final privateRefs = snapshot.docs
        .where((doc) => doc.data()['isPrivate'] == true)
        .map((doc) => doc.reference);

    await _deleteAll(privateRefs);
  }

  Future<void> _deleteVault(
    DocumentReference<Map<String, dynamic>> vaultRef,
  ) async {
    for (final name in _vaultCollections) {
      final snapshot = await vaultRef.collection(name).get();
      await _deleteAll(snapshot.docs.map((doc) => doc.reference));
    }

    final members = await vaultRef.collection('members').get();
    await _deleteAll(members.docs.map((doc) => doc.reference));

    await vaultRef.delete();
  }

  /// Un único batch: las reglas se evalúan con el estado anterior, así que
  /// sigue siendo el dueño para actualizar la bóveda y el miembro entrante.
  Future<void> _transferOwnership(
    DocumentReference<Map<String, dynamic>> vaultRef,
    String uid,
    String newOwnerId,
  ) async {
    final batch = _firestore.batch();
    batch.update(vaultRef, {
      'ownerId': newOwnerId,
      'memberIds': FieldValue.arrayRemove([uid]),
      'updatedAt': FieldValue.serverTimestamp(),
    });
    batch.set(vaultRef.collection('members').doc(newOwnerId), {
      'role': 'owner',
    }, SetOptions(merge: true));
    batch.delete(vaultRef.collection('members').doc(uid));
    await batch.commit();
  }

  Future<void> _leaveVault(
    DocumentReference<Map<String, dynamic>> vaultRef,
    String uid,
  ) async {
    final batch = _firestore.batch();
    batch.update(vaultRef, {
      'memberIds': FieldValue.arrayRemove([uid]),
      'updatedAt': FieldValue.serverTimestamp(),
    });
    batch.delete(vaultRef.collection('members').doc(uid));
    await batch.commit();
  }

  Future<void> _deleteAll(
    Iterable<DocumentReference<Map<String, dynamic>>> refs,
  ) async {
    var batch = _firestore.batch();
    var pending = 0;

    for (final ref in refs) {
      batch.delete(ref);
      pending++;
      if (pending == _maxWritesPerBatch) {
        await batch.commit();
        batch = _firestore.batch();
        pending = 0;
      }
    }

    if (pending > 0) {
      await batch.commit();
    }
  }

  // ---------------------------------------------------------------
  // Autenticación
  // ---------------------------------------------------------------

  Future<void> _reauthenticate(User user, String password) async {
    final providers = user.providerData
        .map((provider) => provider.providerId)
        .toList(growable: false);

    if (providers.isNotEmpty && !providers.contains(_passwordProviderId)) {
      throw const AccountDeletionException(
        'Esta cuenta no usa contraseña. Inicia sesión con su proveedor '
        'e inténtalo otra vez.',
      );
    }

    final email = user.email;
    if (email == null || email.isEmpty) {
      throw const AccountDeletionException(
        'La cuenta no tiene un correo asociado. Escríbenos y la eliminamos '
        'desde soporte.',
      );
    }

    try {
      await user.reauthenticateWithCredential(
        EmailAuthProvider.credential(email: email, password: password),
      );
    } on FirebaseAuthException catch (error) {
      throw AccountDeletionException(_friendlyAuthMessage(error));
    }
  }

  String _friendlyAuthMessage(FirebaseAuthException error) {
    switch (error.code) {
      case 'wrong-password':
      case 'invalid-credential':
        return 'La contraseña no es correcta.';
      case 'user-mismatch':
        return 'Esa contraseña no corresponde a esta cuenta.';
      case 'user-not-found':
        return 'La cuenta ya no existe.';
      case 'requires-recent-login':
        return 'Por seguridad, vuelve a iniciar sesión e inténtalo otra vez.';
      case 'too-many-requests':
        return 'Demasiados intentos. Espera un momento e inténtalo otra vez.';
      case 'network-request-failed':
        return 'No hay conexión a internet. Inténtalo de nuevo.';
      default:
        return 'No se pudo confirmar tu identidad. Inténtalo de nuevo.';
    }
  }

  String _friendlyFirestoreMessage(FirebaseException error) {
    switch (error.code) {
      case 'permission-denied':
        return 'Tus datos no se pudieron borrar por permisos del servidor. '
            'Actualiza la app e inténtalo otra vez.';
      case 'unavailable':
        return 'No hay conexión con el servidor. Inténtalo de nuevo.';
      case 'failed-precondition':
        return 'El servidor rechazó la operación. Actualiza la app e '
            'inténtalo otra vez.';
      default:
        return 'No se pudieron borrar tus datos. Inténtalo de nuevo.';
    }
  }
}
