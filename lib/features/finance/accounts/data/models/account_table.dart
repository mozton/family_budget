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

  /// Cuenta donde aterriza el ahorro de las metas.
  ///
  /// Hoy la app limita a **una** cuenta de ahorro por bóveda (lo decide el caso
  /// de uso, no el esquema), pero la marca admite varias: cuando se abra esa
  /// posibilidad no hace falta migrar nada.
  BoolColumn get isSavings => boolean().withDefault(const Constant(false))();

  BoolColumn get isPrivate => boolean().withDefault(const Constant(false))();
  DateTimeColumn get date => dateTime()();
  TextColumn get ownerId => text()();
  TextColumn get vaultId => text().withDefault(const Constant(''))();
}
