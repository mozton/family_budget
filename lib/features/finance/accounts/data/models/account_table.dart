import 'package:drift/drift.dart';
import 'package:family_budget/core/database/sync_columns.dart';

@DataClassName('AccountData')
class Accounts extends Table with SyncMetadataColumns {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get remoteId => text().nullable().unique()();
  TextColumn get name => text()();
  IntColumn get iconCodePoint => integer()();
  IntColumn get colorValue => integer()();
  IntColumn get type => integer()();
  RealColumn get balance => real().withDefault(const Constant(0.0))();
  BoolColumn get isPrivate => boolean().withDefault(const Constant(false))();
  DateTimeColumn get date => dateTime()();
  TextColumn get ownerId => text()();
  TextColumn get vaultId => text().withDefault(const Constant(''))();
}
