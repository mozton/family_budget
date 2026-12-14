import 'package:drift/native.dart';
import 'package:family_budget/core/database/app_database.dart';
import 'package:family_budget/features/finance/accounts/data/datasources/account_local_datasource_impl.dart';
import 'package:family_budget/features/finance/accounts/data/models/account_firebase_mapper.dart';
import 'package:family_budget/features/finance/accounts/domain/entities/account_entity.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

/// Esquema v5: todo lo anterior a la moneda por cuenta.
void _createV5Schema(dynamic db) {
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
      is_savings INTEGER NOT NULL DEFAULT 0 CHECK (is_savings IN (0, 1))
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
      goal_remote_id TEXT NULL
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
  db.execute('PRAGMA user_version = 5');
}

void main() {
  test('una base v5 migra a v6 y las cuentas existentes quedan en DOP',
      () async {
    final native = NativeDatabase.memory(setup: _createV5Schema);
    final database = AppDatabase.forTesting(native);
    addTearDown(database.close);

    final account = (await database.select(database.accounts).getSingle());

    expect(account.name, 'Cuenta vieja');
    expect(account.balance, 2500.0);
    expect(account.currency, 'DOP');
    expect(account.isSavings, isFalse);
  });

  test('una cuenta se guarda y se lee con su moneda', () async {
    final database = AppDatabase.forTesting(NativeDatabase.memory());
    addTearDown(database.close);
    final local = AccountLocalDataSourceImpl(
      database: database,
      vaultId: 'vault-1',
    );

    await local.saveAccount(
      const AccountEntity(
        id: '',
        remoteId: 'account-usd',
        name: 'Dólares',
        icon: IconData(0xe000),
        color: Color(0xFF1F2937),
        type: AccountType.bank,
        balance: 300,
        currency: 'USD',
        isPrivate: false,
        ownerId: 'user-1',
        vaultId: 'vault-1',
      ),
    );

    final accounts = await local.getAccounts();
    expect(accounts.single.currency, 'USD');
    expect(accounts.single.balance, 300);
  });

  test('el mapper de Firestore conserva la moneda', () {
    const account = AccountEntity(
      id: '',
      remoteId: 'a1',
      name: 'Dólares',
      icon: IconData(0xe000),
      color: Color(0xFF000000),
      type: AccountType.bank,
      balance: 300,
      currency: 'USD',
      isPrivate: false,
      ownerId: 'u1',
      vaultId: 'v1',
    );

    final map = account.toFirebaseMap('v1', 'u1');
    expect(map['currency'], 'USD');

    final back = AccountFirebaseMapper.fromFirebaseMap(map, 'a1');
    expect(back.currency, 'USD');

    // Un documento antiguo sin `currency` se interpreta como pesos.
    final old = AccountFirebaseMapper.fromFirebaseMap(
      {...map}..remove('currency'),
      'a1',
    );
    expect(old.currency, 'DOP');
  });
}
