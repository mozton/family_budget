import 'package:family_budget/core/currency/currency.dart';
import 'package:family_budget/features/finance/accounts/presentation/bloc/account_bloc.dart';
import 'package:family_budget/features/finance/categories/domain/entities/category_entity.dart';
import 'package:family_budget/features/finance/currency/domain/repositories/exchange_rate_repository.dart';
import 'package:family_budget/features/finance/categories/presentation/bloc/category_bloc.dart';
import 'package:family_budget/features/finance/categories/presentation/bloc/category_state.dart';
import 'package:family_budget/features/finance/categories/presentation/widgets/expense_by_category.dart';
import 'package:family_budget/features/finance/transactions/domain/entities/expense_entity.dart';
import 'package:family_budget/features/finance/transactions/presentation/bloc/transaction_bloc.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';

class BudgetPage extends StatefulWidget {
  const BudgetPage({super.key});

  @override
  State<BudgetPage> createState() => _BudgetPageState();
}

class _BudgetPageState extends State<BudgetPage> {
  // Paleta de colores "Nuestra Bóveda"
  final Color primaryPurple = const Color(0xFF9333EA);
  final Color lilaPastel = const Color(0xFFA18CD1);
  final Color rosaPastel = const Color(0xFFFBC2EB);
  final Color background = const Color(0xFFFDFBFF);

  /// Tasa USD→DOP vigente (`null` mientras carga o sin red).
  double? _usdToDop;

  @override
  void initState() {
    super.initState();
    _loadRate();
  }

