import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:family_budget/core/router/finance_routes.dart';
import 'package:family_budget/features/finance/presentation/finance_realtime_sync.dart';
import 'package:family_budget/core/database/app_database.dart';
import 'package:family_budget/features/auth/domain/entities/app_user.dart';
import 'package:family_budget/features/finance/accounts/data/datasources/account_local_datasource_impl.dart';
import 'package:family_budget/features/finance/accounts/data/datasources/account_remote_datasource_impl.dart';
import 'package:family_budget/features/finance/accounts/data/repositories/account_repository_impl.dart';
import 'package:family_budget/features/finance/accounts/domain/usecases/delete_account.dart';
import 'package:family_budget/features/finance/accounts/domain/usecases/get_accounts.dart';
import 'package:family_budget/features/finance/accounts/domain/usecases/save_account.dart';
import 'package:family_budget/features/finance/accounts/domain/usecases/update_account.dart';
import 'package:family_budget/features/finance/accounts/presentation/bloc/account_bloc.dart';
import 'package:family_budget/features/finance/accounts/presentation/bloc/account_event.dart';
import 'package:family_budget/features/finance/categories/data/datasources/category_local_datasource_impl.dart';
import 'package:family_budget/features/finance/categories/data/datasources/category_remote_datasource_impl.dart';
import 'package:family_budget/features/finance/categories/data/repository/category_repository_imp.dart';
import 'package:family_budget/features/finance/categories/domain/usercases/delete_category.dart';
import 'package:family_budget/features/finance/categories/domain/usercases/get_category.dart';
import 'package:family_budget/features/finance/categories/domain/usercases/save_category.dart';
import 'package:family_budget/features/finance/categories/domain/usercases/update_category.dart';
import 'package:family_budget/features/finance/categories/presentation/bloc/category_bloc.dart';
import 'package:family_budget/features/finance/categories/presentation/bloc/category_event.dart';
import 'package:family_budget/features/finance/categories/presentation/bloc/category_state.dart';
import 'package:family_budget/features/finance/goals/data/datasources/goal_local_datasource_impl.dart';
import 'package:family_budget/features/finance/goals/data/datasources/goal_remote_datasource_impl.dart';
import 'package:family_budget/features/finance/goals/data/repository/goal_repository_imp.dart';
import 'package:family_budget/features/finance/goals/domain/usecases/contribute_to_goal.dart';
import 'package:family_budget/features/finance/goals/domain/usecases/create_goal.dart';
import 'package:family_budget/features/finance/goals/domain/usecases/delete_goal.dart';
import 'package:family_budget/features/finance/goals/domain/usecases/ensure_savings_account.dart';
import 'package:family_budget/features/finance/goals/domain/usecases/get_goals.dart';
import 'package:family_budget/features/finance/goals/domain/usecases/update_goal.dart';
import 'package:family_budget/features/finance/goals/domain/usecases/withdraw_from_goal.dart';
import 'package:family_budget/features/finance/goals/presentation/bloc/goal_bloc.dart';
import 'package:family_budget/features/finance/goals/presentation/bloc/goal_event.dart';
import 'package:family_budget/features/finance/goals/domain/repositories/goal_repository.dart';
import 'package:family_budget/features/finance/currency/domain/repositories/exchange_rate_repository.dart';
import 'package:family_budget/features/finance/sync/data/datasources/outbox_local_datasource_impl.dart';
import 'package:family_budget/features/finance/sync/data/sync_engine.dart';
import 'package:family_budget/features/finance/sync/data/sync_targets.dart';
import 'package:family_budget/features/finance/sync/presentation/sync_lifecycle.dart';
import 'package:family_budget/features/finance/transactions/data/datasources/transaction_local_datasource_impl.dart';
import 'package:family_budget/features/finance/transactions/data/datasources/transaction_remote_datasource_impl.dart';
import 'package:family_budget/features/finance/transactions/data/repositories/transaction_repository_impl.dart';
import 'package:family_budget/features/finance/transactions/domain/usecases/create_expense.dart';
import 'package:family_budget/features/finance/transactions/domain/usecases/create_income.dart';
import 'package:family_budget/features/finance/transactions/domain/usecases/create_transfer.dart';
import 'package:family_budget/features/finance/transactions/domain/usecases/delete_transaction.dart';
import 'package:family_budget/features/finance/transactions/domain/usecases/get_transactions.dart';
import 'package:family_budget/features/finance/transactions/domain/usecases/update_transaction.dart';
import 'package:family_budget/features/finance/transactions/presentation/bloc/transaction_bloc.dart';
import 'package:family_budget/features/finance/transactions/presentation/bloc/transaction_event.dart';
import 'package:family_budget/features/vault/domain/entities/vault_entity.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

