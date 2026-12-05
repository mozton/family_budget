import 'package:family_budget/features/finance/accounts/domain/entities/account_entity.dart';
import 'package:family_budget/features/finance/sync/data/models/remote_snapshot.dart';

abstract class AccountRemoteDataSource {
  /// Publica el estado actual de la cuenta.
  ///
  /// Si la entidad es un tombstone (`deletedAt != null`) se escribe el
  /// documento con esa marca en lugar de borrarlo, para que los demás
  /// dispositivos puedan reconciliar el borrado.
  Future<void> upsertAccount(AccountEntity account);

  /// Descarga la colección completa con metadatos de origen.
  Future<RemoteSnapshot<AccountEntity>> fetchAccounts();
}
