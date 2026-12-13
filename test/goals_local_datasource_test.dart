import 'package:drift/drift.dart' hide isNotNull, isNull;
import 'package:drift/native.dart';
import 'package:family_budget/core/database/app_database.dart';
import 'package:family_budget/core/database/sync_columns.dart';
import 'package:family_budget/features/finance/goals/data/datasources/goal_local_datasource_impl.dart';
import 'package:family_budget/features/finance/goals/domain/entities/goal_entity.dart';
import 'package:family_budget/features/finance/sync/data/models/outbox_table.dart';
import 'package:family_budget/features/finance/sync/data/models/remote_snapshot.dart';
import 'package:family_budget/features/finance/transactions/data/models/transaction_table.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

const _vaultId = 'vault-1';
const _userId = 'user-1';
const _savingsId = 'account-savings';
const _cashId = 'account-cash';

GoalEntity _goal({
  String remoteId = 'goal-trip',
  String name = 'Viaje a Punta Cana',
  double target = 60000,
  String? vaultId = _vaultId,
  bool isArchived = false,
  DateTime? updatedAt,
  DateTime? deletedAt,
}) {
  return GoalEntity(
    id: '',
    remoteId: remoteId,
    name: name,
    targetAmount: target,
    icon: const IconData(0xe000),
    color: const Color(0xFF7C3AED),
    isArchived: isArchived,
    ownerId: _userId,
    vaultId: vaultId,
    updatedAt: updatedAt,
    deletedAt: deletedAt,
  );
}

