import 'package:drift/native.dart';
import 'package:family_budget/core/database/app_database.dart';
import 'package:family_budget/core/database/sync_columns.dart';
import 'package:family_budget/features/finance/accounts/data/datasources/account_local_datasource_impl.dart';
import 'package:family_budget/features/finance/accounts/data/datasources/account_remote_datasource.dart';
import 'package:family_budget/features/finance/accounts/domain/entities/account_entity.dart';
import 'package:family_budget/features/finance/categories/data/datasources/category_local_datasource_impl.dart';
import 'package:family_budget/features/finance/categories/data/datasources/category_remote_datasource.dart';
import 'package:family_budget/features/finance/categories/domain/entities/category_entity.dart';
import 'package:family_budget/features/finance/sync/data/datasources/outbox_local_datasource_impl.dart';
import 'package:family_budget/features/finance/sync/data/models/remote_snapshot.dart';
import 'package:family_budget/features/finance/sync/data/sync_engine.dart';
import 'package:family_budget/features/finance/sync/data/sync_targets.dart';
import 'package:family_budget/features/finance/transactions/data/datasources/transaction_local_datasource_impl.dart';
import 'package:family_budget/features/finance/transactions/data/datasources/transaction_remote_datasource.dart';
import 'package:family_budget/features/finance/transactions/domain/entities/income_entity.dart';
import 'package:family_budget/features/finance/transactions/domain/entities/transaction_entity.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

class _TestClock {
  DateTime current;

  _TestClock(this.current);

  DateTime call() => current;

  void advance(Duration duration) => current = current.add(duration);
}

class _FakeAccountRemote implements AccountRemoteDataSource {
  final Map<String, AccountEntity> docs = {};
  final Set<String> failingIds = {};
  Future<void> Function()? onBeforeUpsert;
  int upsertCalls = 0;

  @override
  Future<void> upsertAccount(AccountEntity account) async {
    upsertCalls++;
    final hook = onBeforeUpsert;
    if (hook != null) {
      onBeforeUpsert = null;
      await hook();
    }
    if (failingIds.contains(account.remoteId)) {
      throw Exception('Firestore no disponible');
    }
    docs[account.remoteId] = account;
  }

  @override
  Future<RemoteSnapshot<AccountEntity>> fetchAccounts() async {
    return RemoteSnapshot(docs.values.toList());
  }
}

class _FakeCategoryRemote implements CategoryRemoteDatasource {
  final Map<String, CategoryEntity> docs = {};

  @override
  Future<void> upsertCategory(CategoryEntity category) async {
    docs[category.remoteId] = category;
  }

  @override
  Future<RemoteSnapshot<CategoryEntity>> fetchCategories() async {
    return RemoteSnapshot(docs.values.toList());
  }
}

class _FakeTransactionRemote implements TransactionRemoteDataSource {
  final Map<String, TransactionEntity> docs = {};

  @override
  Future<void> upsertTransaction(TransactionEntity transaction) async {
    docs[transaction.remoteId] = transaction;
  }

  @override
  Future<RemoteSnapshot<TransactionEntity>> fetchTransactions() async {
    return RemoteSnapshot(docs.values.toList());
  }
}

