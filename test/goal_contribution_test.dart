import 'package:drift/native.dart';
import 'package:family_budget/core/database/app_database.dart';
import 'package:family_budget/features/finance/accounts/data/datasources/account_local_datasource_impl.dart';
import 'package:family_budget/features/finance/accounts/domain/entities/account_entity.dart';
import 'package:family_budget/features/finance/accounts/domain/repositories/account_repository.dart';
import 'package:family_budget/features/finance/goals/data/datasources/goal_local_datasource_impl.dart';
import 'package:family_budget/features/finance/goals/domain/entities/goal_entity.dart';
import 'package:family_budget/features/finance/goals/domain/usecases/contribute_to_goal.dart';
import 'package:family_budget/features/finance/goals/domain/usecases/ensure_savings_account.dart';
import 'package:family_budget/features/finance/goals/domain/usecases/withdraw_from_goal.dart';
import 'package:family_budget/features/finance/transactions/data/datasources/transaction_local_datasource_impl.dart';
import 'package:family_budget/features/finance/transactions/domain/entities/transaction_entity.dart';
import 'package:family_budget/features/finance/transactions/domain/repositories/transaction_repository.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

const _vaultId = 'vault-1';
const _userId = 'user-1';
const _cashId = 'account-cash';

void main() {
  late AppDatabase database;
  late AccountLocalDataSourceImpl accountLocal;
  late TransactionLocalDataSourceImpl transactionLocal;
  late GoalLocalDataSourceImpl goalLocal;
  late EnsureSavingsAccount ensureSavings;
  late ContributeToGoal contribute;
  late WithdrawFromGoal withdraw;
  late _TransactionsOverLocal transactionsRepo;

  setUp(() async {
    database = AppDatabase.forTesting(NativeDatabase.memory());
    accountLocal = AccountLocalDataSourceImpl(
      database: database,
      vaultId: _vaultId,
    );
    transactionLocal = TransactionLocalDataSourceImpl(
      database: database,
      vaultId: _vaultId,
      userId: _userId,
    );
    goalLocal = GoalLocalDataSourceImpl(
      database: database,
      vaultId: _vaultId,
    );

    final accountsRepo = _AccountsOverLocal(accountLocal);
    ensureSavings = EnsureSavingsAccount(
      accounts: accountsRepo,
      ownerId: _userId,
      vaultId: _vaultId,
    );
    transactionsRepo = _TransactionsOverLocal(transactionLocal);
    final transactions = transactionsRepo;
    contribute = ContributeToGoal(
      transactions: transactions,
      accounts: accountsRepo,
      ensureSavingsAccount: ensureSavings,
      ownerId: _userId,
      vaultId: _vaultId,
    );
    withdraw = WithdrawFromGoal(
      transactions: transactions,
      accounts: accountsRepo,
      ensureSavingsAccount: ensureSavings,
      ownerId: _userId,
      vaultId: _vaultId,
    );

    // Cuenta de uso diario con 5,000.
    await accountLocal.saveAccount(
      const AccountEntity(
        id: '',
        remoteId: _cashId,
        name: 'Efectivo',
        icon: IconData(0xe000),
        color: Color(0xFF1F2937),
        type: AccountType.cash,
        balance: 5000,
        isPrivate: false,
        ownerId: _userId,
        vaultId: _vaultId,
      ),
    );

    await goalLocal.saveGoal(
      const GoalEntity(
        id: '',
        remoteId: 'goal-trip',
        name: 'Viaje a Punta Cana',
        targetAmount: 60000,
        icon: IconData(0xe000),
        color: Color(0xFF7C3AED),
        ownerId: _userId,
        vaultId: _vaultId,
      ),
    );
  });

  tearDown(() async => database.close());

  Future<GoalEntity> leerMeta() async => (await goalLocal.getGoals()).single;

  Future<double> saldoDe(String remoteId) async {
    final accounts = await accountLocal.getAccounts();
    return accounts.firstWhere((a) => a.remoteId == remoteId).balance;
  }

  test('aportar mueve el dinero: baja la cuenta y sube el ahorro', () async {
    final goal = await leerMeta();

    await contribute(
      goal: goal,
      fromAccountRemoteId: _cashId,
      amount: 3000,
    );

    expect(await saldoDe(_cashId), 2000);
    final savings = await ensureSavings();
    expect(await saldoDe(savings.remoteId), 3000);
    expect((await leerMeta()).savedAmount, 3000);
  });

  test('la primera aportación crea «Ahorros» y la segunda la reutiliza',
      () async {
    final goal = await leerMeta();

    await contribute(goal: goal, fromAccountRemoteId: _cashId, amount: 1000);
    await contribute(goal: goal, fromAccountRemoteId: _cashId, amount: 1000);

    final accounts = await accountLocal.getAccounts();
    final savings = accounts.where((a) => a.isSavings).toList();

    expect(savings, hasLength(1));
    expect(savings.single.name, 'Ahorros');
    expect(savings.single.balance, 2000);
    expect((await leerMeta()).savedAmount, 2000);
  });

  test('un aporte sin saldo suficiente no mueve nada y lo dice', () async {
    final goal = await leerMeta();

    await expectLater(
      contribute(goal: goal, fromAccountRemoteId: _cashId, amount: 9000),
      throwsA(
        predicate(
          (error) => error.toString().contains('Saldo insuficiente'),
          'mensaje de saldo insuficiente',
        ),
      ),
    );

    expect(await saldoDe(_cashId), 5000);
    expect((await leerMeta()).savedAmount, 0);
  });

  test('no se puede aportar desde la propia cuenta de ahorro', () async {
    final goal = await leerMeta();
    final savings = await ensureSavings();

    await expectLater(
      contribute(
        goal: goal,
        fromAccountRemoteId: savings.remoteId,
        amount: 100,
      ),
      throwsA(isA<ArgumentError>()),
    );
  });

  test('retirar devuelve el dinero y baja el progreso', () async {
    final goal = await leerMeta();
    await contribute(goal: goal, fromAccountRemoteId: _cashId, amount: 3000);

    await withdraw(
      goal: await leerMeta(),
      toAccountRemoteId: _cashId,
      amount: 1000,
    );

    expect(await saldoDe(_cashId), 3000);
    expect((await leerMeta()).savedAmount, 2000);
  });

  test('no se puede retirar más de lo ahorrado en la meta', () async {
    final goal = await leerMeta();
    await contribute(goal: goal, fromAccountRemoteId: _cashId, amount: 1000);

    await expectLater(
      withdraw(
        goal: await leerMeta(),
        toAccountRemoteId: _cashId,
        amount: 5000,
      ),
      throwsA(
        predicate(
          (error) => error.toString().contains('ahorrado'),
          'mensaje de retiro mayor que lo ahorrado',
        ),
      ),
    );

    expect((await leerMeta()).savedAmount, 1000);
  });

  test('borrar el aporte desde Movimientos lo deshace en la meta', () async {
    final goal = await leerMeta();
    final transfer = await contribute(
      goal: goal,
      fromAccountRemoteId: _cashId,
      amount: 2000,
    );
    expect((await leerMeta()).savedAmount, 2000);

    await transactionsRepo.delete(transfer.remoteId);

    expect((await leerMeta()).savedAmount, 0);
    expect(await saldoDe(_cashId), 5000);
  });

  test('editar el aporte revierte el anterior y conserva la etiqueta', () async {
    final goal = await leerMeta();
    final transfer = await contribute(
      goal: goal,
      fromAccountRemoteId: _cashId,
      amount: 2000,
    );

    // El formulario de edición reconstruye la transferencia: debe arrastrar
    // `goalRemoteId` o la meta pierde el aporte.
    await transactionsRepo.update(transfer.copyWith(amount: 700));

    expect((await leerMeta()).savedAmount, 700);
    expect(await saldoDe(_cashId), 4300);
  });

  test('una meta en USD usa una cuenta de ahorro en dólares aparte', () async {
    // Cuenta de dólares con 300.
    await accountLocal.saveAccount(
      const AccountEntity(
        id: '',
        remoteId: 'account-usd',
        name: 'Dólares',
        icon: IconData(0xe000),
        color: Color(0xFF1F2937),
        type: AccountType.cash,
        balance: 300,
        currency: 'USD',
        isPrivate: false,
        ownerId: _userId,
        vaultId: _vaultId,
      ),
    );
    await goalLocal.saveGoal(
      const GoalEntity(
        id: '',
        remoteId: 'goal-usd',
        name: 'Laptop',
        targetAmount: 1000,
        icon: IconData(0xe000),
        color: Color(0xFF7C3AED),
        currency: 'USD',
        ownerId: _userId,
        vaultId: _vaultId,
      ),
    );
    final metaUsd = (await goalLocal.getGoals())
        .firstWhere((g) => g.remoteId == 'goal-usd');

    await contribute(
      goal: metaUsd,
      fromAccountRemoteId: 'account-usd',
      amount: 100,
    );

    final accounts = await accountLocal.getAccounts();
    final ahorroUsd = accounts.where((a) => a.isSavings && a.currency == 'USD');
    expect(ahorroUsd, hasLength(1));
    expect(ahorroUsd.single.name, 'Ahorros USD');
    expect(ahorroUsd.single.balance, 100);

    // La cuenta en dólares baja en dólares.
    final usd = accounts.firstWhere((a) => a.remoteId == 'account-usd');
    expect(usd.balance, 200);

    // El ahorro en pesos no se toca.
    final ahorroDop = accounts.where(
      (a) => a.isSavings && a.currency == 'DOP',
    );
    expect(ahorroDop, isEmpty);

    final actualizada = (await goalLocal.getGoals())
        .firstWhere((g) => g.remoteId == 'goal-usd');
    expect(actualizada.savedAmount, 100);
  });

  test('una meta en dólares no acepta aportes desde cuentas en pesos',
      () async {
    await goalLocal.saveGoal(
      const GoalEntity(
        id: '',
        remoteId: 'goal-usd-2',
        name: 'Laptop',
        targetAmount: 1000,
        icon: IconData(0xe000),
        color: Color(0xFF7C3AED),
        currency: 'USD',
        ownerId: _userId,
        vaultId: _vaultId,
      ),
    );
    final metaUsd = (await goalLocal.getGoals())
        .firstWhere((g) => g.remoteId == 'goal-usd-2');

    await expectLater(
      contribute(
        goal: metaUsd,
        fromAccountRemoteId: _cashId,
        amount: 100,
      ),
      throwsA(
        predicate(
          (error) => error.toString().contains('es en USD'),
          'aviso de moneda de la meta',
        ),
      ),
    );
  });

  test('el aporte a una meta privada se registra también como privado',
      () async {
    await goalLocal.saveGoal(
      const GoalEntity(
        id: '',
        remoteId: 'goal-secret',
        name: 'Regalo',
        targetAmount: 1000,
        icon: IconData(0xe000),
        color: Color(0xFF7C3AED),
        isPrivate: true,
        ownerId: _userId,
        vaultId: _vaultId,
      ),
    );
    final privada = (await goalLocal.getGoals())
        .firstWhere((g) => g.remoteId == 'goal-secret');

    final transfer = await contribute(
      goal: privada,
      fromAccountRemoteId: _cashId,
      amount: 500,
    );

    expect(transfer.isPrivate, isTrue);
    expect(transfer.goalRemoteId, 'goal-secret');
    expect(privada.progress, 0, reason: 'la meta aún no se ha recargado');
  });

  test('archivar la meta impide aportar', () async {
    final goal = await leerMeta();
    await goalLocal.saveGoal(
      GoalEntity(
        id: '',
        remoteId: goal.remoteId,
        name: goal.name,
        targetAmount: goal.targetAmount,
        icon: goal.icon,
        color: goal.color,
        isArchived: true,
        ownerId: _userId,
        vaultId: _vaultId,
        updatedAt: goal.updatedAt,
      ),
    );

    await expectLater(
      contribute(
        goal: (await leerMeta()),
        fromAccountRemoteId: _cashId,
        amount: 100,
      ),
      throwsA(
        predicate(
          (error) => error.toString().contains('archivada'),
          'mensaje de meta archivada',
        ),
      ),
    );
  });
}

