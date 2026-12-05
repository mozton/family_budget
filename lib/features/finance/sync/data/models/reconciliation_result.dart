/// Resumen de una reconciliación de snapshot remoto.
class ReconciliationResult {
  /// Filas escritas con el estado del remoto.
  final int applied;

  /// Filas locales que se conservaron porque tenían cambios más recientes.
  final int keptLocal;

  /// Filas marcadas como borradas porque el documento ya no existe (o es un
  /// tombstone más nuevo) en el remoto.
  final int removed;

  const ReconciliationResult({
    this.applied = 0,
    this.keptLocal = 0,
    this.removed = 0,
  });

  bool get isEmpty => applied == 0 && keptLocal == 0 && removed == 0;

  ReconciliationResult operator +(ReconciliationResult other) {
    return ReconciliationResult(
      applied: applied + other.applied,
      keptLocal: keptLocal + other.keptLocal,
      removed: removed + other.removed,
    );
  }

  @override
  String toString() =>
      'ReconciliationResult(applied: $applied, keptLocal: $keptLocal, '
      'removed: $removed)';
}
