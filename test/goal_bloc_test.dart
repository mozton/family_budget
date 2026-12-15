import 'package:family_budget/features/finance/accounts/domain/entities/account_entity.dart';
import 'package:family_budget/features/finance/accounts/domain/repositories/account_repository.dart';
import 'package:family_budget/features/finance/goals/domain/entities/goal_entity.dart';
import 'package:family_budget/features/finance/goals/domain/repositories/goal_repository.dart';
import 'package:family_budget/features/finance/goals/domain/usecases/contribute_to_goal.dart';
import 'package:family_budget/features/finance/goals/domain/usecases/create_goal.dart';
import 'package:family_budget/features/finance/goals/domain/usecases/delete_goal.dart';
import 'package:family_budget/features/finance/goals/domain/usecases/ensure_savings_account.dart';
import 'package:family_budget/features/finance/goals/domain/usecases/get_goals.dart';
import 'package:family_budget/features/finance/goals/domain/usecases/update_goal.dart';
import 'package:family_budget/features/finance/goals/domain/usecases/withdraw_from_goal.dart';
import 'package:family_budget/features/finance/goals/presentation/bloc/goal_bloc.dart';
import 'package:family_budget/features/finance/goals/presentation/bloc/goal_event.dart';
import 'package:family_budget/features/finance/transactions/domain/entities/transaction_entity.dart';
import 'package:family_budget/features/finance/transactions/domain/entities/transfer_entity.dart';
import 'package:family_budget/features/finance/transactions/domain/repositories/transaction_repository.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

const _vaultId = 'vault-1';
const _userId = 'user-1';
const _cashId = 'account-cash';
const _savingsId = 'account-savings';

GoalEntity _goal({
  String remoteId = 'goal-trip',
  String name = 'Viaje',
  double target = 60000,
  double saved = 0,
  bool archived = false,
}) {
  return GoalEntity(
    id: '',
    remoteId: remoteId,
    name: name,
    targetAmount: target,
    icon: const IconData(0xe000),
    color: const Color(0xFF7C3AED),
    isArchived: archived,
    ownerId: _userId,
    vaultId: _vaultId,
    savedAmount: saved,
  );
}

