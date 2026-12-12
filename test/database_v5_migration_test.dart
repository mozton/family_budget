import 'package:drift/drift.dart' hide isNotNull, isNull;
import 'package:drift/native.dart';
import 'package:family_budget/core/database/app_database.dart';
import 'package:family_budget/core/database/sync_columns.dart';
import 'package:family_budget/features/finance/transactions/data/models/transaction_table.dart';
import 'package:flutter_test/flutter_test.dart';

/// Esquema tal como lo dejaba la Fase 4 (schema v4): con metadatos de
/// sincronización, outbox y sin nada de metas.
void _createV4Schema(dynamic db) {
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
      sync_status INTEGER NOT NULL DEFAULT 0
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
      ('account-cash', 'Efectivo', 0xe000, 4280391411, 1, 5000.0,
       0, 1717243200, 'user-1', 'vault-1', 1717243200000, 0)
  ''');
  db.execute('''
    INSERT INTO transactions
      (remote_id, amount, note, date, is_private, owner_id, vault_id, type,
       from_account_id, updated_at, sync_status)
    VALUES
      ('tx-legacy', 50.0, 'gasto viejo', 1717243200, 0, 'user-1', 'vault-1', 1,
       'account-cash', 1717243200000, 0)
  ''');
  db.execute('PRAGMA user_version = 4');
}

void main() {
  test('una base v4 migra a v5 con la tabla de metas y las columnas nuevas',
      () async {
    final native = NativeDatabase.memory(setup: _createV4Schema);
    final database = AppDatabase.forTesting(native);
    addTearDown(database.close);

    // Fuerza la migración.
    final tables = await database
        .customSelect("SELECT name FROM sqlite_master WHERE type = 'table'")
        .get();
    expect(
      tables.map((row) => row.read<String>('name')).toSet(),
      contains('goals'),
    );

    // Los datos existentes siguen intactos y las columnas nuevas traen sus
    // valores por defecto: ninguna cuenta era de ahorro y ningún movimiento
    // estaba etiquetado con una meta.
    final account = await database.select(database.accounts).getSingle();
    expect(account.name, 'Efectivo');
    expect(account.balance, 5000.0);
    expect(account.isSavings, isFalse);
    expect(account.syncStatus, SyncStatus.synced);

    final transaction = await database.select(database.transactions).getSingle();
    expect(transaction.note, 'gasto viejo');
    expect(transaction.goalRemoteId, isNull);

    expect(await database.select(database.goals).get(), isEmpty);
  });

  test('el progreso de una meta se calcula con signo según la dirección',
      () async {
    final native = NativeDatabase.memory(setup: _createV4Schema);
    final database = AppDatabase.forTesting(native);
    addTearDown(database.close);

    final now = DateTime.utc(2026, 12, 12, 9);
    final millis = epochMillis(now);

    // Cuenta de ahorro de la bóveda.
    await database.into(database.accounts).insert(
      AccountsCompanion.insert(
        remoteId: const Value('account-savings'),
        name: 'Ahorros',
        iconCodePoint: 0xe000,
        colorValue: 4280391411,
        type: 1,
        balance: const Value(0),
        isSavings: const Value(true),
        ownerId: 'user-1',
        vaultId: const Value('vault-1'),
        date: now,
        updatedAt: Value(millis),
      ),
    );

    await database.into(database.goals).insert(
      GoalsCompanion.insert(
        remoteId: const Value('goal-trip'),
        name: 'Viaje a Punta Cana',
        targetAmount: 60000,
        iconCodePoint: 0xe000,
        colorValue: 4280391411,
        ownerId: 'user-1',
        vaultId: const Value('vault-1'),
        date: now,
        updatedAt: Value(millis),
      ),
    );

    Future<void> movimiento({
      required String remoteId,
      required String from,
      required String to,
      required double amount,
      required int? deletedAt,
    }) async {
      await database.into(database.transactions).insert(
        TransactionsCompanion.insert(
          remoteId: Value(remoteId),
          amount: Value(amount),
          note: 'Meta: Viaje a Punta Cana',
          date: now,
          ownerId: 'user-1',
          vaultId: const Value('vault-1'),
          type: TransactionType.transfer,
          fromAccountId: Value(from),
          toAccountId: Value(to),
          goalRemoteId: const Value('goal-trip'),
          deletedAt: Value(deletedAt),
          updatedAt: Value(millis),
        ),
      );
    }

    // Aporta 10,000 desde Efectivo y retira 4,000: el progreso debe ser 6,000.
    await movimiento(
      remoteId: 'tx-aporte',
      from: 'account-cash',
      to: 'account-savings',
      amount: 10000,
      deletedAt: null,
    );
    await movimiento(
      remoteId: 'tx-retiro',
      from: 'account-savings',
      to: 'account-cash',
      amount: 4000,
      deletedAt: null,
    );
    // Un aporte borrado (tombstone) no cuenta.
    await movimiento(
      remoteId: 'tx-borrado',
      from: 'account-cash',
      to: 'account-savings',
      amount: 9000,
      deletedAt: millis,
    );

    const progressQuery = '''
      SELECT COALESCE(SUM(
        CASE WHEN to_account_id = ? THEN amount ELSE -amount END
      ), 0) AS progress
      FROM transactions
      WHERE goal_remote_id = ? AND deleted_at IS NULL
    ''';

    final row = await database
        .customSelect(
          progressQuery,
          variables: [Variable('account-savings'), Variable('goal-trip')],
        )
        .getSingle();

    expect(row.read<double>('progress'), 6000.0);
  });
}
