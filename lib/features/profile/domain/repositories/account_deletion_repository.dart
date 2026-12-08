/// Borrado definitivo de la cuenta del usuario autenticado y de sus datos.
///
/// Apple exige (guía 5.1.1(v)) que una app con registro permita eliminar la
/// cuenta **desde dentro de la app**, y que la eliminación sea real: no vale
/// desactivar ni cerrar sesión.
abstract class AccountDeletionRepository {
  /// Elimina la cuenta y sus datos personales.
  ///
  /// [password] se usa para reautenticar al usuario: Firebase solo permite
  /// borrar la cuenta con una sesión reciente. Se valida aquí (y no solo en la
  /// UI) porque es la única prueba de identidad del flujo.
  Future<void> deleteAccount({required String password});
}

/// Fallo de negocio al eliminar la cuenta, con un mensaje listo para la UI.
class AccountDeletionException implements Exception {
  final String message;

  const AccountDeletionException(this.message);

  @override
  String toString() => message;
}