void main() {
  late AppDatabase database;
  late _TestClock clock;
  late AccountLocalDataSourceImpl accountLocal;
  late CategoryLocalDataSourceImpl categoryLocal;
  late TransactionLocalDataSourceImpl transactionLocal;
  late OutboxLocalDataSourceImpl outbox;
  late _FakeAccountRemote accountRemote;
  late _FakeCategoryRemote categoryRemote;
  late _FakeTransactionRemote transactionRemote;
  late SyncEngine engine;

  setUp(() {
    database = AppDatabase.forTesting(NativeDatabase.memory());
    clock = _TestClock(DateTime.utc(2026, 5, 1, 8));
    outbox = OutboxLocalDataSourceImpl(
      database: database,
      vaultId: 'vault-1',
      clock: clock.call,
    );
    accountLocal = AccountLocalDataSourceImpl(
      database: database,
      vaultId: 'vault-1',
      clock: clock.call,
      outbox: outbox,
    );
    categoryLocal = CategoryLocalDataSourceImpl(
      database: database,
      vaultId: 'vault-1',
      clock: clock.call,
      outbox: outbox,
    );
    transactionLocal = TransactionLocalDataSourceImpl(
      database: database,
      vaultId: 'vault-1',
      clock: clock.call,
      outbox: outbox,
    );
    accountRemote = _FakeAccountRemote();
    categoryRemote = _FakeCategoryRemote();
    transactionRemote = _FakeTransactionRemote();

    engine = SyncEngine(
      database: database,
      outbox: outbox,
      clock: clock.call,
      targets: [
        AccountSyncTarget(local: accountLocal, remote: accountRemote),
        CategorySyncTarget(local: categoryLocal, remote: categoryRemote),
        TransactionSyncTarget(
          local: transactionLocal,
          remote: transactionRemote,
        ),
      ],
    );
  });

  tearDown(() async {
    await engine.dispose();
    await database.close();
  });

  Future<AccountData> rawAccount(String remoteId) {
    return (database.select(
      database.accounts,
    )..where((a) => a.remoteId.equals(remoteId))).getSingle();
  }

  test('publica lo pendiente y deja la fila sincronizada', () async {
    await accountLocal.saveAccount(
      _account('account-1', 'Banco', balance: 400),
    );
    expect(await outbox.pendingCount(), 1);

    final summary = await engine.drain();

    expect(summary.pushed, 1);
    expect(summary.failed, 0);
    expect(await outbox.pendingCount(), 0);
    expect(accountRemote.docs['account-1']!.name, 'Banco');
    expect(accountRemote.docs['account-1']!.balance, 400);
    expect((await rawAccount('account-1')).syncStatus, SyncStatus.synced);
  });

  test(
    'un fallo remoto deja la intención para reintentar con backoff',
    () async {
      accountRemote.failingIds.add('account-1');
      await accountLocal.saveAccount(_account('account-1', 'Banco'));

      final first = await engine.drain();

      expect(first.failed, 1);
      expect(await outbox.pendingCount(), 1);

      final entry =
          (await database.select(database.outboxEntries).get()).single;
      expect(entry.attempts, 1);
      expect(entry.lastError, contains('Firestore no disponible'));
      expect(entry.nextAttemptAt, isNotNull);
      expect(
        (await rawAccount('account-1')).syncStatus,
        isNot(SyncStatus.synced),
      );

      // Antes del backoff no se reintenta.
      expect((await engine.drain()).failed, 0);
      final untouched =
          (await database.select(database.outboxEntries).get()).single;
      expect(untouched.attempts, 1);

      // Pasado el backoff y con el remoto sano, se publica.
      accountRemote.failingIds.clear();
      clock.advance(const Duration(minutes: 1));
      final second = await engine.drain();

      expect(second.pushed, 1);
      expect(await outbox.pendingCount(), 0);
      expect((await rawAccount('account-1')).syncStatus, SyncStatus.synced);
    },
  );

  test(
    'si la fila cambia durante el envío se reenvía el estado nuevo',
    () async {
      await accountLocal.saveAccount(_account('account-1', 'Viejo'));

      accountRemote.onBeforeUpsert = () async {
        clock.advance(const Duration(seconds: 30));
        await accountLocal.saveAccount(_account('account-1', 'Nuevo'));
      };

      final first = await engine.drain();

      expect(first.deferred, 1);
      expect(accountRemote.docs['account-1']!.name, 'Viejo');
      expect(await outbox.pendingCount(), 1);
      expect(
        (await rawAccount('account-1')).syncStatus,
        SyncStatus.pendingUpdate,
      );

      clock.advance(const Duration(seconds: 5));
      final second = await engine.drain();

      expect(second.pushed, 1);
      expect(accountRemote.docs['account-1']!.name, 'Nuevo');
      expect(await outbox.pendingCount(), 0);
    },
  );

  test('el tombstone de un movimiento se publica con deletedAt', () async {
    await accountLocal.saveAccount(
      _account('account-1', 'Banco', balance: 1000),
    );
    await transactionLocal.saveTransaction(_income('tx-1', 150));

    await engine.drain();
    expect(transactionRemote.docs['tx-1']!.deletedAt, isNull);

    clock.advance(const Duration(minutes: 1));
    await transactionLocal.deleteTransaction('tx-1');
    final summary = await engine.drain();

    expect(summary.pushed, greaterThanOrEqualTo(1));
    expect(transactionRemote.docs['tx-1']!.deletedAt, isNotNull);
    expect(await outbox.pendingCount(), 0);
  });

  test('los tombstones viejos ya sincronizados se purgan localmente', () async {
    await accountLocal.saveAccount(_account('account-1', 'Banco'));
    await engine.drain();

    clock.advance(const Duration(minutes: 1));
    await accountLocal.deleteAccount('account-1');
    await engine.drain();
    expect(await rawAccount('account-1'), isNotNull);

    clock.advance(const Duration(days: 31));
    final summary = await engine.drain();

    expect(summary.purgedTombstones, 1);
    final remaining = await database.select(database.accounts).get();
    expect(remaining, isEmpty);
  });

  test('un tombstone pendiente no se purga antes de publicarse', () async {
    await accountLocal.saveAccount(_account('account-1', 'Banco'));
    await engine.drain();
    clock.advance(const Duration(minutes: 1));
    await accountLocal.deleteAccount('account-1');

    clock.advance(const Duration(days: 60));
    // Sin enviar: la intención sigue pendiente y la fila no se purga.
    final remaining = await database.select(database.accounts).get();
    expect(remaining, hasLength(1));
    expect(remaining.single.deletedAt, isNotNull);
    expect(remaining.single.syncStatus, SyncStatus.pendingDelete);
  });

  test('el backoff crece exponencialmente y se corta en el máximo', () {
    expect(engine.retryDelayFor(1), const Duration(seconds: 2));
    expect(engine.retryDelayFor(2), const Duration(seconds: 4));
    expect(engine.retryDelayFor(3), const Duration(seconds: 8));
    expect(engine.retryDelayFor(4), const Duration(seconds: 16));
    expect(engine.retryDelayFor(20), SyncEngine.maxRetryDelay);
  });

  test('las llamadas concurrentes comparten una sola pasada', () async {
    await accountLocal.saveAccount(_account('account-1', 'Banco'));

    final results = await Future.wait([engine.drain(), engine.drain()]);

    expect(results.first.pushed, 1);
    expect(results.last.pushed, 1);
    // Se envió una sola vez.
    expect(accountRemote.upsertCalls, 1);
  });

  test('una intención huérfana (fila ya inexistente) se descarta', () async {
    await accountLocal.saveAccount(_account('account-1', 'Banco'));
    await database.delete(database.accounts).go();

    final summary = await engine.drain();

    expect(summary.discarded, 1);
    expect(summary.failed, 0);
    expect(await outbox.pendingCount(), 0);
  });

  test('publicar la cuenta archivada usa su tombstone', () async {
    await accountLocal.saveAccount(_account('account-1', 'Banco'));
    await engine.drain();
    clock.advance(const Duration(minutes: 1));
    await accountLocal.deleteAccount('account-1');

    await engine.drain();

    expect(accountRemote.docs['account-1']!.deletedAt, isNotNull);
  });

  test('markSynced de un datasource local respeta el sello', () async {
    await accountLocal.saveAccount(_account('account-1', 'Banco'));
    final row = await rawAccount('account-1');

    expect(
      await accountLocal.markSynced('account-1', row.updatedAt + 1),
      isFalse,
    );
    expect(await accountLocal.markSynced('account-1', row.updatedAt), isTrue);
    expect((await rawAccount('account-1')).syncStatus, SyncStatus.synced);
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

IncomeEntity _income(String remoteId, double amount) {
  return IncomeEntity(
    id: '',
    remoteId: remoteId,
    amount: amount,
    note: 'ingreso',
    date: DateTime(2026, 5, 1),
    isPrivate: false,
    ownerId: 'user-1',
    vaultId: 'vault-1',
    accountId: 'account-1',
    categoryId: '',
  );
}
