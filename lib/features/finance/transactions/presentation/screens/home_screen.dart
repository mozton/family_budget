import 'dart:math' as math;

import 'package:family_budget/features/finance/accounts/domain/entities/account_entity.dart';
import 'package:family_budget/features/finance/accounts/presentation/bloc/account_bloc.dart';
import 'package:family_budget/core/currency/currency.dart';
import 'package:family_budget/core/settings/app_settings.dart';
import 'package:family_budget/features/finance/accounts/presentation/bloc/account_event.dart';
import 'package:family_budget/features/finance/currency/domain/repositories/exchange_rate_repository.dart';
import 'package:family_budget/features/finance/categories/domain/entities/category_entity.dart';
import 'package:family_budget/features/finance/categories/presentation/bloc/category_bloc.dart';
import 'package:family_budget/features/finance/categories/presentation/bloc/category_event.dart';
import 'package:family_budget/features/finance/transactions/domain/entities/expense_entity.dart';
import 'package:family_budget/features/finance/transactions/domain/entities/income_entity.dart';
import 'package:family_budget/features/finance/transactions/domain/entities/transaction_entity.dart';
import 'package:family_budget/features/finance/transactions/domain/entities/transfer_entity.dart';
import 'package:family_budget/features/finance/transactions/presentation/bloc/transaction_bloc.dart';
import 'package:family_budget/features/finance/transactions/presentation/bloc/transaction_event.dart';
import 'package:flutter/material.dart' hide Text;
import 'package:family_budget/core/l10n/app_text.dart';
import 'package:family_budget/core/l10n/l10n.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';

const Color _primaryPurple = Color(0xFF9333EA);
const Color _lilaPastel = Color(0xFFA18CD1);
const Color _background = Color(0xFFFDFBFF);
const Color _incomeGreen = Color(0xFF10B981);
const Color _expenseRed = Color(0xFFEF4444);
const Color _transferBlue = Color(0xFF3B82F6);

const List<Color> _chartPalette = [
  Color(0xFF9333EA),
  Color(0xFFFF6B6B),
  Color(0xFF4ECDC4),
  Color(0xFFFFD93D),
  Color(0xFF3B82F6),
];

const List<String> _monthLabels = [
  'ENE',
  'FEB',
  'MAR',
  'ABR',
  'MAY',
  'JUN',
  'JUL',
  'AGO',
  'SEP',
  'OCT',
  'NOV',
  'DIC',
];

const List<String> _weekdayLabels = ['L', 'M', 'M', 'J', 'V', 'S', 'D'];
const List<String> _weekdayLabelsEn = ['M', 'T', 'W', 'T', 'F', 'S', 'S'];

enum _ChartRange { week, month, quarter }
enum _ChartStyle { bars, line }

List<String> _localizedWeekdayLabels() =>
    AppSettings.instance.isEnglish ? _weekdayLabelsEn : _weekdayLabels;

String _chartTitle(_ChartRange range) => switch (range) {
  _ChartRange.week => L10n.t('Últimos 7 días'),
  _ChartRange.month => L10n.t('Este mes'),
  _ChartRange.quarter => L10n.t('Últimos 3 meses'),
};

String _chartEmptyMessage(_ChartRange range) => switch (range) {
  _ChartRange.week => L10n.t('Sin movimientos en los últimos 7 días'),
  _ChartRange.month => L10n.t('Sin movimientos este mes'),
  _ChartRange.quarter => L10n.t('Sin movimientos en los últimos 3 meses'),
};

/// Importe del movimiento en DOP (un movimiento en USD usa su tasa congelada)
/// para que el gráfico sume en una sola unidad aunque mezcle monedas.
double _txAmountInDop(TransactionEntity transaction) {
  if (transaction.currency == Currencies.usd) {
    return transaction.amount *
        (transaction.fxRate > 1 ? transaction.fxRate : 1.0);
  }
  return transaction.amount;
}

final NumberFormat _moneyFormat = NumberFormat('#,##0.00', 'en_US');

