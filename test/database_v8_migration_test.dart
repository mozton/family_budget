import 'package:drift/drift.dart' hide isNotNull, isNull;
import 'package:drift/native.dart';
import 'package:family_budget/core/database/app_database.dart';
import 'package:family_budget/features/finance/transactions/data/models/transaction_table.dart';
import 'package:flutter_test/flutter_test.dart';

/// Esquema v7: movimientos con moneda/tasa, aún sin monto de destino.
void _createV7Schema(dynamic db) {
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
      vault_id TEXT NOT NULL DEFAULT '',
      updated_at INTEGER NOT NULL DEFAULT 0,
      deleted_at INTEGER NULL,
      sync_status INTEGER NOT NULL DEFAULT 0,
      is_savings INTEGER NOT NULL DEFAULT 0 CHECK (is_savings IN (0, 1)),
      currency TEXT NOT NULL DEFAULT 'DOP'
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
      vault_id TEXT NOT NULL DEFAULT '',
      updated_at INTEGER NOT NULL DEFAULT 0,
      deleted_at INTEGER NULL,
      sync_status INTEGER NOT NULL DEFAULT 0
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
      category_id TEXT NULL,
      updated_at INTEGER NOT NULL DEFAULT 0,
      deleted_at INTEGER NULL,
      sync_status INTEGER NOT NULL DEFAULT 0,
      goal_remote_id TEXT NULL,
      currency TEXT NOT NULL DEFAULT 'DOP',
      fx_rate REAL NOT NULL DEFAULT 1.0,
      fx_date INTEGER NULL
    )
  ''');
  db.execute('''
    CREATE TABLE goals (
      id INTEGER NOT NULL PRIMARY KEY AUTOINCREMENT,
      remote_id TEXT NULL UNIQUE,
      name TEXT NOT NULL,
      target_amount REAL NOT NULL,
      target_date INTEGER NULL,
      icon_code_point INTEGER NOT NULL,
      color_value INTEGER NOT NULL,
      is_archived INTEGER NOT NULL DEFAULT 0 CHECK (is_archived IN (0, 1)),
      is_private INTEGER NOT NULL DEFAULT 0 CHECK (is_private IN (0, 1)),
      owner_id TEXT NOT NULL,
      vault_id TEXT NOT NULL DEFAULT '',
      date INTEGER NOT NULL,
      updated_at INTEGER NOT NULL DEFAULT 0,
      deleted_at INTEGER NULL,
      sync_status INTEGER NOT NULL DEFAULT 0
    )
  ''');
  db.execute('''
    CREATE TABLE outbox_entries (
      id INTEGER NOT NULL PRIMARY KEY AUTOINCREMENT,
      vault_id TEXT NOT NULL,
      entity_type INTEGER NOT NULL,
      entity_remote_id TEXT NOT NULL,
      operation INTEGER NOT NULL,
      attempts INTEGER NOT NULL DEFAULT 0,
      next_attempt_at INTEGER NULL,
      last_error TEXT NULL,
      created_at INTEGER NOT NULL,
      recent_change_at INTEGER NOT NULL
    )
  ''');
  db.execute('''
    CREATE UNIQUE INDEX outbox_entity_unique
      ON outbox_entries (vault_id, entity_type, entity_remote_id)
  ''');
  db.execute('''
    INSERT INTO accounts
      (remote_id, name, icon_code_point, color_value, type, balance,
       is_private, date, owner_id, vault_id, updated_at, sync_status)
    VALUES
      ('account-legacy', 'Cuenta vieja', 0xe000, 4280391411, 1, 2500.0,
       0, 1717243200, 'user-1', 'vault-1', 1717243200000, 0)
  ''');
  db.execute('PRAGMA user_version = 7');
}

void main() {
  test('una base v7 migra a v8 y los movimientos existentes no tienen toAmount',
      () async {
    final native = NativeDatabase.memory(setup: _createV7Schema);
    final database = AppDatabase.forTesting(native);
    addTearDown(database.close);

    final existing = await database.select(database.transactions).get();
    if (existing.isNotEmpty) {
      expect(existing.first.toAmount, isNull);
      expect(existing.first.fxRate, 1.0);
    }

    await database.into(database.transactions).insert(
      TransactionsCompanion.insert(
        remoteId: const Value('tx-v8'),
        amount: const Value(10),
        note: 'nueva',
        date: DateTime(2026, 12, 14),
        ownerId: 'user-1',
        vaultId: const Value('vault-1'),
        type: TransactionType.expense,
      ),
    );
    final tx = await (database.select(database.transactions)
          ..where((t) => t.remoteId.equals('tx-v8')))
        .getSingle();
    expect(tx.toAmount, isNull);
    expect(tx.currency, 'DOP');
  });
}
