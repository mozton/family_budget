import 'package:drift/drift.dart' hide isNotNull, isNull;
import 'package:drift/native.dart';
import 'package:family_budget/core/database/app_database.dart';
import 'package:family_budget/core/database/sync_columns.dart';
import 'package:flutter_test/flutter_test.dart';

/// Esquema tal como lo dejaba la Fase 4 (schema v3), sin las columnas de
/// sincronización.
void _createV3Schema(dynamic db) {
  db.execute('''
    CREATE TABLE accounts (
      id INTEGER NOT NULL PRIMARY KEY AUTOINCREMENT,
      remote_id TEXT NULL UNIQUE,
      name TEXT NOT NULL,
      icon_code_point INTEGER NOT NULL,
      color_value INTEGER NOT NULL,
      type INTEGER NOT NULL,
      balance REAL NOT NULL DEFAULT 0.0,
      is_private INTEGER NOT NULL DEFAULT 0 CHECK (is_private IN (0, 1)),
      date INTEGER NOT NULL,
      owner_id TEXT NOT NULL,
      vault_id TEXT NOT NULL DEFAULT ''
    )
  ''');
  db.execute('''
    CREATE TABLE categories (
      id INTEGER NOT NULL PRIMARY KEY AUTOINCREMENT,
      remote_id TEXT NULL UNIQUE,
      name TEXT NOT NULL,
      icon_code_point INTEGER NOT NULL,
      color_value INTEGER NOT NULL,
      type INTEGER NOT NULL,
      current_amount REAL NOT NULL DEFAULT 0.0,
      target_amount REAL NOT NULL DEFAULT 0.0,
      date INTEGER NOT NULL,
      is_private INTEGER NOT NULL DEFAULT 0 CHECK (is_private IN (0, 1)),
      owner_id TEXT NOT NULL,
      vault_id TEXT NOT NULL DEFAULT ''
    )
  ''');
  db.execute('''
    CREATE TABLE transactions (
      id INTEGER NOT NULL PRIMARY KEY AUTOINCREMENT,
      remote_id TEXT NULL UNIQUE,
      amount REAL NOT NULL DEFAULT 0.0,
      note TEXT NOT NULL,
      date INTEGER NOT NULL,
      is_private INTEGER NOT NULL DEFAULT 0 CHECK (is_private IN (0, 1)),
      owner_id TEXT NOT NULL,
      vault_id TEXT NOT NULL DEFAULT '',
      type INTEGER NOT NULL,
      from_account_id TEXT NULL,
      to_account_id TEXT NULL,
      category_id TEXT NULL
    )
  ''');
  db.execute('''
    INSERT INTO accounts
      (remote_id, name, icon_code_point, color_value, type, balance,
       is_private, date, owner_id, vault_id)
    VALUES
      ('account-legacy', 'Cuenta vieja', 0xe000, 4280391411, 1, 750.0,
       0, 1717243200, 'user-1', 'vault-1')
  ''');
  db.execute('''
    INSERT INTO transactions
      (remote_id, amount, note, date, is_private, owner_id, vault_id, type,
       from_account_id, category_id)
    VALUES
      ('tx-legacy', 50.0, 'gasto viejo', 1717243200, 0, 'user-1', 'vault-1', 1,
       'account-legacy', 'category-legacy')
  ''');
  db.execute('PRAGMA user_version = 3');
}

void main() {
  test(
    'una base v3 migra a v4 con metadatos de sincronización y outbox',
    () async {
      final native = NativeDatabase.memory(setup: _createV3Schema);
      final database = AppDatabase.forTesting(native);
      addTearDown(database.close);

      // Fuerza la migración.
      final tables = await database
          .customSelect("SELECT name FROM sqlite_master WHERE type = 'table'")
          .get();
      final tableNames = tables.map((row) => row.read<String>('name')).toSet();
      expect(tableNames, contains('outbox_entries'));

      // Las columnas nuevas existen y se pueden consultar.
      final accounts = await database.select(database.accounts).get();
      expect(accounts, hasLength(1));
      final account = accounts.single;
      expect(account.name, 'Cuenta vieja');
      expect(account.balance, 750.0);
      expect(account.syncStatus, SyncStatus.synced);
      expect(account.deletedAt, isNull);
      expect(
        account.updatedAt,
        1717243200 * 1000,
        reason: 'updatedAt se rellena a partir de date',
      );

      final transactions = await database.select(database.transactions).get();
      expect(transactions, hasLength(1));
      expect(transactions.single.note, 'gasto viejo');
      expect(transactions.single.syncStatus, SyncStatus.synced);
      expect(transactions.single.deletedAt, isNull);
      expect(transactions.single.updatedAt, 1717243200 * 1000);

      final categories = await database.select(database.categories).get();
      expect(categories, isEmpty);

      // La columna permite borrado lógico.
      await (database.update(
        database.accounts,
      )..where((a) => a.remoteId.equals('account-legacy'))).write(
        AccountsCompanion(
          deletedAt: Value(DateTime.utc(2026, 5, 1).millisecondsSinceEpoch),
          syncStatus: const Value(SyncStatus.pendingDelete),
        ),
      );

      final deleted = await database.select(database.accounts).getSingle();
      expect(deleted.deletedAt, isNotNull);
      expect(deleted.syncStatus, SyncStatus.pendingDelete);
    },
  );

  test('la migración no marca como pendientes las filas existentes', () async {
    final native = NativeDatabase.memory(setup: _createV3Schema);
    final database = AppDatabase.forTesting(native);
    addTearDown(database.close);

    final outbox = await database.select(database.outboxEntries).get();
    expect(
      outbox,
      isEmpty,
      reason: 'el código anterior ya publicaba los cambios en Firestore',
    );

    final accounts = await database.select(database.accounts).get();
    expect(accounts.single.syncStatus, SyncStatus.synced);
  });
}
