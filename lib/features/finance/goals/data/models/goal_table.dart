import 'package:drift/drift.dart';
import 'package:family_budget/core/database/sync_columns.dart';

/// Meta de ahorro de una bóveda ("Viaje a Punta Cana", "Nevera nueva").
///
/// La meta **no guarda dinero**: guarda el objetivo y el para qué. El ahorro
/// vive en una cuenta real (marcada con `Accounts.isSavings`) y cada aporte es
/// una transferencia normal con `Transactions.goalRemoteId` apuntando aquí.
///
/// El progreso se calcula sumando esos movimientos (con signo según la
/// dirección: hacia la cuenta de ahorro suma, desde ella resta). No hay columna
/// `savedAmount` a propósito: es la deuda que ya arrastran los saldos de cuenta
/// y los acumulados de categoría, y repetirla en lo que la familia mira para
/// decidir una compra sería el peor sitio para duplicarla.
@DataClassName('GoalData')
class Goals extends Table with SyncMetadataColumns {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get remoteId => text().nullable().unique()();
  TextColumn get name => text()();
  RealColumn get targetAmount => real()();
  DateTimeColumn get targetDate => dateTime().nullable()();

  IntColumn get iconCodePoint => integer()();
  IntColumn get colorValue => integer()();

  /// La meta se cumplió o se abandonó: deja de pedir aportes, pero el dinero
  /// sigue donde esté. Archivar nunca mueve saldos.
  /// Moneda de la meta y de sus aportes ('DOP' o 'USD'). El objetivo y el
  /// ahorro están en esta moneda; sus aportes van a la cuenta de ahorro de
  /// la misma moneda.
  TextColumn get currency => text().withDefault(const Constant('DOP'))();

  BoolColumn get isArchived => boolean().withDefault(const Constant(false))();
  BoolColumn get isPrivate => boolean().withDefault(const Constant(false))();

  TextColumn get ownerId => text()();
  TextColumn get vaultId => text().withDefault(const Constant(''))();

  /// Fecha de creación, como en cuentas y categorías.
  DateTimeColumn get date => dateTime()();
}