String _money(double value) => _moneyFormat.format(value);

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  /// Tasa USD→DOP vigente (`null` mientras carga o si no hay red todavía).
  double? _usdToDop;

  _ChartRange _chartRange = _ChartRange.week;
  _ChartStyle _chartStyle = _ChartStyle.bars;

  @override
  void initState() {
    super.initState();
    _chartRange = switch (AppSettings.instance.dashboardRange) {
      'month' => _ChartRange.month,
      'quarter' => _ChartRange.quarter,
      _ => _ChartRange.week,
    };
    _chartStyle = AppSettings.instance.dashboardChart == 'line'
        ? _ChartStyle.line
        : _ChartStyle.bars;
    _loadRate();
  }

  Future<void> _openChartSettings() async {
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (_) => _ChartSettingsSheet(
        initialRange: _chartRange,
        initialStyle: _chartStyle,
        onChanged: (range, style) {
          if (!mounted) return;
          setState(() {
            _chartRange = range;
            _chartStyle = style;
          });
          AppSettings.instance.setDashboardRange(range.name);
          AppSettings.instance.setDashboardChart(style.name);
        },
      ),
    );
  }

  Future<void> _loadRate({bool force = false}) async {
    final repository = context.read<ExchangeRateRepository>();
    final rate = await repository.usdToDop(forceRefresh: force);
    if (!mounted) {
      return;
    }
    setState(() => _usdToDop = rate?.rate);
  }

  @override
  Widget build(BuildContext context) {
    final accountState = context.watch<AccountBloc>().state;
    final categoryState = context.watch<CategoryBloc>().state;
    final transactionState = context.watch<TransactionBloc>().state;

    final accounts = accountState.accounts;
    final categories = categoryState.categories;
    final transactions = transactionState.transactions;

    final isLoading =
        (accountState.isLoading && accounts.isEmpty) ||
        (transactionState.isLoading && transactions.isEmpty);

    if (isLoading) {
      return const Scaffold(
        backgroundColor: _background,
        body: Center(child: CircularProgressIndicator(color: _primaryPurple)),
      );
    }

    final now = DateTime.now();
    final monthlyTransactions = transactions
        .where((transaction) => _isSameMonth(transaction.date, now))
        .toList();

    final usdRate = _usdToDop;
    // Convierte a DOP lo que salga de una cuenta en dólares. Sin tasa todavía
    // esos importes no se suman: mejor un total corto que uno falso.
    double toDop(double amount, String? currency) {
      if (currency != Currencies.usd) {
        return amount;
      }
      return usdRate == null ? 0 : amount * usdRate;
    }

    // Los movimientos ya traen su propia tasa congelada: el histórico no cambia
    // cuando cambia el dólar. La tasa vigente solo se usa si faltara.
    double txToDop(TransactionEntity transaction) {
      if (transaction.currency != Currencies.usd) {
        return transaction.amount;
      }
      final rate = transaction.fxRate > 1 ? transaction.fxRate : usdRate;
      return rate == null ? 0 : transaction.amount * rate;
    }

    double monthlyIncome = 0;
    double monthlyExpense = 0;
    for (final transaction in monthlyTransactions) {
      if (transaction is IncomeEntity) {
        monthlyIncome += txToDop(transaction);
      } else if (transaction is ExpenseEntity) {
        monthlyExpense += txToDop(transaction);
      }
    }

    // Cada cuenta tiene saldo en pesos y en dólares; el total los junta en DOP
    // con la tasa vigente (y muestra la parte en dólares aparte).
    final usdBalance = accounts.fold<double>(
      0,
      (sum, account) => sum + account.usdBalance,
    );
    final totalBalance = accounts.fold<double>(
      0,
      (sum, account) =>
          sum + account.balance + toDop(account.usdBalance, Currencies.usd),
    );
    // Solo cuentan las categorías de gasto con presupuesto real: una categoría
    // con objetivo 0 (o vacío) no está presupuestada y no debe mover el avance.
    final budgetedCategories = categories
        .where(
          (category) =>
              category.type == CategoryType.expense &&
              (category.targetAmount ?? 0) > 0,
        )
        .toList();
    final budgetedIds = <String>{
      for (final category in budgetedCategories)
        if (category.id.isNotEmpty) category.id,
      for (final category in budgetedCategories)
        if (category.remoteId.isNotEmpty) category.remoteId,
    };
    final budgetedExpense = monthlyTransactions
        .whereType<ExpenseEntity>()
        .where((transaction) => budgetedIds.contains(transaction.categoryId))
        .fold<double>(0, (sum, transaction) => sum + txToDop(transaction));
    final monthlyBudget = budgetedCategories.fold<double>(
      0,
      (sum, category) => sum + (category.targetAmount ?? 0),
    );

    final expenseSlices = _buildExpenseSlices(monthlyTransactions, categories);
    final budgetExpenseSlices = _buildExpenseSlices(
      monthlyTransactions
          .whereType<ExpenseEntity>()
          .where(
            (transaction) => budgetedIds.contains(transaction.categoryId),
          )
          .toList(),
      categories,
    );
    final chartDays = _buildChartData(transactions, now, _chartRange);
    final recentTransactions = transactions.take(5).toList();

    // Moneda principal (Perfil → Configuraciones de cuenta): los totales se
    // muestran en esa moneda; los datos siguen guardados en DOP.
    final primaryUsd =
        AppSettings.instance.primaryCurrency == 'USD' &&
        usdRate != null &&
        usdRate > 0;
    final displayCurrency = primaryUsd ? 'USD' : 'DOP';
    double toPrimary(double dop) => primaryUsd ? dop / usdRate : dop;

    return Scaffold(
      backgroundColor: _background,
      body: SafeArea(
        child: RefreshIndicator(
          color: _primaryPurple,
          onRefresh: () async {
            context.read<AccountBloc>().add(LoadAccountsEvent());
            context.read<CategoryBloc>().add(LoadCategoriesEvent());
            context.read<TransactionBloc>().add(const LoadTransactionsEvent());
            await _loadRate(force: true);
            await Future<void>.delayed(const Duration(milliseconds: 450));
          },
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(24, 24, 24, 40),
            children: [
              _buildHeader(),
              const SizedBox(height: 24),
              _buildBalanceCard(
                totalBalance,
                monthlyIncome,
                monthlyExpense,
                usdBalance: usdBalance,
                usdRate: usdRate,
              ),
              const SizedBox(height: 24),
              _buildMonthSummaryCard(
                totalSpent: toPrimary(monthlyExpense),
                budgetedSpent: toPrimary(budgetedExpense),
                budget: toPrimary(monthlyBudget),
                allSlices: [
                  for (final slice in expenseSlices)
                    _ExpenseSlice(
                      name: slice.name,
                      value: toPrimary(slice.value),
                      color: slice.color,
                    ),
                ],
                budgetSlices: [
                  for (final slice in budgetExpenseSlices)
                    _ExpenseSlice(
                      name: slice.name,
                      value: toPrimary(slice.value),
                      color: slice.color,
                    ),
                ],
                now: now,
                currency: displayCurrency,
              ),
              const SizedBox(height: 20),
              _buildWeekCard(chartDays),
              const SizedBox(height: 26),
              _buildRecentHeader(context),
              const SizedBox(height: 12),
              if (recentTransactions.isEmpty)
                _buildEmptyRecent(context)
              else
                ...recentTransactions.map(
                  (transaction) => _RecentMovementCard(
                    transaction: transaction,
                    accounts: accounts,
                    categories: categories,
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildHeader() {
    return Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'NUESTRA BÓVEDA',
                style: GoogleFonts.quicksand(
                  fontSize: 10,
                  fontWeight: FontWeight.bold,
                  color: _primaryPurple.withValues(alpha: 0.7),
                  letterSpacing: 2,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                'Hola, familia',
                style: GoogleFonts.quicksand(
                  fontSize: 28,
                  fontWeight: FontWeight.bold,
                  color: const Color(0xFF1F2937),
                  letterSpacing: -0.5,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                'Así van sus finanzas hoy',
                style: GoogleFonts.quicksand(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: Colors.grey[500],
                ),
              ),
            ],
          ),
        ),
        Container(
          width: 52,
          height: 52,
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              colors: [Color(0xFF7C3AED), _lilaPastel],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            borderRadius: BorderRadius.circular(18),
            boxShadow: [
              BoxShadow(
                color: _primaryPurple.withValues(alpha: 0.3),
                blurRadius: 16,
                offset: const Offset(0, 8),
              ),
            ],
          ),
          child: const Icon(TablerIcons.wallet, color: Colors.white, size: 26),
        ),
      ],
    );
  }

  Widget _buildBalanceCard(
    double balance,
    double monthlyIncome,
    double monthlyExpense, {
    double usdBalance = 0,
    double? usdRate,
  }) {
    final primaryUsd =
        AppSettings.instance.primaryCurrency == 'USD' &&
        usdRate != null &&
        usdRate > 0;
    final displayCurrency = primaryUsd ? 'USD' : 'DOP';
    final mainBalance = primaryUsd ? balance / usdRate : balance;
    double toPrimary(double dop) => primaryUsd ? dop / usdRate : dop;

    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFF7C3AED), _lilaPastel],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(32),
        boxShadow: [
          BoxShadow(
            color: _primaryPurple.withValues(alpha: 0.28),
            blurRadius: 24,
            offset: const Offset(0, 12),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'BALANCE TOTAL',
                style: GoogleFonts.quicksand(
                  fontSize: 10,
                  fontWeight: FontWeight.bold,
                  color: Colors.white.withValues(alpha: 0.75),
                  letterSpacing: 1.5,
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 5,
                ),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  'ACTUALIZADO',
                  style: GoogleFonts.quicksand(
                    fontSize: 8,
                    fontWeight: FontWeight.bold,
                    color: Colors.white,
                    letterSpacing: 1,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              '$displayCurrency ${_money(mainBalance)}',
              style: GoogleFonts.quicksand(
                fontSize: 34,
                fontWeight: FontWeight.bold,
                color: Colors.white,
                letterSpacing: -1,
              ),
            ),
          ),
          if (primaryUsd) ...[
            const SizedBox(height: 4),
            Text(
              'DOP ${_money(balance)}',
              style: GoogleFonts.quicksand(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                color: Colors.white.withValues(alpha: 0.85),
              ),
            ),
          ] else if (usdBalance > 0) ...[
            const SizedBox(height: 4),
            Text(
              usdRate == null
                  ? 'USD ${_money(usdBalance)} · tasa no disponible'
                  : 'USD ${_money(usdBalance)} ≈ '
                        'DOP ${_money(usdBalance * usdRate)}',
              style: GoogleFonts.quicksand(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                color: Colors.white.withValues(alpha: 0.85),
              ),
            ),
          ],
          const SizedBox(height: 20),
          Row(
            children: [
              Expanded(
                child: _BalanceMiniStat(
                  label: 'Ingresos del mes',
                  amount: toPrimary(monthlyIncome),
                  currency: displayCurrency,
                  icon: TablerIcons.trending_up,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _BalanceMiniStat(
                  label: 'Gastos del mes',
                  amount: toPrimary(monthlyExpense),
                  currency: displayCurrency,
                  icon: TablerIcons.trending_down,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildMonthSummaryCard({
    required double totalSpent,
    required double budgetedSpent,
    required double budget,
    required List<_ExpenseSlice> allSlices,
    required List<_ExpenseSlice> budgetSlices,
    required DateTime now,
    required String currency,
  }) {
    return _MonthSummaryCard(
      totalSpent: totalSpent,
      budgetedSpent: budgetedSpent,
      budget: budget,
      allSlices: allSlices,
      budgetSlices: budgetSlices,
      now: now,
      currency: currency,
    );
  }

  Widget _buildWeekCard(List<_DayChartData> days) {
    final weekIncome = days.fold<double>(0, (sum, day) => sum + day.income);
    final weekExpense = days.fold<double>(0, (sum, day) => sum + day.expense);
    final hasData = weekIncome > 0 || weekExpense > 0;
    final usdRate = _usdToDop;
    final primaryUsd =
        AppSettings.instance.primaryCurrency == 'USD' &&
        usdRate != null &&
        usdRate > 0;
    final displayCurrency = primaryUsd ? 'USD' : 'DOP';
    double toPrimary(double dop) => primaryUsd ? dop / usdRate : dop;

    return _SectionCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              // El título es un botón: abre la configuración del gráfico
              // (periodo y tipo).
              Expanded(
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: _openChartSettings,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Flexible(
                            child: Text(
                              _chartTitle(_chartRange),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: GoogleFonts.quicksand(
                                fontSize: 16,
                                fontWeight: FontWeight.bold,
                                color: const Color(0xFF374151),
                              ),
                            ),
                          ),
                          const SizedBox(width: 4),
                          Icon(
                            TablerIcons.adjustments_horizontal,
                            size: 15,
                            color: Colors.grey[400],
                          ),
                        ],
                      ),
                      Text(
                        'Ingresos vs. gastos',
                        style: GoogleFonts.quicksand(
                          fontSize: 10,
                          fontWeight: FontWeight.w600,
                          color: Colors.grey[400],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const _LegendDot(color: _incomeGreen, label: 'Ingresos'),
              const SizedBox(width: 10),
              const _LegendDot(color: _expenseRed, label: 'Gastos'),
            ],
          ),
          const SizedBox(height: 18),
          if (hasData)
            _chartStyle == _ChartStyle.line
                ? _WeeklyLineChart(days: days)
                : _WeeklyBarChart(days: days)
          else
            _EmptyChart(
              icon: _chartStyle == _ChartStyle.line
                  ? TablerIcons.chart_line
                  : TablerIcons.chart_bar,
              message: _chartEmptyMessage(_chartRange),
            ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: _WeekTotal(
                  label: 'Ingresos',
                  amount: toPrimary(weekIncome),
                  currency: displayCurrency,
                  color: _incomeGreen,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _WeekTotal(
                  label: 'Gastos',
                  amount: toPrimary(weekExpense),
                  currency: displayCurrency,
                  color: _expenseRed,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildRecentHeader(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: Text(
            'Actividad reciente',
            style: GoogleFonts.quicksand(
              fontSize: 18,
              fontWeight: FontWeight.bold,
              color: const Color(0xFF374151),
            ),
          ),
        ),
        TextButton(
          style: TextButton.styleFrom(
            padding: EdgeInsets.zero,
            minimumSize: Size.zero,
            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
          ),
          onPressed: () => Navigator.pushNamed(context, '/history'),
          child: Row(
            children: [
              Text(
                'VER TODO',
                style: GoogleFonts.quicksand(
                  fontSize: 10,
                  fontWeight: FontWeight.bold,
                  color: _primaryPurple,
                  letterSpacing: 0.5,
                ),
              ),
              const SizedBox(width: 4),
              const Icon(
                Icons.arrow_forward_ios,
                size: 10,
                color: _primaryPurple,
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildEmptyRecent(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: const Color(0xFFF3F4F6)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.02),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Row(
        children: [
          Container(
            width: 46,
            height: 46,
            decoration: BoxDecoration(
              color: _primaryPurple.withValues(alpha: 0.08),
              borderRadius: BorderRadius.circular(14),
            ),
            child: const Icon(
              TablerIcons.receipt,
              color: _primaryPurple,
              size: 22,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Aún no hay movimientos',
                  style: GoogleFonts.quicksand(
                    fontSize: 13,
                    fontWeight: FontWeight.bold,
                    color: const Color(0xFF1F2937),
                  ),
                ),
                Text(
                  'Registra tu primer gasto, ingreso o transferencia.',
                  style: GoogleFonts.quicksand(
                    fontSize: 10,
                    fontWeight: FontWeight.w600,
                    color: Colors.grey[500],
                  ),
                ),
              ],
            ),
          ),
          TextButton(
            style: TextButton.styleFrom(
              padding: EdgeInsets.zero,
              minimumSize: Size.zero,
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            ),
            onPressed: () => Navigator.pushNamed(context, '/tfScreen'),
            child: Text(
              'REGISTRAR',
              style: GoogleFonts.quicksand(
                fontSize: 10,
                fontWeight: FontWeight.bold,
                color: _primaryPurple,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Componentes visuales
// ---------------------------------------------------------------------------

class _SectionCard extends StatelessWidget {
  final Widget child;

  const _SectionCard({required this.child});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(28),
        border: Border.all(color: const Color(0xFFF3F4F6)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.025),
            blurRadius: 18,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: child,
    );
  }
}

class _BalanceMiniStat extends StatelessWidget {
  final String label;
  final double amount;
  final IconData icon;
  final String currency;

  const _BalanceMiniStat({
    required this.label,
    required this.amount,
    required this.icon,
    this.currency = 'DOP',
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.13),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        children: [
          Icon(icon, color: Colors.white.withValues(alpha: 0.8), size: 16),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.quicksand(
                    fontSize: 9,
                    fontWeight: FontWeight.bold,
                    color: Colors.white.withValues(alpha: 0.7),
                  ),
                ),
                Text(
                  '$currency ${_money(amount)}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.quicksand(
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                    color: Colors.white,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _LegendDot extends StatelessWidget {
  final Color color;
  final String label;

  const _LegendDot({required this.color, required this.label});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(
          width: 7,
          height: 7,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 4),
        Text(
          label,
          style: GoogleFonts.quicksand(
            fontSize: 9,
            fontWeight: FontWeight.bold,
            color: Colors.grey[500],
          ),
        ),
      ],
    );
  }
}

class _LegendRow extends StatelessWidget {
  final _ExpenseSlice slice;

  const _LegendRow({required this.slice});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        children: [
          Container(
            width: 8,
            height: 8,
            decoration: BoxDecoration(
              color: slice.color,
              shape: BoxShape.circle,
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              slice.name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: GoogleFonts.quicksand(
                fontSize: 10,
                fontWeight: FontWeight.bold,
                color: const Color(0xFF374151),
              ),
            ),
          ),
          Text(
            _money(slice.value),
            style: GoogleFonts.quicksand(
              fontSize: 10,
              fontWeight: FontWeight.bold,
              color: Colors.grey[600],
            ),
          ),
        ],
      ),
    );
  }
}

/// Tarjeta "Resumen del mes".
///
/// Arranca en **presupuesto**: gráfico y avance solo de las categorías
/// presupuestadas (las que tienen objetivo > 0). Un toque en el bloque inferior
/// cambia a **gastado este mes**: toda la vista, gráfico incluido, pasa al gasto
/// total del mes.
class _MonthSummaryCard extends StatefulWidget {
  final double totalSpent;
  final double budgetedSpent;
  final double budget;
  final List<_ExpenseSlice> allSlices;
  final List<_ExpenseSlice> budgetSlices;
  final DateTime now;
  final String currency;

  const _MonthSummaryCard({
    required this.totalSpent,
    required this.budgetedSpent,
    required this.budget,
    required this.allSlices,
    required this.budgetSlices,
    required this.now,
    this.currency = 'DOP',
  });

  @override
  State<_MonthSummaryCard> createState() => _MonthSummaryCardState();
}

class _MonthSummaryCardState extends State<_MonthSummaryCard> {
  bool _onlyBudget = true;

  @override
  Widget build(BuildContext context) {
    final showBudget = _onlyBudget;
    final slices = showBudget ? widget.budgetSlices : widget.allSlices;
    final shownTotal = showBudget ? widget.budgetedSpent : widget.totalSpent;
    final progress = widget.budget > 0
        ? (widget.budgetedSpent / widget.budget).clamp(0.0, 1.0)
        : 0.0;

    return _SectionCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'Resumen del mes',
                  style: GoogleFonts.quicksand(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                    color: const Color(0xFF374151),
                  ),
                ),
              ),
              // Aviso de que la tarjeta se alterna, discreto y junto a la
              // fecha: solo el icono, sin texto que ensucie el diseño.
              GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => setState(() => _onlyBudget = !_onlyBudget),
                child: Padding(
                  padding: const EdgeInsets.only(right: 6),
                  child: Icon(
                    Icons.swap_horiz_rounded,
                    size: 15,
                    color: Colors.grey[400],
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 5,
                ),
                decoration: BoxDecoration(
                  color: _primaryPurple.withValues(alpha: 0.08),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  _monthLabel(widget.now),
                  style: GoogleFonts.quicksand(
                    fontSize: 9,
                    fontWeight: FontWeight.bold,
                    color: _primaryPurple,
                    letterSpacing: 0.8,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          if (slices.isEmpty)
            Row(
              children: [
                _DonutChart(slices: const [], total: 0, size: 118, currency: widget.currency),
                const SizedBox(width: 16),
                Expanded(
                  child: Text(
                    showBudget
                        ? 'No hay gastos en categorías con presupuesto. El gasto total sigue disponible abajo.'
                        : 'Aún no hay gastos este mes. Cuando registres uno, aquí verás el desglose por categoría.',
                    style: GoogleFonts.quicksand(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: Colors.grey[500],
                      height: 1.4,
                    ),
                  ),
                ),
              ],
            )
          else
            Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                _DonutChart(
                  slices: slices,
                  total: shownTotal,
                  size: 118,
                  currency: widget.currency,
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    children: slices
                        .map((slice) => _LegendRow(slice: slice))
                        .toList(),
                  ),
                ),
              ],
            ),
          const SizedBox(height: 18),
          const Divider(height: 1, color: Color(0xFFF3F4F6)),
          const SizedBox(height: 14),
          GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () => setState(() => _onlyBudget = !_onlyBudget),
            child: showBudget
                ? _buildBudgetBlock(progress)
                : _buildTotalBlock(),
          ),
        ],
      ),
    );
  }

  Widget _buildBudgetBlock(double progress) {
    return Column(
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                'Presupuesto mensual',
                style: GoogleFonts.quicksand(
                  fontSize: 11,
                  fontWeight: FontWeight.bold,
                  color: const Color(0xFF374151),
                ),
              ),
            ),
            Text(
              '${widget.currency} ${_money(widget.budgetedSpent)} / '
              '${widget.budget > 0 ? _money(widget.budget) : '—'}',
              style: GoogleFonts.quicksand(
                fontSize: 10,
                fontWeight: FontWeight.bold,
                color: Colors.grey[600],
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        _ProgressBar(progress: progress),
        const SizedBox(height: 8),
        if (widget.budget <= 0)
          Text(
            'Define un presupuesto en tus categorías de gasto para ver el avance.',
            style: GoogleFonts.quicksand(
              fontSize: 9,
              fontWeight: FontWeight.w600,
              color: Colors.grey[400],
            ),
          ),
      ],
    );
  }

  Widget _buildTotalBlock() {
    return Column(
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                'Gastado este mes',
                style: GoogleFonts.quicksand(
                  fontSize: 11,
                  fontWeight: FontWeight.bold,
                  color: const Color(0xFF374151),
                ),
              ),
            ),
            Text(
              '${widget.currency} ${_money(widget.totalSpent)}',
              style: GoogleFonts.quicksand(
                fontSize: 10,
                fontWeight: FontWeight.bold,
                color: Colors.grey[600],
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Align(
          alignment: Alignment.centerLeft,
          child: Text(
            'Incluye todas las categorías, tengan presupuesto o no.',
            style: GoogleFonts.quicksand(
              fontSize: 9,
              fontWeight: FontWeight.w600,
              color: Colors.grey[400],
            ),
          ),
        ),
      ],
    );
  }

}

class _ProgressBar extends StatelessWidget {
  final double progress;

  const _ProgressBar({required this.progress});

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth * progress.clamp(0.0, 1.0);
        return Stack(
          children: [
            Container(
              height: 8,
              decoration: BoxDecoration(
                color: const Color(0xFFF3F4F6),
                borderRadius: BorderRadius.circular(8),
              ),
            ),
            Container(
              width: width,
              height: 8,
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [_primaryPurple, _lilaPastel],
                ),
                borderRadius: BorderRadius.circular(8),
              ),
            ),
          ],
        );
      },
    );
  }
}

