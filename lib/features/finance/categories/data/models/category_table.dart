import 'package:drift/drift.dart';

@DataClassName('CategoryData')
class Categories extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get remoteId => text().nullable().unique()();
  TextColumn get name => text()();
  IntColumn get iconCodePoint => integer()();
  IntColumn get colorValue => integer()();
  IntColumn get type => integer()();
  RealColumn get currentAmount => real().withDefault(const Constant(0.0))();
  RealColumn get targetAmount => real().withDefault(const Constant(0.0))();
  DateTimeColumn get date => dateTime()();
  BoolColumn get isPrivate => boolean().withDefault(const Constant(false))();
  TextColumn get ownerId => text()();
  TextColumn get vaultId => text().withDefault(const Constant(''))();
}
