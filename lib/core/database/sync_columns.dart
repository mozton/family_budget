import 'package:drift/drift.dart';

/// Estado de sincronización de una fila local respecto a la réplica remota.
///
/// - [synced]: la fila refleja lo que hay en Firestore.
/// - [pendingCreate]: se creó localmente y todavía no se publicó.
/// - [pendingUpdate]: se modificó localmente y todavía no se publicó.
/// - [pendingDelete]: es un tombstone local pendiente de publicar.
enum SyncStatus { synced, pendingCreate, pendingUpdate, pendingDelete }

/// Reloj inyectable para que las pruebas no dependan de la hora real.
typedef Clock = DateTime Function();

/// Reloj del sistema en UTC. Todo el metadata de sincronización se guarda y
/// compara en UTC para que dos dispositivos en husos distintos ordenen igual.
DateTime systemClock() => DateTime.now().toUtc();

/// Milisegundos desde epoch. Se usa `int` (y no `DateTimeColumn`) porque drift
/// guarda `DateTime` con resolución de segundos y dos ediciones dentro del
/// mismo segundo deben poder ordenarse para resolver conflictos.
int epochMillis(DateTime value) => value.toUtc().millisecondsSinceEpoch;

/// Reconstruye un instante UTC a partir de milisegundos desde epoch.
DateTime fromEpochMillis(int millis) =>
    DateTime.fromMillisecondsSinceEpoch(millis, isUtc: true);

/// Columnas comunes de sincronización para las tablas financieras.
///
/// `updatedAt` y `deletedAt` se guardan como milisegundos UTC y `syncStatus`
/// indica si la fila tiene cambios locales sin publicar.
mixin SyncMetadataColumns on Table {
  IntColumn get updatedAt => integer().withDefault(const Constant(0))();

  /// Fecha del borrado lógico. `null` significa que la fila está viva.
  IntColumn get deletedAt => integer().nullable()();

  IntColumn get syncStatus =>
      intEnum<SyncStatus>().withDefault(const Constant(0))();
}
