import 'package:drift/drift.dart';

/// Colecciones remotas que participan en la cola de sincronización.
enum OutboxEntityType { account, category, transaction, goal }

/// Intención que se publicará en Firestore para una fila.
///
/// Solo hay dos operaciones porque el remoto usa `set` (crear o reemplazar):
/// [upsert] publica el estado actual de la fila y [delete] publica su
/// tombstone. La cola guarda la intención, no el payload: el contenido se lee
/// de la fila local en el momento del envío, así nunca se publica un estado
/// obsoleto.
enum OutboxOperation { upsert, delete }

/// Cola de salida (outbox) local.
///
/// Cada fila representa una intención pendiente por entidad remota. La
/// restricción única evita duplicados y permite coalescer cambios: si la
/// entidad ya tenía una intención pendiente se actualiza en lugar de agregar
/// otra.
@DataClassName('OutboxEntryData')
@TableIndex(
  name: 'outbox_entity_unique',
  columns: {#vaultId, #entityType, #entityRemoteId},
  unique: true,
)
class OutboxEntries extends Table {
  IntColumn get id => integer().autoIncrement()();

  TextColumn get vaultId => text()();
  IntColumn get entityType => intEnum<OutboxEntityType>()();
  TextColumn get entityRemoteId => text()();
  IntColumn get operation => intEnum<OutboxOperation>()();

  /// Intentos fallidos acumulados, usado para el backoff exponencial.
  IntColumn get attempts => integer().withDefault(const Constant(0))();

  /// Momento (epoch ms) a partir del cual se puede reintentar. `null` = ya.
  IntColumn get nextAttemptAt => integer().nullable()();

  TextColumn get lastError => text().nullable()();

  IntColumn get createdAt => integer()();
  IntColumn get recentChangeAt => integer()();
}
