import 'package:family_budget/features/finance/accounts/domain/entities/account_entity.dart';
import 'package:family_budget/features/finance/sync/data/models/reconciliation_result.dart';
import 'package:family_budget/features/finance/sync/data/models/remote_snapshot.dart';
import 'package:family_budget/features/finance/sync/data/models/sync_payload.dart';

abstract class AccountLocalDataSource {
  Future<void> saveAccount(AccountEntity account);
  Future<List<AccountEntity>> getAccounts();
  Future<void> deleteAccount(String id);
  Future<void> updateAccount(AccountEntity account);

  /// Aplica un snapshot remoto: upsert con resolución de conflictos, tombstones
  /// remotos y detección de cuentas borradas en otro dispositivo.
  Future<ReconciliationResult> applyRemoteAccounts(
    RemoteSnapshot<AccountEntity> snapshot,
  );

  /// Estado actual de una fila para publicarla en Firestore, o `null` si ya no
  /// existe localmente.
  Future<SyncPayload?> readForSync(String remoteId);

  /// Marca la fila como sincronizada solo si nadie la modificó desde
  /// [stampMillis]. Devuelve `false` cuando la fila cambió durante el envío.
  Future<bool> markSynced(String remoteId, int stampMillis);
}
