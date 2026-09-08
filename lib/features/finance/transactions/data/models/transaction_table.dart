import 'package:drift/drift.dart';

enum TransactionType { income, expense, transfer }

@DataClassName('TransactionData')
class Transactions extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get remoteId => text().nullable().unique()();

  RealColumn get amount => real().withDefault(const Constant(0.0))();
  TextColumn get note => text()();
  DateTimeColumn get date => dateTime()();

  BoolColumn get isPrivate => boolean().withDefault(const Constant(false))();
  TextColumn get ownerId => text()();

  IntColumn get type => intEnum<TransactionType>()();

  TextColumn get fromAccountId => text().nullable()();
  TextColumn get toAccountId => text().nullable()();
  TextColumn get categoryId => text().nullable()();

}