void main() {
  late _FakeGoalRepository goals;
  late _FakeAccountRepository accounts;
  late _FakeTransactionRepository transactions;
  late GoalBloc bloc;

  setUp(() {
    goals = _FakeGoalRepository([_goal(saved: 1000)]);
    accounts = _FakeAccountRepository([
      const AccountEntity(
        id: '',
        remoteId: _savingsId,
        name: 'Ahorros',
        icon: IconData(0xe000),
        color: Color(0xFF7C3AED),
        type: AccountType.bank,
        balance: 1000,
        isSavings: true,
        isPrivate: false,
        ownerId: _userId,
        vaultId: _vaultId,
      ),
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
    ]);
    transactions = _FakeTransactionRepository();

    final ensure = EnsureSavingsAccount(
      accounts: accounts,
      ownerId: _userId,
      vaultId: _vaultId,
    );

    bloc = GoalBloc(
      getGoals: GetGoals(goals),
      createGoal: CreateGoal(goals),
      updateGoal: UpdateGoal(goals),
      deleteGoal: DeleteGoal(goals),
      contribute: ContributeToGoal(
        transactions: transactions,
        accounts: accounts,
        ensureSavingsAccount: ensure,
        ownerId: _userId,
        vaultId: _vaultId,
      ),
      withdraw: WithdrawFromGoal(
        transactions: transactions,
        accounts: accounts,
        ensureSavingsAccount: ensure,
        ownerId: _userId,
        vaultId: _vaultId,
      ),
      vaultId: _vaultId,
      ownerId: _userId,
    );
    addTearDown(bloc.close);
  });

  Future<void> settle() =>
      Future<void>.delayed(const Duration(milliseconds: 20));

  test('carga las metas y suma lo ahorrado solo de las activas', () async {
    goals.items = [
      _goal(saved: 1000),
      _goal(remoteId: 'goal-2', saved: 500),
      _goal(remoteId: 'goal-3', saved: 9000, archived: true),
    ];

    bloc.add(const LoadGoalsEvent());
    await settle();

    expect(bloc.state.goals, hasLength(3));
    expect(bloc.state.active, hasLength(2));
    expect(bloc.state.totalSaved, 1500);
    expect(bloc.state.totalTarget, 120000);
  });

  test('crear una meta la guarda y recarga la lista', () async {
    bloc.add(const LoadGoalsEvent());
    await settle();

    bloc.add(CreateGoalEvent(_goal(remoteId: 'goal-nueva', name: 'Nevera')));
    await settle();

    expect(goals.items.map((g) => g.name), contains('Nevera'));
    expect(bloc.state.infoMessage, 'Meta creada.');
    expect(bloc.state.errorMessage, isNull);
  });

  test('la meta creada queda sellada con la bóveda y el dueño', () async {
    // La pantalla no conoce la bóveda: si el BLoC no la estampa, la fila se
    // guarda con vaultId vacío y la lista (que filtra por bóveda) nunca la
    // muestra. Este es exactamente el bug que se corrigió.
    final sinBoveda = GoalEntity(
      id: '',
      remoteId: 'goal-huerfana',
      name: 'Nevera',
      targetAmount: 30000,
      icon: const IconData(0xe000),
      color: const Color(0xFF7C3AED),
    );

    bloc.add(CreateGoalEvent(sinBoveda));
    await settle();

    final guardada = goals.items.firstWhere(
      (g) => g.remoteId == 'goal-huerfana',
    );
    expect(guardada.vaultId, _vaultId);
    expect(guardada.ownerId, _userId);
  });

  test('abonar crea una transferencia etiquetada hacia la cuenta de ahorro',
      () async {
    bloc.add(const LoadGoalsEvent());
    await settle();
    final goal = bloc.state.byRemoteId('goal-trip')!;

    bloc.add(
      ContributeToGoalEvent(
        goal: goal,
        fromAccountRemoteId: _cashId,
        amount: 2000,
      ),
    );
    await settle();

    expect(transactions.saved, hasLength(1));
    final transfer = transactions.saved.single as TransferEntity;
    expect(transfer.fromAccountId, _cashId);
    expect(transfer.toAccountId, _savingsId);
    expect(transfer.goalRemoteId, 'goal-trip');
    expect(transfer.amount, 2000);
    expect(bloc.state.infoMessage, 'Aporte guardado.');
  });

  test('el error de negocio llega al estado sin prefijo técnico', () async {
    bloc.add(const LoadGoalsEvent());
    await settle();
    final goal = bloc.state.byRemoteId('goal-trip')!;
    transactions.error = Exception(
      'Saldo insuficiente en "Efectivo". Disponible: 500.00, '
      'necesitas: 900.00.',
    );

    bloc.add(
      ContributeToGoalEvent(
        goal: goal,
        fromAccountRemoteId: _cashId,
        amount: 900,
      ),
    );
    await settle();

    expect(bloc.state.errorMessage, startsWith('Saldo insuficiente'));
    expect(bloc.state.errorMessage, isNot(contains('Exception:')));
    expect(bloc.state.isSubmitting, isFalse);
  });

  test('eliminar una meta avisa al repositorio y sale de la lista', () async {
    bloc.add(const LoadGoalsEvent());
    await settle();

    bloc.add(const DeleteGoalEvent('goal-trip'));
    await settle();

    expect(goals.deleted, ['goal-trip']);
    expect(bloc.state.goals, isEmpty);
    expect(bloc.state.infoMessage, contains('El dinero sigue'));
  });

  test('retirar más de lo ahorrado no crea movimiento', () async {
    bloc.add(const LoadGoalsEvent());
    await settle();
    final goal = bloc.state.byRemoteId('goal-trip')!;

    bloc.add(
      WithdrawFromGoalEvent(
        goal: goal,
        toAccountRemoteId: _cashId,
        amount: 9000,
      ),
    );
    await settle();

    expect(transactions.saved, isEmpty);
    expect(bloc.state.errorMessage, contains('ahorrado'));
  });
}

class _FakeGoalRepository implements GoalRepository {
  List<GoalEntity> items;
  final List<String> deleted = [];

  _FakeGoalRepository(this.items);

  @override
  Future<List<GoalEntity>> getGoals() async => List.of(items);

  @override
  Future<GoalEntity> saveGoal(GoalEntity goal) async {
    items = [...items, goal];
    return goal;
  }

  @override
  Future<GoalEntity> updateGoal(GoalEntity goal) async {
    items = [
      for (final item in items)
        if (item.remoteId == goal.remoteId) goal else item,
    ];
    return goal;
  }

  @override
  Future<void> deleteGoal(String remoteId) async {
    deleted.add(remoteId);
    items = items.where((goal) => goal.remoteId != remoteId).toList();
  }
}

class _FakeAccountRepository implements AccountRepository {
  final List<AccountEntity> items;

  _FakeAccountRepository(this.items);

  @override
  Future<List<AccountEntity>> getAccounts() async => List.of(items);

  @override
  Future<void> saveAccount(AccountEntity account) async => items.add(account);

  @override
  Future<void> updateAccount(AccountEntity account) async {}

  @override
  Future<void> deleteAccount(String id) async {}
}

class _FakeTransactionRepository implements TransactionRepository {
  final List<TransactionEntity> saved = [];
  Object? error;

  @override
  Future<void> save(TransactionEntity transaction) async {
    if (error != null) {
      throw error!;
    }
    saved.add(transaction);
  }

  @override
  Future<List<TransactionEntity>> getAll() async => List.of(saved);

  @override
  Future<TransactionEntity> getById(String transactionId) async =>
      throw UnimplementedError();

  @override
  Future<void> update(TransactionEntity transaction) async {}

  @override
  Future<void> delete(String transactionId) async {}
}