class _WeekTotal extends StatelessWidget {
  final String label;
  final double amount;
  final Color color;
  final String currency;

  const _WeekTotal({
    required this.label,
    required this.amount,
    required this.color,
    this.currency = 'DOP',
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.07),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: GoogleFonts.quicksand(
              fontSize: 9,
              fontWeight: FontWeight.bold,
              color: color.withValues(alpha: 0.8),
            ),
          ),
          Text(
            '$currency ${_money(amount)}',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: GoogleFonts.quicksand(
              fontSize: 12,
              fontWeight: FontWeight.bold,
              color: color,
            ),
          ),
        ],
      ),
    );
  }
}

class _EmptyChart extends StatelessWidget {
  final IconData icon;
  final String message;

  const _EmptyChart({required this.icon, required this.message});

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 112,
      width: double.infinity,
      decoration: BoxDecoration(
        color: const Color(0xFFFAFAFC),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFFF3F4F6)),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(icon, color: Colors.grey[300], size: 30),
          const SizedBox(height: 8),
          Text(
            message,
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
}

class _DonutChart extends StatelessWidget {
  final List<_ExpenseSlice> slices;
  final double total;
  final double size;
  final String currency;

  const _DonutChart({
    required this.slices,
    required this.total,
    required this.size,
    this.currency = 'DOP',
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: Stack(
        alignment: Alignment.center,
        children: [
          CustomPaint(
            size: Size.square(size),
            painter: _DonutPainter(slices: slices, total: total),
          ),
          Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                currency,
                style: GoogleFonts.quicksand(
                  fontSize: 8,
                  fontWeight: FontWeight.bold,
                  color: Colors.grey[400],
                  letterSpacing: 1,
                ),
              ),
              Text(
                _money(total),
                style: GoogleFonts.quicksand(
                  fontSize: 15,
                  fontWeight: FontWeight.bold,
                  color: const Color(0xFF1F2937),
                ),
              ),
              Text(
                'gastado',
                style: GoogleFonts.quicksand(
                  fontSize: 8,
                  fontWeight: FontWeight.w600,
                  color: Colors.grey[400],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _DonutPainter extends CustomPainter {
  final List<_ExpenseSlice> slices;
  final double total;

  const _DonutPainter({required this.slices, required this.total});

  @override
  void paint(Canvas canvas, Size size) {
    final strokeWidth = size.width * 0.16;
    final rect = Rect.fromCircle(
      center: size.center(Offset.zero),
      radius: (size.width - strokeWidth) / 2,
    );
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round;

    if (total <= 0 || slices.isEmpty) {
      paint.color = const Color(0xFFF3F4F6);
      canvas.drawArc(rect, -math.pi / 2, math.pi * 2, false, paint);
      return;
    }

    var startAngle = -math.pi / 2;
    const gap = 0.05;

    for (final slice in slices) {
      final sweep = (slice.value / total) * math.pi * 2;
      if (sweep <= 0) continue;
      paint.color = slice.color;
      final drawSweep = slices.length > 1 ? math.max(0.02, sweep - gap) : sweep;
      canvas.drawArc(rect, startAngle, drawSweep, false, paint);
      startAngle += sweep;
    }
  }

  @override
  bool shouldRepaint(covariant _DonutPainter oldDelegate) {
    return oldDelegate.total != total || oldDelegate.slices != slices;
  }
}

class _WeeklyBarChart extends StatelessWidget {
  final List<_DayChartData> days;

  const _WeeklyBarChart({required this.days});

  @override
  Widget build(BuildContext context) {
    final maxValue = days.fold<double>(
      0,
      (max, day) => math.max(max, math.max(day.income, day.expense)),
    );
    final chartMax = maxValue <= 0 ? 1.0 : maxValue;

    return SizedBox(
      height: 150,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final perDay = days.isEmpty
              ? 0.0
              : constraints.maxWidth / days.length;
          // Con 31 días (vista del mes) las barras se adelgazan para que
          // quepan las dos series; con 7 o 3 días se ven como siempre.
          final dense = perDay < 18;
          final padding = dense ? 1.0 : 2.0;
          final gap = dense ? 1.0 : 3.0;
          final barWidth = ((perDay - padding * 2 - gap) / 2).clamp(1.0, 8.0);
          final labelSize = dense ? 7.0 : 9.0;

          return Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: days.map((day) {
              return Expanded(
                child: Padding(
                  padding: EdgeInsets.symmetric(horizontal: padding),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          _ChartBar(
                            value: day.income,
                            maxValue: chartMax,
                            color: _incomeGreen,
                            width: barWidth,
                          ),
                          SizedBox(width: gap),
                          _ChartBar(
                            value: day.expense,
                            maxValue: chartMax,
                            color: _expenseRed,
                            width: barWidth,
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Text(
                        day.label,
                        maxLines: 1,
                        overflow: TextOverflow.clip,
                        style: GoogleFonts.quicksand(
                          fontSize: labelSize,
                          fontWeight: FontWeight.bold,
                          color: Colors.grey[400],
                        ),
                      ),
                    ],
                  ),
                ),
              );
            }).toList(),
          );
        },
      ),
    );
  }
}

class _ChartBar extends StatelessWidget {
  final double value;
  final double maxValue;
  final Color color;
  final double width;

  const _ChartBar({
    required this.value,
    required this.maxValue,
    required this.color,
    this.width = 8,
  });

  @override
  Widget build(BuildContext context) {
    const maxBarHeight = 112.0;
    final factor = value <= 0 ? 0.0 : (value / maxValue).clamp(0.05, 1.0);
    final height = value <= 0 ? 0.0 : maxBarHeight * factor;

    return Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(6),
      ),
    );
  }
}

