/// Instantánea de una colección remota.
///
/// [fromCache] indica que Firestore respondió desde su caché local (sin
/// conexión). En ese caso el snapshot puede estar incompleto y no es seguro
/// interpretar la ausencia de un documento como un borrado.
class RemoteSnapshot<T> {
  final List<T> items;
  final bool fromCache;

  const RemoteSnapshot(this.items, {this.fromCache = false});

  /// Solo se reconcilian borrados con snapshots que vienen del servidor.
  bool get allowsDeletionReconciliation => !fromCache;

  bool get isEmpty => items.isEmpty;
}
