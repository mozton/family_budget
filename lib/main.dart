import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:family_budget/features/finance/accounts/data/datasources/account_local_datasource_impl.dart';

import 'package:family_budget/features/finance/accounts/data/datasources/account_remote_datasource_impl.dart';
import 'package:family_budget/features/finance/accounts/data/repositories/account_repository_impl.dart';
import 'package:family_budget/features/finance/accounts/domain/entities/account_entity.dart';
import 'package:family_budget/features/finance/accounts/domain/usecases/delete_account.dart';
import 'package:family_budget/features/finance/accounts/domain/usecases/get_accounts.dart';
import 'package:family_budget/features/finance/accounts/domain/usecases/save_account.dart';
import 'package:family_budget/features/finance/accounts/domain/usecases/update_account.dart';
import 'package:family_budget/features/finance/accounts/presentation/bloc/account_bloc.dart';
import 'package:family_budget/features/finance/accounts/presentation/bloc/account_event.dart';
import 'package:family_budget/features/finance/accounts/presentation/screens/edit_account_screen.dart';
import 'package:family_budget/features/finance/accounts/presentation/screens/new_account_screen.dart';

import 'package:family_budget/features/finance/categories/data/datasources/category_local_datasource_impl.dart';
import 'package:family_budget/features/finance/categories/data/datasources/category_remote_datasource_impl.dart';
import 'package:family_budget/features/finance/categories/data/repository/category_repository_imp.dart';
import 'package:family_budget/features/finance/categories/domain/usercases/get_category.dart';
import 'package:family_budget/features/finance/categories/domain/usercases/save_category.dart';
import 'package:family_budget/features/finance/categories/domain/usercases/delete_category.dart';
import 'package:family_budget/features/finance/categories/domain/entities/category_entity.dart';
import 'package:family_budget/features/finance/categories/domain/usercases/update_category.dart';
import 'package:family_budget/features/finance/categories/presentation/bloc/category_bloc.dart';
import 'package:family_budget/features/finance/categories/presentation/bloc/category_event.dart';
import 'package:family_budget/features/finance/categories/presentation/bloc/category_state.dart';

import 'package:family_budget/features/finance/categories/presentation/screens/new_category_screen.dart';
import 'package:family_budget/features/finance/categories/presentation/screens/edit_category_screen.dart';

import 'package:family_budget/features/finance/categories/presentation/screens/budget_page.dart';
import 'package:family_budget/features/dreams/dream_screen.dart';
import 'package:family_budget/features/finance/transactions/data/datasources/transaction_local_datasource_impl.dart';
import 'package:family_budget/features/finance/transactions/data/repositories/transaction_repository_impl.dart';
import 'package:family_budget/features/finance/transactions/domain/usecases/create_expense.dart';
import 'package:family_budget/features/finance/transactions/domain/usecases/create_income.dart';
import 'package:family_budget/features/finance/transactions/domain/usecases/create_transfer.dart';
import 'package:family_budget/features/finance/transactions/domain/usecases/delete_transaction.dart';
import 'package:family_budget/features/finance/transactions/domain/usecases/get_transactions.dart';
import 'package:family_budget/features/finance/transactions/domain/usecases/update_transaction.dart';
import 'package:family_budget/features/finance/transactions/presentation/bloc/transaction_bloc.dart';
import 'package:family_budget/features/finance/transactions/presentation/bloc/transaction_event.dart';
import 'package:family_budget/features/finance/transactions/presentation/screens/edit_transaction_screen.dart';
import 'package:family_budget/features/finance/transactions/domain/entities/transaction_entity.dart';
import 'package:family_budget/features/main_navigation/presentation/pages/dashboard_page.dart';
import 'package:family_budget/features/main_navigation/presentation/pages/main_navigation_screen.dart';

import 'package:family_budget/features/profile/presentation/pages/profile_screen.dart';
import 'package:family_budget/features/finance/transactions/presentation/screens/over_view_screen.dart';
import 'package:family_budget/features/finance/transactions/presentation/screens/transaction_screen.dart';
import 'package:family_budget/firebase_options.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';

import 'package:family_budget/core/database/app_database.dart';

