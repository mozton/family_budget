/// Qué debe pasar con una bóveda cuando uno de sus miembros deja de existir
/// (elimina su cuenta).
///
/// La decisión es pura y no depende de Firestore ni de Flutter: así se puede
/// probar sin emulador y la capa de datos solo se encarga de ejecutarla.
enum VaultExitAction {
  /// El usuario era el único miembro: la bóveda y sus datos desaparecen.
  deleteVault,

  /// El usuario era el dueño y quedan más miembros: se traspasa la propiedad.
  transferOwnership,

  /// El usuario era un miembro más: solo se le saca de la bóveda.
  leaveVault,
}

class VaultExitDecision {
  /// Acción que hay que ejecutar sobre la bóveda.
  final VaultExitAction action;

  /// Nuevo dueño cuando [action] es [VaultExitAction.transferOwnership].
  final String? newOwnerId;

  const VaultExitDecision(this.action, {this.newOwnerId});

  @override
  String toString() =>
      'VaultExitDecision(${action.name}${newOwnerId == null ? '' : ', $newOwnerId'})';
}

/// Decide el destino de una bóveda al borrar la cuenta de [userId].
///
/// Reglas:
/// - sin otros miembros, la bóveda no tiene sentido: se borra con sus datos;
/// - si el que se va es el dueño, la propiedad pasa al siguiente miembro en el
///   orden de `memberIds` (el más antiguo), que es determinista entre
///   dispositivos;
/// - en cualquier otro caso, solo se elimina su pertenencia.
VaultExitDecision decideVaultExit({
  required String userId,
  required String ownerId,
  required List<String> memberIds,
}) {
  final others = memberIds
      .where((id) => id != userId)
      .toList(growable: false);

  if (others.isEmpty) {
    return const VaultExitDecision(VaultExitAction.deleteVault);
  }

  if (ownerId == userId) {
    return VaultExitDecision(
      VaultExitAction.transferOwnership,
      newOwnerId: others.first,
    );
  }

  return const VaultExitDecision(VaultExitAction.leaveVault);
}
