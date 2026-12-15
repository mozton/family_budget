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

  /// Meta de ahorro a la que pertenece este movimiento.
  ///
  /// Solo lo llevan las transferencias que aportan a una meta o retiran de
  /// ella: hacia la cuenta de ahorro suman al progreso, desde ella restan. Un
  /// movimiento normal lo deja en `null`.
  TextColumn get goalRemoteId => text().nullable()();

  /// Moneda del importe (la de la cuenta).
  TextColumn get currency => text().withDefault(const Constant('DOP'))();

  /// Tasa usada: cuántos DOP valía 1 USD al registrar el movimiento. 1 en pesos.
  /// Se guarda para que el histórico no cambie cuando cambie la tasa.
  RealColumn get fxRate => real().withDefault(const Constant(1.0))();

  /// Fecha de la tasa usada (epoch ms). `null` en movimientos en pesos.
  IntColumn get fxDate => integer().nullable()();

  /// Monto que recibe la cuenta de destino en una transferencia entre monedas.
  /// `null` significa que es igual a [amount] (misma moneda).
  RealColumn get toAmount => real().nullable()();
}
