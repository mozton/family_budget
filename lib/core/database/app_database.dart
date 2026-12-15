import 'dart:io';

import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:path_provider/path_provider.dart';
import 'package:path/path.dart' as p;
import 'package:family_budget/core/database/sync_columns.dart';
import 'package:family_budget/features/finance/accounts/data/models/account_table.dart';
import 'package:family_budget/features/finance/categories/data/models/category_table.dart';
import 'package:family_budget/features/finance/goals/data/models/goal_table.dart';
import 'package:family_budget/features/finance/sync/data/models/outbox_table.dart';
import 'package:family_budget/features/finance/transactions/data/models/transaction_table.dart';

part 'app_database.g.dart';

@DriftDatabase(
  tables: [Accounts, Categories, Transactions, Goals, OutboxEntries],
)
class AppDatabase extends _$AppDatabase {
  AppDatabase() : super(_openConnection());

  /// Constructor para pruebas: permite inyectar una base en memoria.
  AppDatabase.forTesting(super.executor);

  @override
  int get schemaVersion => 10;

  /// Borra la caché financiera local, incluida la cola de salida.
  ///
  /// Los datos se vuelven a descargar desde Firestore cuando los BLoC
  /// recarguen. Si había cambios locales sin publicar se pierden, por eso la
  /// llamada se hace desde una acción explícita del usuario.
  Future<void> clearLocalCache() async {
    await transaction(() async {
      await delete(outboxEntries).go();
      await delete(transactions).go();
      await delete(accounts).go();
      await delete(categories).go();
      await delete(goals).go();
    });
  }

  /// Borra los tombstones locales ya sincronizados y más viejos que
  /// [olderThan].
  ///
  /// Nunca purga filas con cambios pendientes: sus efectos todavía no llegaron
  /// al resto de dispositivos.
  Future<int> purgeSyncTombstones({required DateTime olderThan}) async {
    final cutoff = epochMillis(olderThan);
    var purged = 0;
    await transaction(() async {
      purged +=
          await (delete(transactions)..where(
                (t) =>
                    t.deletedAt.isNotNull() &
                    t.deletedAt.isSmallerThanValue(cutoff) &
                    t.syncStatus.equalsValue(SyncStatus.synced),
              ))
              .go();
      purged +=
          await (delete(accounts)..where(
                (a) =>
                    a.deletedAt.isNotNull() &
                    a.deletedAt.isSmallerThanValue(cutoff) &
                    a.syncStatus.equalsValue(SyncStatus.synced),
              ))
              .go();
      purged +=
          await (delete(categories)..where(
                (c) =>
                    c.deletedAt.isNotNull() &
                    c.deletedAt.isSmallerThanValue(cutoff) &
                    c.syncStatus.equalsValue(SyncStatus.synced),
              ))
              .go();
      purged +=
          await (delete(goals)..where(
                (g) =>
                    g.deletedAt.isNotNull() &
                    g.deletedAt.isSmallerThanValue(cutoff) &
                    g.syncStatus.equalsValue(SyncStatus.synced),
              ))
              .go();
    });
    return purged;
  }