/// Crea los BLoC financieros, los repositorios y el motor de sincronización del
/// vault activo.
///
/// Al cambiar de vault se usa una nueva instancia de este widget (con Key), de
/// modo que los BLoC, la cola de salida y la caché local quedan filtrados por
/// vault.
///
/// El grafo de dependencias se construye una sola vez (`initState`): los BLoC
/// capturan los repositorios, así que recrearlos en cada `build` dejaría la
/// sincronización hablando con un motor que ya nadie alimenta.
class FinanceProviders extends StatefulWidget {
  final VaultEntity vault;
  final AppUser user;
  final Widget child;

  const FinanceProviders({
    super.key,
    required this.vault,
    required this.user,
    required this.child,
  });

  @override
  State<FinanceProviders> createState() => _FinanceProvidersState();
}

class _FinanceProvidersState extends State<FinanceProviders> {
  late final FirebaseFirestore _firestore;
  late final SyncEngine _syncEngine;
  late final CategoryRepositoryImpl _categoryRepository;
  late final AccountRepositoryImpl _accountRepository;
  late final TransactionRepositoryImpl _transactionRepository;
  late final GoalRepositoryImpl _goalRepository;

  /// Última tasa USD→DOP conocida, para sellar movimientos en dólares.
  double? _usdToDop;

  VaultEntity get vault => widget.vault;
  AppUser get user => widget.user;

  @override
  void initState() {
    super.initState();
    final database = context.read<AppDatabase>();
    _firestore = context.read<FirebaseFirestore>();

    // La tasa se carga una vez y se reintenta al refrescar; la que haya se usa
    // para congelar la tasa de los movimientos en dólares que se registren.
    context.read<ExchangeRateRepository>().usdToDop().then((rate) {
      _usdToDop = rate?.rate;
    });

    final outbox = OutboxLocalDataSourceImpl(
      database: database,
      vaultId: vault.id,
    );

    final categoryLocal = CategoryLocalDataSourceImpl(
      database: database,
      vaultId: vault.id,
      userId: user.uid,
      outbox: outbox,
    );
    final categoryRemote = CategoryRemoteDatasourceImpl(
      firestore: _firestore,
      vaultId: vault.id,
      fallbackOwnerId: user.uid,
    );

    final accountLocal = AccountLocalDataSourceImpl(
      database: database,
      vaultId: vault.id,
      userId: user.uid,
      outbox: outbox,
    );
    final accountRemote = AccountRemoteDataSourceImpl(
      firestore: _firestore,
      vaultId: vault.id,
      ownerId: user.uid,
    );

    final transactionLocal = TransactionLocalDataSourceImpl(
      database: database,
      vaultId: vault.id,
      userId: user.uid,
      outbox: outbox,
      usdToDop: () => _usdToDop,
    );
    final transactionRemote = TransactionRemoteDatasourceImpl(
      firestore: _firestore,
      vaultId: vault.id,
      ownerId: user.uid,
    );

    final goalLocal = GoalLocalDataSourceImpl(
      database: database,
      vaultId: vault.id,
      outbox: outbox,
    );
    final goalRemote = GoalRemoteDatasourceImpl(
      firestore: _firestore,
      vaultId: vault.id,
      fallbackOwnerId: user.uid,
    );

    _syncEngine = SyncEngine(
      database: database,
      outbox: outbox,
      targets: [
        AccountSyncTarget(local: accountLocal, remote: accountRemote),
        CategorySyncTarget(local: categoryLocal, remote: categoryRemote),
        TransactionSyncTarget(
          local: transactionLocal,
          remote: transactionRemote,
        ),
        GoalSyncTarget(local: goalLocal, remote: goalRemote),
      ],
    );

    _categoryRepository = CategoryRepositoryImpl(
      categoryLocalDataSource: categoryLocal,
      categoryRemoteDatasource: categoryRemote,
      vaultId: vault.id,
      syncEngine: _syncEngine,
    );

    _accountRepository = AccountRepositoryImpl(
      localDataSource: accountLocal,
      remoteDataSource: accountRemote,
      vaultId: vault.id,
      syncEngine: _syncEngine,
    );

    _transactionRepository = TransactionRepositoryImpl(
      localDataSource: transactionLocal,
      remoteDataSource: transactionRemote,
      vaultId: vault.id,
      ownerId: user.uid,
      syncEngine: _syncEngine,
    );

    _goalRepository = GoalRepositoryImpl(
      goalLocalDataSource: goalLocal,
      goalRemoteDatasource: goalRemote,
      vaultId: vault.id,
      syncEngine: _syncEngine,
    );
  }