  Future<void> _loadRate() async {
    final rate = await context.read<ExchangeRateRepository>().usdToDop();
    if (!mounted) {
      return;
    }
    setState(() => _usdToDop = rate?.rate);
  }

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<CategoryBloc, CategoryState>(
      builder: (context, state) {
        final transactionState = context.watch<TransactionBloc>().state;
        final now = DateTime.now();
        final monthlyExpenses = transactionState.transactions
            .whereType<ExpenseEntity>()
            .where(
              (transaction) =>
                  transaction.date.year == now.year &&
                  transaction.date.month == now.month,
            )
            .toList();
        // Una categoría con presupuesto 0 (o vacío) NO está presupuestada: no
        // entra en el total, no avisa de "límite excedido" y se anuncia aparte.
        final allExpenseCategories = state.categories
            .where((e) => e.type == CategoryType.expense)
            .toList();
        final categories = allExpenseCategories
            .where((e) => (e.targetAmount ?? 0) > 0)
            .toList();
        final unbudgetedCount =
            allExpenseCategories.length - categories.length;

        final budgetedIds = <String>{
          for (final category in categories)
            if (category.id.isNotEmpty) category.id,
          for (final category in categories)
            if (category.remoteId.isNotEmpty) category.remoteId,
        };
        final budgetedExpenses = monthlyExpenses
            .where(
              (transaction) => budgetedIds.contains(transaction.categoryId),
            )
            .toList();
        // Moneda de cada gasto según su cuenta. Sin tasa de dólares, un gasto
        // en USD no se suma al presupuesto (mejor corto que falso).
        final rate = _usdToDop;
        final currencyByAccount = <String, String>{
          for (final account in context.watch<AccountBloc>().state.accounts) ...{
            if (account.id.isNotEmpty) account.id: account.currency,
            if (account.remoteId.isNotEmpty) account.remoteId: account.currency,
          },
        };
        double toDop(ExpenseEntity transaction) {
          if (currencyByAccount[transaction.accountId] != Currencies.usd) {
            return transaction.amount;
          }
          return rate == null ? 0 : transaction.amount * rate;
        }

        final totalSpent = budgetedExpenses.fold<double>(
          0,
          (sum, transaction) => sum + toDop(transaction),
        );
        double categoryTotalLimit = 0;
        for (final e in categories) {
          categoryTotalLimit += e.targetAmount ?? 0;
        }
        final budgetPercent = categoryTotalLimit > 0
            ? (totalSpent / categoryTotalLimit).clamp(0.0, 1.0)
            : 0.0;
        return Scaffold(
          backgroundColor: background,
          body: SafeArea(
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const SizedBox(height: 20),
                  _buildHeader(),
                  const SizedBox(height: 30),
                  _buildSummaryCard(
                    totalSpent,
                    categoryTotalLimit,
                    budgetPercent,
                  ),
                  const SizedBox(height: 30),
                  _buildSectionTitle(),
                  const SizedBox(height: 20),
                  if (categories.isEmpty)
                    _buildEmptyCategories()
                  else
                    Column(
                      children: [
                        ListView.builder(
                          physics: NeverScrollableScrollPhysics(),
                          shrinkWrap: true,
                          itemCount: categories.length,
                          itemBuilder: (context, index) {
                            final category = categories[index];
                            final spent = monthlyExpenses
                                .where(
                                  (transaction) =>
                                      transaction.categoryId == category.id ||
                                      transaction.categoryId ==
                                          category.remoteId,
                                )
                                .fold<double>(
                                  0,
                                  (sum, transaction) => sum + toDop(transaction),
                                );
                            final limit = category.targetAmount ?? 0;

                            return ExpenseByCategory(
                              spent: spent,
                              limit: limit,
                              isOver: spent > limit,
                              color: category.color ?? Colors.pink,
                              icon: category.icon,
                              name: category.name,
                              type: category.type!,
                            );
                          },
                        ),
                      ],
                    ),
                  if (unbudgetedCount > 0) ...[
                    const SizedBox(height: 4),
                    _buildUnbudgetedNote(unbudgetedCount),
                  ],
                  const SizedBox(height: 20),
                  _buildAddExpenseCategoryButton(context),
                  const SizedBox(height: 100), // Espacio para el navbar
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  /// Aviso informativo de las categorías que no tienen presupuesto.
  ///
  /// No son parte del tablero: no suman al límite ni disparan alertas.
  Widget _buildUnbudgetedNote(int count) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: const Color(0xFFF3F4F6)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            Icons.info_outline,
            size: 16,
            color: Colors.grey[400],
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              count == 1
                  ? '1 categoría sin presupuesto no cuenta aquí ni genera avisos. '
                        'Edítala y asígnale un monto para incluirla.'
                  : '$count categorías sin presupuesto no cuentan aquí ni '
                        'generan avisos. Edítalas y asígnales un monto para '
                        'incluirlas.',
              style: GoogleFonts.quicksand(
                fontSize: 10,
                fontWeight: FontWeight.w600,
                color: Colors.grey[500],
                height: 1.4,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildEmptyCategories() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(28),
        border: Border.all(color: const Color(0xFFF3F4F6)),
      ),
      child: Column(
        children: [
          Icon(Icons.category_outlined, size: 36, color: Colors.grey[300]),
          const SizedBox(height: 10),
          Text(
            'Aún no tienes categorías de gasto',
            style: GoogleFonts.quicksand(
              fontWeight: FontWeight.bold,
              color: Colors.grey[500],
            ),
          ),
          const SizedBox(height: 4),
          Text(
            'Crea una para empezar a controlar tu presupuesto mensual.',
            textAlign: TextAlign.center,
            style: GoogleFonts.quicksand(
              fontSize: 10,
              fontWeight: FontWeight.w600,
              color: Colors.grey[400],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildHeader() {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              "PRESUPUESTO",
              style: GoogleFonts.quicksand(
                fontSize: 28,
                fontWeight: FontWeight.bold,
                color: const Color(0xFF1F2937),
              ),
            ),
            Text(
              "Control de gastos mensuales",
              style: GoogleFonts.quicksand(
                fontSize: 14,
                color: Colors.grey[400],
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
        Container(
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(15),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.02),
                blurRadius: 10,
              ),
            ],
          ),
          child: const Icon(Icons.info_outline, color: Colors.grey),
        ),
      ],
    );
  }

  Widget _buildSummaryCard(double spent, double limit, double percent) {
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(32),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.02),
            blurRadius: 20,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    "GASTADO DEL PRESUPUESTO",
                    style: GoogleFonts.quicksand(
                      fontSize: 10,
                      fontWeight: FontWeight.bold,
                      color: Colors.grey[500],
                      letterSpacing: 1.2,
                    ),
                  ),
                  Text(
                    "\$${NumberFormat("#,##0", "en_US").format(spent)}",
                    style: GoogleFonts.quicksand(
                      fontSize: 32,
                      fontWeight: FontWeight.bold,
                      color: const Color(0xFF1F2937),
                    ),
                  ),
                ],
              ),
              Text(
                "Límite: \$${NumberFormat("#,##0", "en_US").format(limit)}",
                style: GoogleFonts.quicksand(
                  fontSize: 12,
                  fontWeight: FontWeight.bold,
                  color: Colors.grey[500],
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),
          Stack(
            children: [
              Container(
                height: 10,
                width: double.infinity,
                decoration: BoxDecoration(
                  color: Colors.grey[100],
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
              FractionallySizedBox(
                widthFactor: percent.clamp(0.0, 1.0),
                child: Container(
                  height: 10,
                  decoration: BoxDecoration(
                    gradient: LinearGradient(colors: [lilaPastel, rosaPastel]),
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 15),
          Text(
            "Has utilizado el ${(percent * 100).round()}% de tu presupuesto de gastos",
            style: GoogleFonts.quicksand(
              fontSize: 10,
              fontWeight: FontWeight.bold,
              color: primaryPurple.withValues(alpha: 0.6),
              letterSpacing: 0.5,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSectionTitle() {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          "Gastos por Categoría",
          style: GoogleFonts.quicksand(
            fontSize: 18,
            fontWeight: FontWeight.bold,
            color: const Color(0xFF374151),
          ),
        ),
        Text(
          "AJUSTAR",
          style: GoogleFonts.quicksand(
            fontSize: 11,
            fontWeight: FontWeight.bold,
            color: primaryPurple,
          ),
        ),
      ],
    );
  }

  Widget _buildAddExpenseCategoryButton(BuildContext context) {
    return GestureDetector(
      onTap: () {
        Navigator.pushNamed(
          context,
          '/new_category',
          arguments: {'type': 'expense'},
        );
      },
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(vertical: 24),
        decoration: BoxDecoration(
          color: Colors.transparent,
          borderRadius: BorderRadius.circular(32),
          border: Border.all(
            color: Colors.grey[200]!,
            width: 2,
            style: BorderStyle.solid,
          ),
        ),
        child: Column(
          children: [
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.white,
                shape: BoxShape.circle,
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.05),
                    blurRadius: 10,
                  ),
                ],
              ),
              child: const Icon(Icons.add_chart_rounded, color: Colors.grey),
            ),
            const SizedBox(height: 12),
            Text(
              "AÑADIR CATEGORÍA DE GASTO",
              style: GoogleFonts.quicksand(
                fontSize: 10,
                fontWeight: FontWeight.bold,
                color: Colors.grey[400],
                letterSpacing: 1.2,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
