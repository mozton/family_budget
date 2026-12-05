import 'package:drift/native.dart';
import 'package:family_budget/core/database/app_database.dart';
import 'package:family_budget/core/database/sync_columns.dart';
import 'package:family_budget/features/finance/accounts/data/datasources/account_local_datasource_impl.dart';
import 'package:family_budget/features/finance/accounts/domain/entities/account_entity.dart';
import 'package:family_budget/features/finance/sync/data/models/remote_snapshot.dart';
import 'package:family_budget/features/finance/transactions/data/datasources/transaction_local_datasource_impl.dart';
import 'package:family_budget/features/finance/transactions/domain/entities/income_entity.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

class _TestClock {
  DateTime current;

  _TestClock(this.current);

  DateTime call() => current;

  void advance(Duration duration) => current = current.add(duration);
}

void main() {
  late AppDatabase database;
  late _TestClock clock;
  late AccountLocalDataSourceImpl accounts;

  setUp(() {
    database = AppDatabase.forTesting(NativeDatabase.memory());
    clock = _TestClock(DateTime.utc(2026, 4, 1, 10));
    accounts = AccountLocalDataSourceImpl(
      database: database,
      vaultId: 'vault-1',
      clock: clock.call,
    );
  });

  tearDown(() async {
    await database.close();
  });

  Future<AccountData> rawAccount(String remoteId) {
    return (database.select(
      database.accounts,
    )..where((a) => a.remoteId.equals(remoteId))).getSingle();
  }

  /// Simula una descarga remota previa: deja las cuentas como sincronizadas.
  ///
  /// El snapshot debe incluir todas las cuentas que se quieran conservar,
  /// porque la reconciliación interpreta la ausencia como borrado.
  Future<void> seedFromRemote(List<({String id, String name})> seeds) async {
    clock.advance(const Duration(seconds: 1));
    await accounts.applyRemoteAccounts(
      RemoteSnapshot([
        for (final seed in seeds)
          _account(seed.id, seed.name, updatedAt: clock.current),
      ]),
    );
  }

  test(
    'un documento remoto más nuevo actualiza la fila y la marca sincronizada',
    () async {
      await accounts.saveAccount(_account('account-1', 'Banco', balance: 100));

      final result = await accounts.applyRemoteAccounts(
        RemoteSnapshot([
          _account(
            'account-1',
            'Banco (desde el otro móvil)',
            balance: 900,
            updatedAt: clock.current.add(const Duration(minutes: 10)),
          ),
        ]),
      );

      expect(result.applied, 1);
      expect(result.keptLocal, 0);

      final row = await rawAccount('account-1');
      expect(row.name, 'Banco (desde el otro móvil)');
      expect(row.balance, 900);
      expect(row.syncStatus, SyncStatus.synced);
    },
  );

  test(
    'un snapshot remoto más viejo no pisa una fila ya sincronizada',
    () async {
      await seedFromRemote([(id: 'account-1', name: 'Banco')]);

      final result = await accounts.applyRemoteAccounts(
        RemoteSnapshot([
          _account(
            'account-1',
            'Banco (versión vieja)',
            updatedAt: clock.current.subtract(const Duration(minutes: 10)),
          ),
        ]),
      );

      expect(result.keptLocal, 1);
      expect((await accounts.getAccounts()).single.name, 'Banco');
    },
  );

  test('un cambio local pendiente más reciente no se pisa', () async {
    await accounts.saveAccount(_account('account-1', 'Local', balance: 250));

    final result = await accounts.applyRemoteAccounts(
      RemoteSnapshot([
        _account(
          'account-1',
          'Remoto viejo',
          balance: 100,
          updatedAt: clock.current.subtract(const Duration(minutes: 5)),
        ),
      ]),
    );

    expect(result.keptLocal, 1);
    final row = await rawAccount('account-1');
    expect(row.name, 'Local');
    expect(row.syncStatus, SyncStatus.pendingCreate);
  });

  test('una cuenta borrada en otro dispositivo se oculta localmente', () async {
    await seedFromRemote([
      (id: 'account-1', name: 'Banco'),
      (id: 'account-2', name: 'Ahorros'),
    ]);

    // El otro dispositivo borró account-2: el snapshot ya no lo trae.
    final result = await accounts.applyRemoteAccounts(
      RemoteSnapshot([
        _account('account-1', 'Banco', updatedAt: clock.current),
      ]),
    );

    expect(result.removed, 1);
    final visible = await accounts.getAccounts();
    expect(visible.map((e) => e.name), ['Banco']);

    final deleted = await rawAccount('account-2');
    expect(deleted.deletedAt, isNotNull);
    expect(deleted.syncStatus, SyncStatus.synced);
  });

  test('un snapshot desde la caché offline no borra nada', () async {
    await seedFromRemote([
      (id: 'account-1', name: 'Banco'),
      (id: 'account-2', name: 'Ahorros'),
    ]);

    final result = await accounts.applyRemoteAccounts(
      RemoteSnapshot([
        _account('account-1', 'Banco', updatedAt: clock.current),
      ], fromCache: true),
    );

    expect(result.removed, 0);
    expect(await accounts.getAccounts(), hasLength(2));
    expect((await rawAccount('account-2')).deletedAt, isNull);
  });

  test(
    'una fila con cambios pendientes no se borra por ausencia remota',
    () async {
      await seedFromRemote([(id: 'account-1', name: 'Banco')]);

      // Edición local pendiente.
      clock.advance(const Duration(minutes: 1));
      await accounts.saveAccount(_account('account-1', 'Banco editado'));

      // Snapshot remoto vacío: el documento todavía no tiene la edición.
      final result = await accounts.applyRemoteAccounts(
        const RemoteSnapshot<AccountEntity>([]),
      );

      expect(result.removed, 0);
      expect((await accounts.getAccounts()).single.name, 'Banco editado');
    },
  );

  test('un tombstone remoto más nuevo borra la fila local', () async {
    await seedFromRemote([(id: 'account-1', name: 'Banco')]);

    clock.advance(const Duration(minutes: 1));
    final deletedAt = clock.current;
    await accounts.applyRemoteAccounts(
      RemoteSnapshot([
        _account(
          'account-1',
          'Banco',
          updatedAt: deletedAt,
          deletedAt: deletedAt,
        ),
      ]),
    );

    expect(await accounts.getAccounts(), isEmpty);
    expect((await rawAccount('account-1')).deletedAt, isNotNull);
  });

  test('un tombstone local no se resucita con un remoto más viejo', () async {
    await seedFromRemote([(id: 'account-1', name: 'Banco')]);

    clock.advance(const Duration(minutes: 1));
    await accounts.deleteAccount('account-1');

    final result = await accounts.applyRemoteAccounts(
      RemoteSnapshot([
        _account(
          'account-1',
          'Banco',
          updatedAt: clock.current.subtract(const Duration(minutes: 10)),
        ),
      ]),
    );

    expect(result.keptLocal, 1);
    expect(await accounts.getAccounts(), isEmpty);
  });

  test('un remoto más nuevo que el tombstone resucita la cuenta', () async {
    await seedFromRemote([(id: 'account-1', name: 'Banco')]);

    clock.advance(const Duration(minutes: 1));
    await accounts.deleteAccount('account-1');

    await accounts.applyRemoteAccounts(
      RemoteSnapshot([
        _account(
          'account-1',
          'Banco recuperado',
          updatedAt: clock.current.add(const Duration(minutes: 5)),
        ),
      ]),
    );

    final visible = await accounts.getAccounts();
    expect(visible.single.name, 'Banco recuperado');
    expect((await rawAccount('account-1')).deletedAt, isNull);
  });

  test(
    'un snapshot remoto de transacciones no vuelve a aplicar efectos',
    () async {
      final transactionLocal = TransactionLocalDataSourceImpl(
        database: database,
        vaultId: 'vault-1',
        clock: clock.call,
      );
      await accounts.saveAccount(_account('account-1', 'Banco', balance: 1000));
      await transactionLocal.saveTransaction(
        IncomeEntity(
          id: '',
          remoteId: 'tx-local',
          amount: 100,
          note: 'local',
          date: DateTime(2026, 4, 1),
          isPrivate: false,
          ownerId: 'user-1',
          vaultId: 'vault-1',
          accountId: 'account-1',
          categoryId: '',
        ),
      );
      expect((await accounts.getAccounts()).single.balance, 1100);

      // Llega el mismo movimiento desde el remoto: no se reaplica el efecto.
      await transactionLocal.applyRemoteTransactions(
        RemoteSnapshot([
          IncomeEntity(
            id: '',
            remoteId: 'tx-local',
            amount: 100,
            note: 'local',
            date: DateTime(2026, 4, 1),
            isPrivate: false,
            ownerId: 'user-1',
            vaultId: 'vault-1',
            accountId: 'account-1',
            categoryId: '',
            updatedAt: clock.current.add(const Duration(minutes: 1)),
          ),
        ]),
      );

      expect((await accounts.getAccounts()).single.balance, 1100);
      expect(await transactionLocal.getTransactions(), hasLength(1));
    },
  );
}

AccountEntity _account(
  String remoteId,
  String name, {
  double balance = 0,
  DateTime? updatedAt,
  DateTime? deletedAt,
}) {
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
    updatedAt: updatedAt,
    deletedAt: deletedAt,
  );
}