class _RecentMovementCard extends StatelessWidget {
  final TransactionEntity transaction;
  final List<AccountEntity> accounts;
  final List<CategoryEntity> categories;

  const _RecentMovementCard({
    required this.transaction,
    required this.accounts,
    required this.categories,
  });

  @override
  Widget build(BuildContext context) {
    final movement = _resolveMovement(transaction, accounts, categories);

    return GestureDetector(
      onTap: () => Navigator.pushNamed(
        context,
        '/edit_transaction',
        arguments: transaction,
      ),
      child: Container(
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: const Color(0xFFF9FAFB)),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.02),
              blurRadius: 12,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Row(
          children: [
            Container(
              width: 46,
              height: 46,
              decoration: BoxDecoration(
                color: movement.color.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(14),
              ),
              child: Stack(
                alignment: Alignment.center,
                children: [
                  Icon(movement.icon, color: movement.color, size: 22),
                  if (transaction.isPrivate)
                    Positioned(
                      top: 2,
                      right: 2,
                      child: Icon(
                        Icons.lock,
                        size: 10,
                        color: Colors.grey[500],
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    movement.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: GoogleFonts.quicksand(
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                      color: const Color(0xFF1F2937),
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    '${_relativeDate(transaction.date)} • ${movement.subtitle}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: GoogleFonts.quicksand(
                      fontSize: 9,
                      fontWeight: FontWeight.w600,
                      color: Colors.grey[400],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Text(
              movement.amountLabel,
              style: GoogleFonts.quicksand(
                fontSize: 11,
                fontWeight: FontWeight.bold,
                color: movement.color,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Datos derivados
// ---------------------------------------------------------------------------

class _ExpenseSlice {
  final String name;
  final double value;
  final Color color;

  const _ExpenseSlice({
    required this.name,
    required this.value,
    required this.color,
  });
}

class _DayChartData {
  final DateTime date;
  final String label;
  final double income;
  final double expense;

  const _DayChartData({
    required this.date,
    required this.label,
    required this.income,
    required this.expense,
  });
}

class _ResolvedMovement {
  final String title;
  final String subtitle;
  final IconData icon;
  final Color color;
  final String amountLabel;

  const _ResolvedMovement({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.color,
    required this.amountLabel,
  });
}

List<_ExpenseSlice> _buildExpenseSlices(
  List<TransactionEntity> monthlyTransactions,
  List<CategoryEntity> categories,
) {
  final totals = <String, double>{};

  for (final transaction in monthlyTransactions.whereType<ExpenseEntity>()) {
    final key = transaction.categoryId.isEmpty
        ? '__without_category__'
        : transaction.categoryId;
    totals.update(
      key,
      (value) => value + transaction.amount,
      ifAbsent: () => transaction.amount,
    );
  }

  final entries = totals.entries.toList()
    ..sort((a, b) => b.value.compareTo(a.value));
  if (entries.isEmpty) {
    return [];
  }

  final slices = <_ExpenseSlice>[];
  double others = 0;

  for (var index = 0; index < entries.length; index++) {
    final entry = entries[index];
    final category = entry.key == '__without_category__'
        ? null
        : _findCategory(categories, entry.key);

    if (index < 4) {
      slices.add(
        _ExpenseSlice(
          name: category?.name ?? 'Sin categoría',
          value: entry.value,
          color: category?.color ?? _chartPalette[index % _chartPalette.length],
        ),
      );
    } else {
      others += entry.value;
    }
  }

  if (others > 0) {
    slices.add(
      _ExpenseSlice(
        name: 'Otras categorías',
        value: others,
        color: const Color(0xFF9CA3AF),
      ),
    );
  }

  return slices;
}

List<_DayChartData> _buildWeekDays(
  List<TransactionEntity> transactions,
  DateTime now,
) {
  final today = DateTime(now.year, now.month, now.day);

  return List.generate(7, (index) {
    final date = today.subtract(Duration(days: 6 - index));
    double income = 0;
    double expense = 0;

    for (final transaction in transactions) {
      if (!_isSameDay(transaction.date, date)) continue;
      final amount = _txAmountInDop(transaction);
      if (transaction is IncomeEntity) {
        income += amount;
      } else if (transaction is ExpenseEntity) {
        expense += amount;
      }
    }

    return _DayChartData(
      date: date,
      label: _localizedWeekdayLabels()[date.weekday - 1],
      income: income,
      expense: expense,
    );
  });
}

/// Buckets del gráfico según el periodo elegido:
/// - semana: 7 días (uno por día),
/// - mes: todos los días del mes actual (etiqueta cada 5 días),
/// - últimos 3 meses: 3 buckets mensuales.
List<_DayChartData> _buildChartData(
  List<TransactionEntity> transactions,
  DateTime now,
  _ChartRange range,
) {
  switch (range) {
    case _ChartRange.week:
      return _buildWeekDays(transactions, now);
    case _ChartRange.month:
      final daysInMonth = DateTime(now.year, now.month + 1, 0).day;
      return List.generate(daysInMonth, (index) {
        final day = index + 1;
        final date = DateTime(now.year, now.month, day);
        double income = 0;
        double expense = 0;
        for (final transaction in transactions) {
          if (!_isSameDay(transaction.date, date)) continue;
          final amount = _txAmountInDop(transaction);
          if (transaction is IncomeEntity) {
            income += amount;
          } else if (transaction is ExpenseEntity) {
            expense += amount;
          }
        }
        final label = (day == 1 || day % 5 == 0) ? '$day' : '';
        return _DayChartData(
          date: date,
          label: label,
          income: income,
          expense: expense,
        );
      });
    case _ChartRange.quarter:
      return List.generate(3, (index) {
        final monthDate = DateTime(now.year, now.month - 2 + index, 1);
        double income = 0;
        double expense = 0;
        for (final transaction in transactions) {
          if (transaction.date.year != monthDate.year ||
              transaction.date.month != monthDate.month) {
            continue;
          }
          final amount = _txAmountInDop(transaction);
          if (transaction is IncomeEntity) {
            income += amount;
          } else if (transaction is ExpenseEntity) {
            expense += amount;
          }
        }
        return _DayChartData(
          date: monthDate,
          label: _monthLabels[monthDate.month - 1],
          income: income,
          expense: expense,
        );
      });
  }
}

_ResolvedMovement _resolveMovement(
  TransactionEntity transaction,
  List<AccountEntity> accounts,
  List<CategoryEntity> categories,
) {
  final note = transaction.note.trim();

  if (transaction is TransferEntity) {
    final from = _findAccount(accounts, transaction.fromAccountId);
    final to = _findAccount(accounts, transaction.toAccountId);
    return _ResolvedMovement(
      title: '${from?.name ?? 'Cuenta'} → ${to?.name ?? 'Cuenta'}',
      subtitle: note.isEmpty ? 'Transferencia' : note,
      icon: Icons.swap_horiz,
      color: _transferBlue,
      amountLabel:
          '${transaction.currency} ${_money(transaction.amount)}',
    );
  }

  if (transaction is IncomeEntity) {
    final category = _findCategory(categories, transaction.categoryId);
    final account = _findAccount(accounts, transaction.accountId);
    return _ResolvedMovement(
      title: category?.name ?? 'Ingreso',
      subtitle: note.isEmpty ? account?.name ?? 'Ingreso' : note,
      icon: category?.icon ?? TablerIcons.trending_up,
      color: _incomeGreen,
      amountLabel:
          '+${transaction.currency} ${_money(transaction.amount)}',
    );
  }

  final expense = transaction as ExpenseEntity;
  final category = _findCategory(categories, expense.categoryId);
  final account = _findAccount(accounts, expense.accountId);
  return _ResolvedMovement(
    title: category?.name ?? 'Gasto',
    subtitle: note.isEmpty ? account?.name ?? 'Gasto' : note,
    icon: category?.icon ?? TablerIcons.trending_down,
    color: _expenseRed,
    amountLabel: '-${expense.currency} ${_money(expense.amount)}',
  );
}

AccountEntity? _findAccount(List<AccountEntity> accounts, String id) {
  for (final account in accounts) {
    if (account.id == id || account.remoteId == id) {
      return account;
    }
  }
  return null;
}

CategoryEntity? _findCategory(List<CategoryEntity> categories, String id) {
  for (final category in categories) {
    if (category.id == id || category.remoteId == id) {
      return category;
    }
  }
  return null;
}

bool _isSameMonth(DateTime a, DateTime b) =>
    a.year == b.year && a.month == b.month;

bool _isSameDay(DateTime a, DateTime b) =>
    a.year == b.year && a.month == b.month && a.day == b.day;

String _monthLabel(DateTime date) =>
    '${_monthLabels[date.month - 1]} ${date.year}';

String _relativeDate(DateTime date) {
  final now = DateTime.now();
  final today = DateTime(now.year, now.month, now.day);
  final value = DateTime(date.year, date.month, date.day);
  final difference = today.difference(value).inDays;

  if (difference == 0) return 'Hoy';
  if (difference == 1) return 'Ayer';
  return DateFormat('dd/MM').format(date);
}


/// Gráfico de líneas (ingresos y gastos por bucket) para la alternativa a las
/// columnas.
class _WeeklyLineChart extends StatelessWidget {
  final List<_DayChartData> days;

  const _WeeklyLineChart({required this.days});

  @override
  Widget build(BuildContext context) {
    final dense = days.length > 10;
    return SizedBox(
      height: 150,
      child: Column(
        children: [
          Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4),
              child: CustomPaint(
                size: Size.infinite,
                painter: _LineChartPainter(days: days),
              ),
            ),
          ),
          const SizedBox(height: 6),
          SizedBox(
            height: 12,
            child: Row(
              children: days
                  .map(
                    (day) => Expanded(
                      child: Text(
                        day.label,
                        textAlign: TextAlign.center,
                        maxLines: 1,
                        overflow: TextOverflow.clip,
                        style: GoogleFonts.quicksand(
                          fontSize: dense ? 7 : 9,
                          fontWeight: FontWeight.bold,
                          color: Colors.grey[400],
                        ),
                      ),
                    ),
                  )
                  .toList(),
            ),
          ),
        ],
      ),
    );
  }
}

class _LineChartPainter extends CustomPainter {
  final List<_DayChartData> days;

  const _LineChartPainter({required this.days});

  @override
  void paint(Canvas canvas, Size size) {
    if (days.isEmpty) return;
    final maxValue = days.fold<double>(
      0,
      (max, day) => math.max(max, math.max(day.income, day.expense)),
    );
    final chartMax = maxValue <= 0 ? 1.0 : maxValue;
    const topPad = 6.0;
    final bottom = size.height - 6;
    final chartHeight = bottom - topPad;

    double xAt(int index) {
      if (days.length == 1) return size.width / 2;
      return (size.width / (days.length - 1)) * index;
    }

    double yAt(double value) =>
        bottom - (value / chartMax).clamp(0.0, 1.0) * chartHeight;

    void drawSeries(double Function(_DayChartData) value, Color color) {
      final linePaint = Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round;
      final dotPaint = Paint()..color = color;
      final path = Path();
      for (var index = 0; index < days.length; index++) {
        final point = Offset(xAt(index), yAt(value(days[index])));
        if (index == 0) {
          path.moveTo(point.dx, point.dy);
        } else {
          path.lineTo(point.dx, point.dy);
        }
      }
      canvas.drawPath(path, linePaint);
      if (days.length <= 8) {
        for (var index = 0; index < days.length; index++) {
          final point = Offset(xAt(index), yAt(value(days[index])));
          canvas.drawCircle(point, 2.2, dotPaint);
        }
      }
    }

    drawSeries((day) => day.income, _incomeGreen);
    drawSeries((day) => day.expense, _expenseRed);
  }

  @override
  bool shouldRepaint(covariant _LineChartPainter oldDelegate) =>
      oldDelegate.days != days;
}

/// Hoja para elegir el periodo y el tipo del gráfico de Inicio.
class _ChartSettingsSheet extends StatefulWidget {
  final _ChartRange initialRange;
  final _ChartStyle initialStyle;
  final void Function(_ChartRange range, _ChartStyle style) onChanged;

  const _ChartSettingsSheet({
    required this.initialRange,
    required this.initialStyle,
    required this.onChanged,
  });

  @override
  State<_ChartSettingsSheet> createState() => _ChartSettingsSheetState();
}

class _ChartSettingsSheetState extends State<_ChartSettingsSheet> {
  late _ChartRange _range = widget.initialRange;
  late _ChartStyle _style = widget.initialStyle;

  void _apply() {
    widget.onChanged(_range, _style);
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(24, 20, 24, 28),
      decoration: const BoxDecoration(
        color: Color(0xFFFDFBFF),
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Center(
            child: Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: Colors.grey[300],
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ),
          const SizedBox(height: 16),
          Text(
            L10n.t('Configurar gráfico'),
            style: GoogleFonts.quicksand(
              fontSize: 16,
              fontWeight: FontWeight.bold,
              color: const Color(0xFF1F2937),
            ),
          ),
          const SizedBox(height: 16),
          Text(
            L10n.t('Periodo'),
            style: GoogleFonts.quicksand(
              fontSize: 10,
              fontWeight: FontWeight.bold,
              color: Colors.grey[500],
              letterSpacing: 1.2,
            ),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _ChartOptionChip(
                label: L10n.t('Últimos 7 días'),
                selected: _range == _ChartRange.week,
                onTap: () {
                  _range = _ChartRange.week;
                  _apply();
                },
              ),
              _ChartOptionChip(
                label: L10n.t('Este mes'),
                selected: _range == _ChartRange.month,
                onTap: () {
                  _range = _ChartRange.month;
                  _apply();
                },
              ),
              _ChartOptionChip(
                label: L10n.t('Últimos 3 meses'),
                selected: _range == _ChartRange.quarter,
                onTap: () {
                  _range = _ChartRange.quarter;
                  _apply();
                },
              ),
            ],
          ),
          const SizedBox(height: 18),
          Text(
            L10n.t('Tipo de gráfico'),
            style: GoogleFonts.quicksand(
              fontSize: 10,
              fontWeight: FontWeight.bold,
              color: Colors.grey[500],
              letterSpacing: 1.2,
            ),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: _ChartOptionChip(
                  icon: TablerIcons.chart_bar,
                  label: L10n.t('Barras'),
                  selected: _style == _ChartStyle.bars,
                  onTap: () {
                    _style = _ChartStyle.bars;
                    _apply();
                  },
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _ChartOptionChip(
                  icon: TablerIcons.chart_line,
                  label: L10n.t('Línea'),
                  selected: _style == _ChartStyle.line,
                  onTap: () {
                    _style = _ChartStyle.line;
                    _apply();
                  },
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),
          SizedBox(
            width: double.infinity,
            child: FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: const Color(0xFF9333EA),
                padding: const EdgeInsets.symmetric(vertical: 13),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
              onPressed: () => Navigator.of(context).pop(),
              child: Text(
                L10n.t('Listo'),
                style: GoogleFonts.quicksand(fontWeight: FontWeight.bold),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ChartOptionChip extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;
  final IconData? icon;

  const _ChartOptionChip({
    required this.label,
    required this.selected,
    required this.onTap,
    this.icon,
  });

  @override
  Widget build(BuildContext context) {
    const purple = Color(0xFF9333EA);
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
        decoration: BoxDecoration(
          color: selected ? purple.withValues(alpha: 0.1) : Colors.white,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: selected ? purple : const Color(0xFFE5E7EB),
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            if (icon != null) ...[
              Icon(icon, size: 15, color: selected ? purple : Colors.grey[500]),
              const SizedBox(width: 6),
            ],
            Text(
              label,
              style: GoogleFonts.quicksand(
                fontSize: 12,
                fontWeight: FontWeight.bold,
                color: selected ? purple : Colors.grey[600],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
