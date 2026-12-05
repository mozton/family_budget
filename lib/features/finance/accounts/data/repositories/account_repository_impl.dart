import 'package:family_budget/features/finance/accounts/data/datasources/account_local_datasource.dart';
import 'package:family_budget/features/finance/accounts/data/datasources/account_remote_datasource.dart';
import 'package:family_budget/features/finance/accounts/domain/entities/account_entity.dart';
import 'package:family_budget/features/finance/accounts/domain/repositories/account_repository.dart';
import 'package:family_budget/features/finance/sync/data/sync_engine.dart';
import 'package:flutter/foundation.dart';

class AccountRepositoryImpl implements AccountRepository {
  final AccountLocalDataSource localDataSource;
  final AccountRemoteDataSource remoteDataSource;
  final SyncEngine? syncEngine;
  final String vaultId;

  AccountRepositoryImpl({
    required this.localDataSource,
    required this.remoteDataSource,
    this.syncEngine,
    this.vaultId = '',
  });

  @override
  Future<void> saveAccount(AccountEntity account) async {
    await localDataSource.saveAccount(account);
    _requestSync();
  }

  @override
  Future<List<AccountEntity>> getAccounts() async {
    if (vaultId.isNotEmpty) {
      try {
        final snapshot = await remoteDataSource.fetchAccounts();
        final result = await localDataSource.applyRemoteAccounts(snapshot);
        debugPrint('Cuentas reconciliadas: $result');
      } catch (e) {
        debugPrint('No se pudo sincronizar cuentas desde Firestore: $e');
      }
    }
    return localDataSource.getAccounts();
  }

  @override
  Future<void> updateAccount(AccountEntity account) async {
    await localDataSource.updateAccount(account);
    _requestSync();
  }

  @override
  Future<void> deleteAccount(String id) async {
    await localDataSource.deleteAccount(id);
    _requestSync();
  }

  void _requestSync() {
    try {
      syncEngine?.requestSync();
    } catch (e) {
      debugPrint('No se pudo programar la sincronización: $e');
    }
  }
}
