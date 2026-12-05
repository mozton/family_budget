import 'package:drift/drift.dart';
import 'package:family_budget/core/database/sync_columns.dart';

enum TransactionType { income, expense, transfer }

@DataClassName('TransactionData')
class Transactions extends Table with SyncMetadataColumns {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get remoteId => text().nullable().unique()();

  RealColumn get amount => real().withDefault(const Constant(0.0))();
  TextColumn get note => text()();
  DateTimeColumn get date => dateTime()();

  BoolColumn get isPrivate => boolean().withDefault(const Constant(false))();
  TextColumn get ownerId => text()();
  TextColumn get vaultId => text().withDefault(const Constant(''))();

  IntColumn get type => intEnum<TransactionType>()();

  TextColumn get fromAccountId => text().nullable()();
  TextColumn get toAccountId => text().nullable()();
  TextColumn get categoryId => text().nullable()();
}