  @override
  MigrationStrategy get migration => MigrationStrategy(
    onCreate: (migrator) async {
      await migrator.createAll();
    },
    onUpgrade: (migrator, from, to) async {
      // v1 solo tenía Accounts y Categories. La tabla Transactions se agregó
      // después, así que en instalaciones existentes hay que crearla aquí.
      if (from < 2) {
        // Se crea con el esquema actual: ya incluye vaultId y las columnas de
        // sincronización, por eso no se vuelven a agregar abajo.
        await migrator.createTable(transactions);
      } else {
        if (from < 3) {
          await migrator.addColumn(transactions, transactions.vaultId);
        }
        if (from < 4) {
          await migrator.addColumn(transactions, transactions.updatedAt);
          await migrator.addColumn(transactions, transactions.deletedAt);
          await migrator.addColumn(transactions, transactions.syncStatus);
        }
      }

      if (from < 4) {
        await migrator.addColumn(accounts, accounts.updatedAt);
        await migrator.addColumn(accounts, accounts.deletedAt);
        await migrator.addColumn(accounts, accounts.syncStatus);

        await migrator.addColumn(categories, categories.updatedAt);
        await migrator.addColumn(categories, categories.deletedAt);
        await migrator.addColumn(categories, categories.syncStatus);

        await migrator.createTable(outboxEntries);

        await _backfillSyncMetadata();
      }

      if (from < 5) {
        // Metas de ahorro: la tabla nueva y las dos columnas que las conectan
        // con el dinero real (qué cuenta es de ahorro y qué movimiento es un
        // aporte). Las filas existentes quedan con los valores por defecto:
        // ninguna cuenta era de ahorro y ningún movimiento estaba etiquetado.
        await migrator.createTable(goals);
        await migrator.addColumn(accounts, accounts.isSavings);

        // En una instalación v1 la tabla transactions se crea arriba con el
        // esquema actual, que ya incluye goal_remote_id: añadirla otra vez
        // sería "duplicate column name".
        if (from >= 2) {
          await migrator.addColumn(transactions, transactions.goalRemoteId);
        }
      }

      if (from < 6) {
        // Moneda por cuenta. Todas las cuentas existentes eran en pesos.
        await migrator.addColumn(accounts, accounts.currency);
      }

      if (from < 7) {
        // Moneda y tasa del movimiento. Los movimientos existentes se quedan
        // en pesos (fx_rate 1): era lo que tenían. En una instalación v1 la
        // tabla se crea arriba con el esquema actual, así que esas columnas ya
        // existen y volver a añadirlas sería "duplicate column name".
        if (from >= 2) {
          await migrator.addColumn(transactions, transactions.currency);
          await migrator.addColumn(transactions, transactions.fxRate);
          await migrator.addColumn(transactions, transactions.fxDate);
        }
      }

      if (from < 8) {
        // Monto de destino en transferencias entre monedas. En una base v1 la
        // tabla ya se crea con la columna, por eso el mismo resguardo de arriba.
        if (from >= 2) {
          await migrator.addColumn(transactions, transactions.toAmount);
        }
      }

      if (from < 9) {
        // Moneda de la meta. Todas las metas existentes eran en pesos. Si la
        // base viene de antes de v5, la tabla `goals` se acaba de crear con el
        // esquema actual (ya trae `currency`) y añadirla otra vez rompería.
        if (from >= 5) {
          await migrator.addColumn(goals, goals.currency);
        }
      }

      if (from < 10) {
        // Dos saldos por cuenta. Las cuentas que estaban en dólares mueven su
        // saldo a `usd_balance` y dejan `balance` (pesos) en cero.
        await migrator.addColumn(accounts, accounts.usdBalance);
        await customStatement(
          "UPDATE accounts SET usd_balance = balance, balance = 0 "
          "WHERE currency = 'USD'",
        );
      }
    },
  );

  /// Rellena `updatedAt` de las filas que vienen de una versión anterior.
  ///
  /// Las filas existentes se marcan como sincronizadas a propósito: el código
  /// previo ya publicaba cada cambio en Firestore, y marcarlas como pendientes
  /// haría que la primera sincronización reescribiera el remoto con datos
  /// potencialmente más viejos.
  Future<void> _backfillSyncMetadata() async {
    final fallback = epochMillis(systemClock());
    for (final table in const ['accounts', 'categories', 'transactions']) {
      await customStatement(
        'UPDATE $table '
        'SET updated_at = CASE WHEN date > 0 THEN date * 1000 ELSE $fallback END '
        'WHERE updated_at = 0',
      );
    }
  }
}

LazyDatabase _openConnection() {
  return LazyDatabase(() async {
    final dbFolder = await getApplicationDocumentsDirectory();
    final file = File(p.join(dbFolder.path, 'family_budget.sqlite'));
    return NativeDatabase.createInBackground(file);
  });
}