/// Repositorio de cuentas sobre el datasource local real: el objetivo de la
/// prueba es el movimiento de saldos de verdad, no un doble que siempre acierta.
class _AccountsOverLocal implements AccountRepository {
  final AccountLocalDataSourceImpl local;

  _AccountsOverLocal(this.local);

  @override
  Future<List<AccountEntity>> getAccounts() => local.getAccounts();

  @override
  Future<void> saveAccount(AccountEntity account) => local.saveAccount(account);

  @override
  Future<void> updateAccount(AccountEntity account) =>
      local.updateAccount(account);

  @override
  Future<void> deleteAccount(String id) => local.deleteAccount(id);
}

class _TransactionsOverLocal implements TransactionRepository {
  final TransactionLocalDataSourceImpl local;

  _TransactionsOverLocal(this.local);

  @override
  Future<void> save(TransactionEntity transaction) =>
      local.saveTransaction(transaction);

  @override
  Future<List<TransactionEntity>> getAll() => local.getTransactions();

  @override
  Future<TransactionEntity> getById(String transactionId) async =>
      throw UnimplementedError();

  @override
  Future<void> update(TransactionEntity transaction) =>
      local.updateTransaction(transaction);

  @override
  Future<void> delete(String transactionId) =>
      local.deleteTransaction(transactionId);
}
