import 'package:family_budget/features/finance/accounts/domain/entities/account_entity.dart';
import 'package:family_budget/features/finance/accounts/presentation/screens/edit_account_screen.dart';
import 'package:family_budget/features/finance/accounts/presentation/screens/new_account_screen.dart';
import 'package:family_budget/features/finance/categories/domain/entities/category_entity.dart';
import 'package:family_budget/features/finance/categories/presentation/screens/budget_page.dart';
import 'package:family_budget/features/finance/categories/presentation/screens/edit_category_screen.dart';
import 'package:family_budget/features/finance/categories/presentation/screens/new_category_screen.dart';
import 'package:family_budget/features/finance/transactions/domain/entities/transaction_entity.dart';
import 'package:family_budget/features/finance/transactions/presentation/screens/edit_transaction_screen.dart';
import 'package:family_budget/features/finance/transactions/presentation/screens/over_view_screen.dart';
import 'package:family_budget/features/finance/transactions/presentation/screens/transaction_screen.dart';
import 'package:family_budget/features/main_navigation/presentation/pages/dashboard_page.dart';
import 'package:flutter/material.dart';

/// Rutas internas del área autenticada.
///
/// Viven dentro del Navigator que crea FinanceProviders, para que todas las
/// pantallas puedan acceder a los BLoC del vault activo.
Route<dynamic>? generateFinanceRoute(RouteSettings settings) {
  switch (settings.name) {
    case '/new_category':
      final args = settings.arguments;
      String type = 'expense';
      if (args is String) {
        type = args;
      } else if (args is Map<String, dynamic>) {
        type = args['type'] as String? ?? 'expense';
      }
      return MaterialPageRoute<void>(
        settings: settings,
        builder: (_) => NewCategoryScreen(type: type),
      );

    case '/edit_category':
      final category = settings.arguments as CategoryEntity;
      return MaterialPageRoute<void>(
        settings: settings,
        builder: (_) => EditCategoryScreen(category: category),
      );

    case '/history':
      return MaterialPageRoute<void>(
        settings: settings,
        builder: (_) => const DashBoardPage(),
      );

    case '/budget_screen':
      return MaterialPageRoute<void>(
        settings: settings,
        builder: (_) => const BudgetPage(),
      );

    case '/new_account':
      return MaterialPageRoute<void>(
        settings: settings,
        builder: (_) => const NewAccountScreen(),
      );

    case '/tfScreen':
      return MaterialPageRoute<void>(
        settings: settings,
        builder: (_) => const TransactionScreen(),
      );

    case '/edit_account':
      final account = settings.arguments as AccountEntity;
      return MaterialPageRoute<void>(
        settings: settings,
        builder: (_) => EditAccountScreen(account: account),
      );

    case '/overview':
      return MaterialPageRoute<void>(
        settings: settings,
        builder: (_) => const OverViewScreen(),
      );

    case '/edit_transaction':
      final transaction = settings.arguments as TransactionEntity;
      return MaterialPageRoute<void>(
        settings: settings,
        builder: (_) => EditTransactionScreen(transaction: transaction),
      );

    default:
      return null;
  }
}