  @override
  Widget build(BuildContext context) {
    return MultiBlocProvider(
      providers: [
        BlocProvider(
          create: (_) => CategoryBloc(
            CategoryState(),
            SaveCategory(_categoryRepository),
            GetCategories(_categoryRepository),
            DeleteCategory(_categoryRepository),
            UpdateCategory(_categoryRepository),
            vaultId: vault.id,
            ownerId: user.uid,
          )..add(LoadCategoriesEvent()),
        ),
        BlocProvider(
          create: (_) => AccountBloc(
            getAccountsUseCase: GetAccountsUseCase(_accountRepository),
            saveAccountUseCase: SaveAccountUseCase(_accountRepository),
            updateAccountUseCase: UpdateAccountUseCase(_accountRepository),
            deleteAccountUseCase: DeleteAccountUseCase(_accountRepository),
            vaultId: vault.id,
            ownerId: user.uid,
          )..add(LoadAccountsEvent()),
        ),
        BlocProvider(
          create: (_) => GoalBloc(
            getGoals: GetGoals(_goalRepository),
            createGoal: CreateGoal(_goalRepository),
            updateGoal: UpdateGoal(_goalRepository),
            deleteGoal: DeleteGoal(_goalRepository),
            contribute: ContributeToGoal(
              transactions: _transactionRepository,
              accounts: _accountRepository,
              ensureSavingsAccount: EnsureSavingsAccount(
                accounts: _accountRepository,
                ownerId: user.uid,
                vaultId: vault.id,
              ),
              ownerId: user.uid,
              vaultId: vault.id,
            ),
            withdraw: WithdrawFromGoal(
              transactions: _transactionRepository,
              accounts: _accountRepository,
              ensureSavingsAccount: EnsureSavingsAccount(
                accounts: _accountRepository,
                ownerId: user.uid,
                vaultId: vault.id,
              ),
              ownerId: user.uid,
              vaultId: vault.id,
            ),
            vaultId: vault.id,
            ownerId: user.uid,
          )..add(const LoadGoalsEvent()),
        ),
        BlocProvider(
          create: (_) => TransactionBloc(
            createIncome: CreateIncomeUseCase(_transactionRepository),
            createExpense: CreateExpenseUseCase(_transactionRepository),
            createTransfer: CreateTransferUseCase(_transactionRepository),
            getTransactions: GetTransactionsUseCase(_transactionRepository),
            updateTransaction: UpdateTransactionUseCase(_transactionRepository),
            deleteTransaction: DeleteTransactionUseCase(_transactionRepository),
            ownerId: user.uid,
            vaultId: vault.id,
          )..add(const LoadTransactionsEvent()),
        ),
      ],
      child: RepositoryProvider<SyncEngine>.value(
        value: _syncEngine,
        child: RepositoryProvider<GoalRepository>.value(
          value: _goalRepository,
          child: FinanceSyncLifecycle(
            engine: _syncEngine,
            child: FinanceRealtimeSync(
              firestore: _firestore,
              vaultId: vault.id,
              userId: user.uid,
              syncEngine: _syncEngine,
              child: Navigator(
                onGenerateRoute: (settings) {
                  if (settings.name == Navigator.defaultRouteName) {
                    return MaterialPageRoute<void>(
                      settings: settings,
                      builder: (_) => widget.child,
                    );
                  }
                  return generateFinanceRoute(settings);
                },
              ),
            ),
          ),
        ),
      ),
    );
  }
}