void main() {
  late AppDatabase database;
  late GoalLocalDataSourceImpl local;

  setUp(() async {
    database = AppDatabase.forTesting(NativeDatabase.memory());
    local = GoalLocalDataSourceImpl(database: database, vaultId: _vaultId);

    final now = DateTime.utc(2026, 12, 12, 9);
    // Cuenta de ahorro de la bóveda y una cuenta normal.
    await database.into(database.accounts).insert(
      AccountsCompanion.insert(
        remoteId: const Value(_savingsId),
        name: 'Ahorros',
        iconCodePoint: 0xe000,
        colorValue: 0xFF7C3AED,
        type: 1,
        isSavings: const Value(true),
        ownerId: _userId,
        vaultId: const Value(_vaultId),
        date: now,
        updatedAt: Value(epochMillis(now)),
      ),
    );
    await database.into(database.accounts).insert(
      AccountsCompanion.insert(
        remoteId: const Value(_cashId),
        name: 'Efectivo',
        iconCodePoint: 0xe000,
        colorValue: 0xFF7C3AED,
        type: 1,
        balance: const Value(5000),
        ownerId: _userId,
        vaultId: const Value(_vaultId),
        date: now,
        updatedAt: Value(epochMillis(now)),
      ),
    );
  });

  tearDown(() async => database.close());

  Future<void> aporte({
    required String remoteId,
    required String from,
    required String to,
    required double amount,
    int? deletedAt,
  }) async {
    final now = DateTime.utc(2026, 12, 12, 10);
    await database.into(database.transactions).insert(
      TransactionsCompanion.insert(
        remoteId: Value(remoteId),
        amount: Value(amount),
        note: 'Meta: Viaje a Punta Cana',
        date: now,
        ownerId: _userId,
        vaultId: const Value(_vaultId),
        type: TransactionType.transfer,
        fromAccountId: Value(from),
        toAccountId: Value(to),
        goalRemoteId: const Value('goal-trip'),
        deletedAt: Value(deletedAt),
        updatedAt: Value(epochMillis(now)),
      ),
    );
  }

  test('guarda una meta y la devuelve con progreso cero', () async {
    await local.saveGoal(_goal());

    final goals = await local.getGoals();

    expect(goals, hasLength(1));
    expect(goals.single.name, 'Viaje a Punta Cana');
    expect(goals.single.savedAmount, 0);
    expect(goals.single.progress, 0);
    expect(goals.single.isAchieved, isFalse);
  });

  test('guardar encola la intención de publicar la meta', () async {
    await local.saveGoal(_goal());

    final pendientes = await local.outbox.dueEntries();
    expect(pendientes, hasLength(1));
    expect(pendientes.single.entityType, OutboxEntityType.goal);
    expect(pendientes.single.operation, OutboxOperation.upsert);
    expect(pendientes.single.entityRemoteId, 'goal-trip');
  });

  test('el progreso suma lo que entra al ahorro y resta lo que sale', () async {
    await local.saveGoal(_goal());
    await aporte(
      remoteId: 'tx-aporte',
      from: _cashId,
      to: _savingsId,
      amount: 10000,
    );
    await aporte(
      remoteId: 'tx-retiro',
      from: _savingsId,
      to: _cashId,
      amount: 4000,
    );

    final goal = (await local.getGoals()).single;

    expect(goal.savedAmount, 6000);
    expect(goal.remaining, 54000);
    expect(goal.progress, closeTo(0.1, 0.0001));
  });

  test('un aporte borrado no cuenta para el progreso', () async {
    await local.saveGoal(_goal());
    await aporte(
      remoteId: 'tx-aporte',
      from: _cashId,
      to: _savingsId,
      amount: 10000,
    );
    await aporte(
      remoteId: 'tx-borrado',
      from: _cashId,
      to: _savingsId,
      amount: 9000,
      deletedAt: epochMillis(DateTime.utc(2026, 12, 12, 11)),
    );

    expect((await local.getGoals()).single.savedAmount, 10000);
  });

  test('un movimiento normal (sin meta) no influye en ninguna meta', () async {
    await local.saveGoal(_goal());
    final now = DateTime.utc(2026, 12, 12, 10);
    await database.into(database.transactions).insert(
      TransactionsCompanion.insert(
        remoteId: const Value('tx-normal'),
        amount: const Value(3000),
        note: 'transferencia normal',
        date: now,
        ownerId: _userId,
        vaultId: const Value(_vaultId),
        type: TransactionType.transfer,
        fromAccountId: const Value(_cashId),
        toAccountId: const Value(_savingsId),
        updatedAt: Value(epochMillis(now)),
      ),
    );

    expect((await local.getGoals()).single.savedAmount, 0);
  });

  test('borrar la meta la deja como tombstone y no toca el ahorro', () async {
    await local.saveGoal(_goal());
    await aporte(
      remoteId: 'tx-aporte',
      from: _cashId,
      to: _savingsId,
      amount: 10000,
    );

    await local.deleteGoal('goal-trip');

    expect(await local.getGoals(), isEmpty);

    final row = await database.select(database.goals).getSingle();
    expect(row.deletedAt, isNotNull);
    expect(row.syncStatus, SyncStatus.pendingDelete);

    // El movimiento del aporte sigue vivo: borrar la meta no devuelve dinero.
    final tx = await (database.select(database.transactions)
          ..where((t) => t.remoteId.equals('tx-aporte')))
        .getSingle();
    expect(tx.deletedAt, isNull);

    final operations = (await local.outbox.dueEntries())
        .map((entry) => entry.operation)
        .toList();
    expect(operations, contains(OutboxOperation.delete));
  });

  test('una meta guardada sin bóveda se adopta y aparece en la lista',
      () async {
    // Fila creada por la versión con el bug: vaultId vacío.
    final now = DateTime.utc(2026, 12, 12, 9);
    await database.into(database.goals).insert(
      GoalsCompanion.insert(
        remoteId: const Value('goal-huerfana'),
        name: 'Nevera nueva',
        targetAmount: 30000,
        iconCodePoint: 0xe000,
        colorValue: 0xFF7C3AED,
        ownerId: _userId,
        vaultId: const Value(''),
        date: now,
        updatedAt: Value(epochMillis(now)),
      ),
    );

    final goals = await local.getGoals();

    expect(goals.map((g) => g.remoteId), contains('goal-huerfana'));
    final row = await (database.select(database.goals)
          ..where((g) => g.remoteId.equals('goal-huerfana')))
        .getSingle();
    expect(row.vaultId, _vaultId);
    expect(row.syncStatus, SyncStatus.pendingCreate);

    final pendientes = await local.outbox.dueEntries();
    expect(
      pendientes.map((entry) => entry.entityRemoteId),
      contains('goal-huerfana'),
    );
  });

  test('las metas quedan aisladas por bóveda', () async {
    final otraBoveda = GoalLocalDataSourceImpl(
      database: database,
      vaultId: 'vault-2',
    );

    await local.saveGoal(_goal());
    await otraBoveda.saveGoal(_goal(remoteId: 'goal-otro', vaultId: 'vault-2'));

    final dePrimera = await local.getGoals();
    final deSegunda = await otraBoveda.getGoals();

    expect(dePrimera.map((g) => g.remoteId), ['goal-trip']);
    expect(deSegunda.map((g) => g.remoteId), ['goal-otro']);
  });

  test('aplica una meta nueva que llega del remoto', () async {
    final remota = _goal(
      remoteId: 'goal-remota',
      name: 'Nevera nueva',
      updatedAt: DateTime.utc(2026, 12, 12, 12),
    );

    final result = await local.applyRemoteGoals(
      RemoteSnapshot<GoalEntity>([remota]),
    );

    expect(result.applied, 1);
    final goals = await local.getGoals();
    expect(goals.single.remoteId, 'goal-remota');
    expect(goals.single.savedAmount, 0);

    final row = await database.select(database.goals).getSingle();
    expect(row.syncStatus, SyncStatus.synced);
  });

  test('un cambio local pendiente no lo pisa el remoto más viejo', () async {
    await local.saveGoal(_goal(name: 'Nombre local'));

    final remota = _goal(
      name: 'Nombre remoto viejo',
      updatedAt: DateTime.utc(2020, 1, 1),
    );
    final result = await local.applyRemoteGoals(
      RemoteSnapshot<GoalEntity>([remota]),
    );

    expect(result.keptLocal, 1);
    expect((await local.getGoals()).single.name, 'Nombre local');
  });

  test('un tombstone remoto de una meta que no existe localmente se ignora',
      () async {
    final remota = _goal(
      remoteId: 'goal-borrada',
      deletedAt: DateTime.utc(2026, 12, 12, 12),
      updatedAt: DateTime.utc(2026, 12, 12, 12),
    );

    await local.applyRemoteGoals(RemoteSnapshot<GoalEntity>([remota]));

    expect(await local.getGoals(), isEmpty);
    expect(await database.select(database.goals).get(), isEmpty);
  });
}
