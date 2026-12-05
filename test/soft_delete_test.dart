import 'package:drift/native.dart';
import 'package:family_budget/core/database/app_database.dart';
import 'package:family_budget/core/database/sync_columns.dart';
import 'package:family_budget/features/finance/accounts/data/datasources/account_local_datasource_impl.dart';
import 'package:family_budget/features/finance/accounts/domain/entities/account_entity.dart';
import 'package:family_budget/features/finance/categories/data/datasources/category_local_datasource_impl.dart';
import 'package:family_budget/features/finance/categories/domain/entities/category_entity.dart';
import 'package:family_budget/features/finance/sync/data/datasources/outbox_local_datasource_impl.dart';
import 'package:family_budget/features/finance/sync/data/models/outbox_table.dart';
import 'package:family_budget/features/finance/transactions/data/datasources/transaction_local_datasource_impl.dart';
import 'package:family_budget/features/finance/transactions/domain/entities/income_entity.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

/// Reloj controlable para no depender de la hora real.
class _TestClock {
  DateTime current;

  _TestClock(this.current);

  DateTime call() => current;

  void advance(Duration duration) => current = current.add(duration);
}

void main() {
  late AppDatabase database;
  late _TestClock clock;

  setUp(() {
    database = AppDatabase.forTesting(NativeDatabase.memory());
    clock = _TestClock(DateTime.utc(2026, 3, 1, 9));
  });

  tearDown(() async {
    await database.close();
  });

  AccountLocalDataSourceImpl accounts() => AccountLocalDataSourceImpl(
    database: database,
    vaultId: 'vault-1',
    clock: clock.call,
  );

  CategoryLocalDataSourceImpl categories() => CategoryLocalDataSourceImpl(
    database: database,
    vaultId: 'vault-1',
    clock: clock.call,
  );

  TransactionLocalDataSourceImpl transactions() =>
      TransactionLocalDataSourceImpl(
        database: database,
        vaultId: 'vault-1',
        clock: clock.call,
      );

  OutboxLocalDataSourceImpl outbox() =>
      OutboxLocalDataSourceImpl(database: database, vaultId: 'vault-1');

  Future<List<OutboxEntryData>> allOutboxRows() =>
      database.select(database.outboxEntries).get();

  test(
    'borrar una cuenta deja tombstone, oculta la fila y encola el envío',
    () async {
      final local = accounts();
      await local.saveAccount(_account('account-1', 'Banco', balance: 500));

      await local.deleteAccount('account-1');

      expect(await local.getAccounts(), isEmpty);

      final row = await (database.select(
        database.accounts,
      )..where((a) => a.remoteId.equals('account-1'))).getSingle();
      expect(row.deletedAt, isNotNull);
      expect(row.syncStatus, SyncStatus.pendingDelete);

      final entries = await allOutboxRows();
      expect(entries, hasLength(1));
      expect(entries.single.operation, OutboxOperation.delete);
      expect(entries.single.entityType, OutboxEntityType.account);
    },
  );

  test('borrar dos veces es idempotente y no duplica la intención', () async {
    final local = accounts();
    await local.saveAccount(_account('account-1', 'Banco'));

    await local.deleteAccount('account-1');
    final firstStamp = (await (database.select(
      database.accounts,
    )..where((a) => a.remoteId.equals('account-1'))).getSingle()).deletedAt;

    clock.advance(const Duration(minutes: 1));
    await local.deleteAccount('account-1');

    final row = await (database.select(
      database.accounts,
    )..where((a) => a.remoteId.equals('account-1'))).getSingle();
    expect(row.deletedAt, firstStamp, reason: 'no debe cambiar el tombstone');
    expect(await allOutboxRows(), hasLength(1));
  });

  test('crear y luego actualizar coalesce en un único upsert', () async {
    final local = accounts();
    await local.saveAccount(_account('account-1', 'Banco'));

    clock.advance(const Duration(seconds: 5));
    await local.saveAccount(_account('account-1', 'Banco editado'));

    final entries = await allOutboxRows();
    expect(entries, hasLength(1));
    expect(entries.single.operation, OutboxOperation.upsert);

    final row = await (database.select(
      database.accounts,
    )..where((a) => a.remoteId.equals('account-1'))).getSingle();
    expect(row.syncStatus, SyncStatus.pendingUpdate);
    expect(row.name, 'Banco editado');
    expect(row.updatedAt, greaterThan(0));
  });

  test(
    'borrar una cuenta después de crear deja solo la intención de borrado',
    () async {
      final local = accounts();
      await local.saveAccount(_account('account-1', 'Banco'));
      clock.advance(const Duration(seconds: 1));

      await local.deleteAccount('account-1');

      final entries = await allOutboxRows();
      expect(entries, hasLength(1));
      expect(entries.single.operation, OutboxOperation.delete);
    },
  );

  test('una cuenta borrada no se puede actualizar', () async {
    final local = accounts();
    await local.saveAccount(_account('account-1', 'Banco'));
    await local.deleteAccount('account-1');

    await expectLater(
      local.updateAccount(_account('account-1', 'Otra')),
      throwsA(isA<Exception>()),
    );
  });

  test('borrar una categoría la oculta y encola el tombstone', () async {
    final local = categories();
    await local.saveCategory(_category('category-1', 'Comida'));

    await local.deleteCategory('category-1');

    expect(await local.getCategories(), isEmpty);
    expect(await local.getCategory('category-1'), isNull);

    final entries = await allOutboxRows();
    expect(entries, hasLength(1));
    expect(entries.single.entityType, OutboxEntityType.category);
    expect(entries.single.operation, OutboxOperation.delete);
  });

  test('borrar un ingreso revierte el saldo exactamente una vez', () async {
    final accountLocal = accounts();
    await accountLocal.saveAccount(
      _account('account-1', 'Banco', balance: 1000),
    );

    final transactionLocal = transactions();
    await transactionLocal.saveTransaction(
      _income(remoteId: 'tx-1', amount: 200, accountId: 'account-1'),
    );

    var account = await accountLocal.getAccounts();
    expect(account.single.balance, 1200);

    await transactionLocal.deleteTransaction('tx-1');
    account = await accountLocal.getAccounts();
    expect(account.single.balance, 1000);

    // Segundo borrado: el movimiento ya es un tombstone, no revierte de nuevo.
    clock.advance(const Duration(minutes: 1));
    await transactionLocal.deleteTransaction('tx-1');
    account = await accountLocal.getAccounts();
    expect(account.single.balance, 1000);

    expect(await transactionLocal.getTransactions(), isEmpty);
  });

  test('el movimiento borrado deja de aparecer en el stream local', () async {
    final accountLocal = accounts();
    await accountLocal.saveAccount(
      _account('account-1', 'Banco', balance: 1000),
    );

    final transactionLocal = transactions();
    await transactionLocal.saveTransaction(
      _income(remoteId: 'tx-1', amount: 100, accountId: 'account-1'),
    );

    var visible = await transactionLocal.watchTransactions().first;
    expect(visible, hasLength(1));

    await transactionLocal.deleteTransaction('tx-1');

    visible = await transactionLocal.watchTransactions().first;
    expect(visible, isEmpty);
  });

  test('no se puede editar un movimiento borrado', () async {
    final accountLocal = accounts();
    await accountLocal.saveAccount(
      _account('account-1', 'Banco', balance: 1000),
    );

    final transactionLocal = transactions();
    await transactionLocal.saveTransaction(
      _income(remoteId: 'tx-1', amount: 100, accountId: 'account-1'),
    );
    await transactionLocal.deleteTransaction('tx-1');

    await expectLater(
      transactionLocal.updateTransaction(
        _income(remoteId: 'tx-1', amount: 300, accountId: 'account-1'),
      ),
      throwsA(isA<Exception>()),
    );
  });

  test('el outbox reporta pendientes solo del vault activo', () async {
    final local = accounts();
    await local.saveAccount(_account('account-1', 'Banco'));

    final otherVault = OutboxLocalDataSourceImpl(
      database: database,
      vaultId: 'vault-2',
    );

    expect(await outbox().pendingCount(), 1);
    expect(await otherVault.pendingCount(), 0);
  });
}

AccountEntity _account(String remoteId, String name, {double balance = 0}) {
  return AccountEntity(
    id: '',
    remoteId: remoteId,
    name: name,
    icon: Icons.account_balance,
    color: const Color(0xFF3B82F6),
    type: AccountType.bank,
    balance: balance,
    isPrivate: false,
    ownerId: 'user-1',
    vaultId: 'vault-1',
  );
}

CategoryEntity _category(String remoteId, String name) {
  return CategoryEntity(
    id: '',
    remoteId: remoteId,
    name: name,
    icon: Icons.restaurant,
    color: const Color(0xFFEF4444),
    type: CategoryType.expense,
    currentAmount: 0,
    targetAmount: 500,
    ownerId: 'user-1',
    vaultId: 'vault-1',
  );
}

IncomeEntity _income({
  required String remoteId,
  required double amount,
  required String accountId,
}) {
  return IncomeEntity(
    id: '',
    remoteId: remoteId,
    amount: amount,
    note: 'ingreso $remoteId',
    date: DateTime(2026, 3, 1),
    isPrivate: false,
    ownerId: 'user-1',
    vaultId: 'vault-1',
    accountId: accountId,
    categoryId: '',
  );
}
