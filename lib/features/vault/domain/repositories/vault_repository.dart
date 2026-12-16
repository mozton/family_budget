import 'package:family_budget/features/auth/domain/entities/app_user.dart';
import 'package:family_budget/features/vault/domain/entities/vault_entity.dart';

/// Resultado de escuchar las bóvedas del usuario: los datos y si vienen de la
/// caché local (que puede estar incompleta, p. ej. tras reinstalar la app).
class VaultsSnapshot {
  final List<VaultEntity> vaults;
  final bool fromCache;

  const VaultsSnapshot({required this.vaults, required this.fromCache});
}

abstract class VaultRepository {
  Stream<VaultsSnapshot> watchUserVaults(String userId);

  Future<VaultEntity?> getVault(String vaultId);

  Future<VaultEntity> createVault({
    required String name,
    required AppUser owner,
  });

  Future<VaultEntity> joinVault({required String code, required AppUser user});

  Future<void> setActiveVaultId({
    required String userId,
    required String vaultId,
  });

  Future<String?> getActiveVaultId(String userId);

  /// Olvida la bóveda activa de [userId] en este dispositivo.
  ///
  /// Se usa al eliminar la cuenta: si el identificador sobrevive al usuario,
  /// la siguiente sesión arrancaría apuntando a una bóveda que ya no existe.
  Future<void> forgetActiveVault(String userId);
}