void main() async {
  // 1. Asegurar que los bindings de Flutter estén listos
  WidgetsFlutterBinding.ensureInitialized();

  // 2. Cargar variables de entorno desde el archivo .env
  await dotenv.load(fileName: '.env');

  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);

  final firestore = FirebaseFirestore.instance;

  // 2. INICIALIZAR APP DATABASE (Drift)
  final appDatabase = AppDatabase();

  // 3. INYECTAR DATA SOURCE (Pasamos la instancia de Drift)
  final categoryLocalDataSource = CategoryLocalDataSourceImpl(
    database: appDatabase,
  );

  // ⚠️ TODO: reemplazar este vaultId hardcodeado con el vault real del usuario
  // cuando implementes el login (e.g. traerlo de SharedPreferences o del AuthBloc).
  const currentVaultId = 'vault_12345';

  final categoryRemoteDataSource = CategoryRemoteDatasourceImpl(
    firestore: firestore,
    fallbackVaultId: currentVaultId,
    fallbackOwnerId: 'zamir_uid',
  );

  // 4. INYECTAR REPOSITORIO (Pasamos ambos DataSources + vaultId)
  final categoryRepository = CategoryRepositoryImpl(
    categoryLocalDataSource: categoryLocalDataSource,
    categoryRemoteDatasource: categoryRemoteDataSource,
    vaultId: currentVaultId,
  );

  // 5. INYECTAR CASOS DE USO (Pasamos el Repositorio)
  final saveCategoryUseCase = SaveCategory(categoryRepository);
  final getCategoriesUseCase = GetCategories(categoryRepository);
  final deleteCategoryUseCase = DeleteCategory(categoryRepository);
  final updateCategoryUseCase = UpdateCategory(categoryRepository);

  // Inyección de dependencias - Accounts
  final accountLocalDataSource = AccountLocalDataSourceImpl(
    database: appDatabase,
  );
  final accountRemoteDataSource = AccountRemoteDataSourceImpl(
    firestore: firestore,
  );
  final accountRepository = AccountRepositoryImpl(
    localDataSource: accountLocalDataSource,
    remoteDataSource: accountRemoteDataSource,
  );
  final getAccountsUseCase = GetAccountsUseCase(accountRepository);
  final saveAccountUseCase = SaveAccountUseCase(accountRepository);
  final updateAccountUseCase = UpdateAccountUseCase(accountRepository);
  final deleteAccountUseCase = DeleteAccountUseCase(accountRepository);

  // Inyección de dependencias - Transactions
  final transactionLocalDataSource = TransactionLocalDataSourceImpl(
    database: appDatabase,
  );
  final transactionRepository = TransactionRepositoryImpl(
    localDataSource: transactionLocalDataSource,
  );
  final getTransactionsUseCase = GetTransactionsUseCase(transactionRepository);
  final createIncomeUseCase = CreateIncomeUseCase(transactionRepository);
  final createExpenseUseCase = CreateExpenseUseCase(transactionRepository);
  final createTransferUseCase = CreateTransferUseCase(transactionRepository);
  final updateTransactionUseCase = UpdateTransactionUseCase(
    transactionRepository,
  );
  final deleteTransactionUseCase = DeleteTransactionUseCase(
    transactionRepository,
  );

  // 6. CORRER LA APP
  runApp(
    MultiBlocProvider(
      providers: [
        BlocProvider(
          create: (_) => CategoryBloc(
            CategoryState(),
            saveCategoryUseCase,
            getCategoriesUseCase,
            deleteCategoryUseCase,
            updateCategoryUseCase,
          )..add(LoadCategoriesEvent()),
        ),

        BlocProvider(
          create: (_) => AccountBloc(
            getAccountsUseCase: getAccountsUseCase,
            saveAccountUseCase: saveAccountUseCase,
            updateAccountUseCase: updateAccountUseCase,
            deleteAccountUseCase: deleteAccountUseCase,
          )..add(LoadAccountsEvent()),
        ),

        BlocProvider(
          create: (_) => TransactionBloc(
            createIncome: createIncomeUseCase,
            createExpense: createExpenseUseCase,
            createTransfer: createTransferUseCase,
            getTransactions: getTransactionsUseCase,
            updateTransaction: updateTransactionUseCase,
            deleteTransaction: deleteTransactionUseCase,
          )..add(const LoadTransactionsEvent()),
        ),
      ],
      child: const MyApp(),
    ),
  );
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'Material App',
      initialRoute: '/',
      routes: {
        '/': (context) => const MainNavigation(),
        // '/new_entry': (context) => NewEntryScreen(),
        '/new_category': (context) {
          final args = ModalRoute.of(context)?.settings.arguments;
          String type = 'expense';
          if (args is String) {
            type = args;
          } else if (args is Map<String, dynamic>) {
            type = args['type'] as String? ?? 'expense';
          }
          return NewCategoryScreen(type: type);
        },
        '/edit_category': (context) {
          final category =
              ModalRoute.of(context)!.settings.arguments as CategoryEntity;
          return EditCategoryScreen(category: category);
        },

        '/history': (context) => const DashBoardPage(),
        '/dreams': (context) => const DreamsScreen(),
        '/profile': (context) => const ProfileScreen(),
        '/budget_screen': (context) => const BudgetPage(),
        '/new_account': (context) => const NewAccountScreen(),
        '/tfScreen': (context) => TransactionScreen(),
        '/edit_account': (context) {
          final account =
              ModalRoute.of(context)!.settings.arguments as AccountEntity;
          return EditAccountScreen(account: account);
        },
        '/overview': (context) => OverViewScreen(),
        '/edit_transaction': (context) {
          final transaction =
              ModalRoute.of(context)!.settings.arguments as TransactionEntity;
          return EditTransactionScreen(transaction: transaction);
        },
      },
    );
  }
}
