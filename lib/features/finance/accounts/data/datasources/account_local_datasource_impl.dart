import 'package:drift/drift.dart';
import 'package:family_budget/core/database/app_database.dart';
import 'package:family_budget/features/finance/accounts/data/datasources/account_local_datasource.dart';
import 'package:family_budget/features/finance/accounts/data/models/account_drift_mapper.dart';
import 'package:family_budget/features/finance/accounts/domain/entities/account_entity.dart';

class AccountLocalDataSourceImpl implements AccountLocalDataSource {
  final AppDatabase database;

  AccountLocalDataSourceImpl({required this.database});

  @override
  Future<void> saveAccount(AccountEntity account) async {
    await database
        .into(database.accounts)
        .insert(account.toCompanion(), mode: InsertMode.insertOrReplace);
  }

  @override
  Future<void> updateAccount(AccountEntity account) async {
    final parsedId = int.tryParse(account.id);
    if (parsedId != null) {
      await (database.update(
        database.accounts,
      )..where((t) => t.id.equals(parsedId))).write(account.toCompanion());
    } else {
      await (database.update(database.accounts)
            ..where((t) => t.remoteId.equals(account.remoteId)))
          .write(account.toCompanion());
    }
  }

  @override
  Future<List<AccountEntity>> getAccounts() async {
    final accountList = await database.select(database.accounts).get();
    return accountList.map((e) => e.toEntity()).toList();
  }

  // En lugar de get()
  Stream<List<AccountEntity>> watchAccounts() {
    return database
        .select(database.accounts)
        .watch()
        .map((list) => list.map((e) => e.toEntity()).toList());
  }

  @override
  Future<void> deleteAccount(String id) async {
    final parsedId = int.tryParse(id);
    if (parsedId != null) {
      await (database.delete(
        database.accounts,
      )..where((t) => t.id.equals(parsedId))).go();
    } else {
      await (database.delete(
        database.accounts,
      )..where((t) => t.remoteId.equals(id))).go();
    }
  }
}
