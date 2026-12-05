import 'package:family_budget/features/auth/domain/entities/app_user.dart';
import 'package:family_budget/features/vault/domain/entities/vault_entity.dart';

abstract class VaultRepository {
  Stream<List<VaultEntity>> watchUserVaults(String userId);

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
}
