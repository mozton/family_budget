import 'package:family_budget/features/finance/accounts/domain/entities/account_entity.dart';
import 'package:family_budget/features/finance/accounts/presentation/bloc/account_bloc.dart';
import 'package:family_budget/features/finance/accounts/presentation/bloc/account_event.dart';
import 'package:family_budget/features/finance/categories/domain/entities/category_entity.dart';
import 'package:family_budget/features/finance/categories/presentation/bloc/category_bloc.dart';
import 'package:family_budget/features/finance/categories/presentation/bloc/category_event.dart';
import 'package:family_budget/core/currency/currency.dart';
import 'package:family_budget/features/finance/transactions/domain/entities/expense_entity.dart';
import 'package:family_budget/features/finance/transactions/domain/entities/income_entity.dart';
import 'package:family_budget/features/finance/transactions/domain/entities/transaction_entity.dart';
import 'package:family_budget/features/finance/transactions/domain/entities/transfer_entity.dart';
import 'package:family_budget/features/finance/transactions/presentation/bloc/transaction_bloc.dart';
import 'package:family_budget/features/finance/transactions/presentation/bloc/transaction_event.dart';
import 'package:family_budget/features/finance/transactions/presentation/bloc/transaction_state.dart';
import 'package:family_budget/features/finance/transactions/presentation/widgets/transaction_item.dart';
import 'package:flutter/material.dart' hide Text;
import 'package:family_budget/core/l10n/l10n.dart';
import 'package:family_budget/core/l10n/app_text.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_slidable/flutter_slidable.dart';
import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';

/// Historial de movimientos. Permite editar y eliminar transacciones.
///
/// Al eliminar una transferencia, el datasource revierte el monto que se había
/// descontado de la cuenta de origen y el que se había sumado a la de destino.
class MovementsView extends StatefulWidget {
  const MovementsView({super.key});

  @override
  State<MovementsView> createState() => _MovementsViewState();
}

enum _DatePreset { all, today, last7, thisMonth, lastMonth, custom }

class _MovementsViewState extends State<MovementsView> {
  /// Filtro por categoría; `null` = todas.
  CategoryEntity? _categoryFilter;

  /// Filtro por fechas: días de inicio y fin, ambos incluidos; `null` = todas.
  DateTimeRange? _dateFilter;
  _DatePreset _datePreset = _DatePreset.all;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFFDFBFF),
      body: SafeArea(
        child: BlocConsumer<TransactionBloc, TransactionState>(
          listenWhen: (previous, current) =>
              previous.mutationCount != current.mutationCount ||
              previous.errorMessage != current.errorMessage,
          listener: (context, state) {
            if (state.errorMessage != null) {
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text(state.errorMessage!),
                  backgroundColor: const Color(0xFFEF4444),
                ),
              );
              return;
            }

            if (state.isLoading) {
              return;
            }

            // Cualquier creación/edición/borrado afecta saldos y categorías.
            context.read<AccountBloc>().add(LoadAccountsEvent());
            context.read<CategoryBloc>().add(LoadCategoriesEvent());

            if (state.lastMutation == TransactionMutation.deleted) {
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text(
                    'Movimiento eliminado. Los saldos volvieron a su estado anterior.',
                  ),
                  backgroundColor: Color(0xFF10B981),
                ),
              );
            }
          },
          builder: (context, state) {
            final filtered = _applyFilters(state.transactions);
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _buildHeader(context, state, filtered),
                Expanded(child: _buildBody(context, state, filtered)),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _buildHeader(
    BuildContext context,
    TransactionState state,
    List<TransactionEntity> filtered,
  ) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 20, 24, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Movimientos',
                    style: GoogleFonts.quicksand(
                      fontSize: 30,
                      fontWeight: FontWeight.bold,
                      color: const Color(0xFF1F2937),
                      letterSpacing: -0.5,
                    ),
                  ),
                  Text(
                    'Historial de gastos, ingresos y transferencias',
                    style: GoogleFonts.quicksand(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: Colors.grey[500],
                    ),
                  ),
                ],
              ),
              IconButton(
                tooltip: L10n.t('Recargar'),
                onPressed: () {
                  context.read<TransactionBloc>().add(
                    const LoadTransactionsEvent(),
                  );
                },
                icon: const Icon(Icons.refresh, color: Color(0xFF9333EA)),
              ),
            ],
          ),
          const SizedBox(height: 16),
          _buildSummary(filtered),
          _buildFilterBar(context),
        ],
      ),
    );
  }

  /// Los chips muestran el equivalente en DOP: cada movimiento en dólares se
  /// convierte con su tasa congelada. Las filas de abajo siguen mostrando la
  /// moneda original de cada uno.
  double _toDop(TransactionEntity transaction) {
    if (transaction.currency != Currencies.usd) {
      return transaction.amount;
    }
    return transaction.amount * (transaction.fxRate > 1 ? transaction.fxRate : 1.0);
  }

  Widget _buildSummary(List<TransactionEntity> transactions) {
    final totalIncome = transactions.whereType<IncomeEntity>().fold<double>(
      0,
      (sum, item) => sum + _toDop(item),
    );
    final totalExpense = transactions.whereType<ExpenseEntity>().fold<double>(
      0,
      (sum, item) => sum + _toDop(item),
    );

    return Row(
      children: [
        Expanded(
          child: _SummaryChip(
            label: 'Ingresos',
            amount: totalIncome,
            color: const Color(0xFF10B981),
            icon: TablerIcons.trending_up,
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: _SummaryChip(
            label: 'Gastos',
            amount: totalExpense,
            color: const Color(0xFFEF4444),
            icon: TablerIcons.trending_down,
          ),
        ),
      ],
    );
  }

  Widget _buildBody(
    BuildContext context,
    TransactionState state,
    List<TransactionEntity> filtered,
  ) {
    if (state.isLoading && state.transactions.isEmpty) {
      return const Center(
        child: CircularProgressIndicator(color: Color(0xFF9333EA)),
      );
    }

    if (state.transactions.isEmpty) {
      return RefreshIndicator(
        color: const Color(0xFF9333EA),
        onRefresh: () async {
          context.read<TransactionBloc>().add(const LoadTransactionsEvent());
        },
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.all(24),
          children: [
            const SizedBox(height: 60),
            Icon(TablerIcons.receipt, size: 72, color: Colors.grey[300]),
            const SizedBox(height: 16),
            Text(
              'Aún no tienes movimientos',
              textAlign: TextAlign.center,
              style: GoogleFonts.quicksand(
                fontSize: 18,
                fontWeight: FontWeight.bold,
                color: Colors.grey[500],
              ),
            ),
            const SizedBox(height: 6),
            Text(
              'Registra un gasto, ingreso o transferencia con el botón +',
              textAlign: TextAlign.center,
              style: GoogleFonts.quicksand(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: Colors.grey[400],
              ),
            ),
          ],
        ),
      );
    }

    if (filtered.isEmpty) {
      return RefreshIndicator(
        color: const Color(0xFF9333EA),
        onRefresh: () async {
          context.read<TransactionBloc>().add(const LoadTransactionsEvent());
        },
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.all(24),
          children: [
            const SizedBox(height: 60),
            Icon(TablerIcons.filter, size: 64, color: Colors.grey[300]),
            const SizedBox(height: 16),
            Text(
              'Sin movimientos con estos filtros',
              textAlign: TextAlign.center,
              style: GoogleFonts.quicksand(
                fontSize: 17,
                fontWeight: FontWeight.bold,
                color: Colors.grey[500],
              ),
            ),
            const SizedBox(height: 6),
            Text(
              'Prueba con otra categoría o rango de fechas.',
              textAlign: TextAlign.center,
              style: GoogleFonts.quicksand(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: Colors.grey[400],
              ),
            ),
            const SizedBox(height: 16),
            Center(
              child: TextButton.icon(
                onPressed: _clearFilters,
                icon: const Icon(TablerIcons.filter_off, size: 16),
                label: Text(
                  L10n.t('Limpiar filtros'),
                  style: GoogleFonts.quicksand(fontWeight: FontWeight.bold),
                ),
              ),
            ),
          ],
        ),
      );
    }

    return RefreshIndicator(
      color: const Color(0xFF9333EA),
      onRefresh: () async {
        context.read<TransactionBloc>().add(const LoadTransactionsEvent());
      },
      child: ListView.builder(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
        itemCount: filtered.length,
        itemBuilder: (context, index) {
          final transaction = filtered[index];
          return _TransactionTile(transaction: transaction);
        },
      ),
    );
  }

  // ── Filtros ──────────────────────────────────────────────────────────────

  bool _matchesCategory(TransactionEntity transaction, CategoryEntity category) {
    String? categoryId;
    if (transaction is ExpenseEntity) {
      categoryId = transaction.categoryId;
    } else if (transaction is IncomeEntity) {
      categoryId = transaction.categoryId;
    }
    if (categoryId == null || categoryId.isEmpty) return false;
    return categoryId == category.id || categoryId == category.remoteId;
  }

  List<TransactionEntity> _applyFilters(List<TransactionEntity> transactions) {
    final category = _categoryFilter;
    final range = _dateFilter;
    if (category == null && range == null) return transactions;

    DateTime dayOf(DateTime date) => DateTime(date.year, date.month, date.day);
    final start = range == null ? null : dayOf(range.start);
    final end = range == null ? null : dayOf(range.end);

    return transactions.where((transaction) {
      if (category != null && !_matchesCategory(transaction, category)) {
        return false;
      }
      if (start != null && end != null) {
        final day = dayOf(transaction.date);
        if (day.isBefore(start) || day.isAfter(end)) return false;
      }
      return true;
    }).toList(growable: false);
  }

  DateTimeRange? _rangeFor(_DatePreset preset) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    switch (preset) {
      case _DatePreset.all:
        return null;
      case _DatePreset.today:
        return DateTimeRange(start: today, end: today);
      case _DatePreset.last7:
        return DateTimeRange(
          start: today.subtract(const Duration(days: 6)),
          end: today,
        );
      case _DatePreset.thisMonth:
        return DateTimeRange(
          start: DateTime(now.year, now.month, 1),
          end: DateTime(now.year, now.month + 1, 0),
        );
      case _DatePreset.lastMonth:
        return DateTimeRange(
          start: DateTime(now.year, now.month - 1, 1),
          end: DateTime(now.year, now.month, 0),
        );
      case _DatePreset.custom:
        return _dateFilter;
    }
  }

  String _dateLabel() {
    final range = _dateFilter;
    if (range == null) return L10n.t('Fecha');
    switch (_datePreset) {
      case _DatePreset.all:
        return L10n.t('Fecha');
      case _DatePreset.today:
        return L10n.t('Hoy');
      case _DatePreset.last7:
        return L10n.t('Últimos 7 días');
      case _DatePreset.thisMonth:
        return L10n.t('Este mes');
      case _DatePreset.lastMonth:
        return L10n.t('Mes pasado');
      case _DatePreset.custom:
        final format = DateFormat('dd/MM/yy');
        return '${format.format(range.start)} – ${format.format(range.end)}';
    }
  }

  void _clearFilters() {
    setState(() {
      _categoryFilter = null;
      _dateFilter = null;
      _datePreset = _DatePreset.all;
    });
  }

  Future<void> _pickCategory(BuildContext context) async {
    final categories = context.read<CategoryBloc>().state.categories;
    final pick = await showModalBottomSheet<_CategoryFilterPick>(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (_) => _CategoryFilterSheet(
        categories: categories,
        selectedId: _categoryFilter?.remoteId.isNotEmpty == true
            ? _categoryFilter!.remoteId
            : _categoryFilter?.id,
      ),
    );
    if (pick == null) return;
    setState(() => _categoryFilter = pick.category);
  }

  Future<void> _pickDate(BuildContext context) async {
    final choice = await showModalBottomSheet<_DatePreset>(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (_) => _DateFilterSheet(
        selected: _datePreset,
        labels: {
          _DatePreset.all: L10n.t('Todas las fechas'),
          _DatePreset.today: L10n.t('Hoy'),
          _DatePreset.last7: L10n.t('Últimos 7 días'),
          _DatePreset.thisMonth: L10n.t('Este mes'),
          _DatePreset.lastMonth: L10n.t('Mes pasado'),
          _DatePreset.custom: L10n.t('Rango personalizado…'),
        },
      ),
    );
    if (choice == null || !context.mounted) return;
    if (choice == _DatePreset.custom) {
      final now = DateTime.now();
      final range = await showDateRangePicker(
        context: context,
        firstDate: DateTime(2020),
        lastDate: DateTime(now.year + 1, 12, 31),
        initialDateRange: _dateFilter,
        helpText: L10n.t('Elige el rango de fechas'),
        cancelText: L10n.t('Cancelar'),
        confirmText: L10n.t('Aceptar'),
        saveText: L10n.t('Aceptar'),
      );
      if (range == null || !mounted) return;
      setState(() {
        _dateFilter = range;
        _datePreset = _DatePreset.custom;
      });
      return;
    }
    setState(() {
      _datePreset = choice;
      _dateFilter = _rangeFor(choice);
    });
  }

  Widget _buildFilterBar(BuildContext context) {
    final hasFilters = _categoryFilter != null || _dateFilter != null;
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: Wrap(
        spacing: 8,
        runSpacing: 8,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          _FilterChipButton(
            icon: TablerIcons.category,
            label: _categoryFilter?.name ?? L10n.t('Categoría'),
            active: _categoryFilter != null,
            onTap: () => _pickCategory(context),
          ),
          _FilterChipButton(
            icon: TablerIcons.calendar,
            label: _dateLabel(),
            active: _dateFilter != null,
            onTap: () => _pickDate(context),
          ),
          if (hasFilters)
            TextButton.icon(
              onPressed: _clearFilters,
              icon: const Icon(TablerIcons.filter_off, size: 15),
              label: Text(
                L10n.t('Limpiar filtros'),
                style: GoogleFonts.quicksand(fontWeight: FontWeight.bold),
              ),
              style: TextButton.styleFrom(
                foregroundColor: const Color(0xFF9333EA),
              ),
            ),
        ],
      ),
    );
  }
}

class _SummaryChip extends StatelessWidget {
  final String label;
  final double amount;
  final Color color;
  final IconData icon;

  const _SummaryChip({
    required this.label,
    required this.amount,
    required this.color,
    required this.icon,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: color.withValues(alpha: 0.15)),
      ),
      child: Row(
        children: [
          Icon(icon, color: color, size: 18),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: GoogleFonts.quicksand(
                    fontSize: 10,
                    fontWeight: FontWeight.bold,
                    color: color.withValues(alpha: 0.8),
                  ),
                ),
                Text(
                  'DOP ${NumberFormat('#,##0.00', 'en_US').format(amount)}',
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.quicksand(
                    fontSize: 13,
                    fontWeight: FontWeight.bold,
                    color: color,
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

class _TransactionTile extends StatelessWidget {
  final TransactionEntity transaction;

  const _TransactionTile({required this.transaction});

  @override
  Widget build(BuildContext context) {
    final accounts = context.watch<AccountBloc>().state.accounts;
    final categories = context.watch<CategoryBloc>().state.categories;

    final category = _findCategory(categories);
    final data = _displayData(accounts, category);
    return Slidable(
      key: ValueKey(transaction.remoteId),
      endActionPane: ActionPane(
        motion: const ScrollMotion(),
        extentRatio: 0.5,
        children: [
          SlidableAction(
            onPressed: (_) {
              Navigator.pushNamed(
                context,
                '/edit_transaction',
                arguments: transaction,
              );
            },
            borderRadius: BorderRadius.circular(20),
            backgroundColor: Colors.white,
            foregroundColor: Colors.grey[700]!,
            icon: TablerIcons.edit,
            label: 'Editar',
          ),
          SlidableAction(
            onPressed: (_) => _confirmDelete(context),
            borderRadius: BorderRadius.circular(20),
            backgroundColor: Colors.white,
            foregroundColor: const Color(0xFFEF4444),
            icon: TablerIcons.trash,
            label: 'Eliminar',
          ),
        ],
      ),
      child: TransactionItem(
        title: data.title,
        date: DateFormat('yyyy-MM-dd').format(transaction.date),
        user: data.subtitle,
        amount: NumberFormat('#,##0.00', 'en_US').format(transaction.amount),
        currency: transaction.currency,
        amountColor: data.color,
        isPrivate: transaction.isPrivate,
        icon: data.icon,
        iconColor: data.color,
      ),
    );
  }

  CategoryEntity? _findCategory(List<CategoryEntity> categories) {
    final tx = transaction;
    String? categoryId;
    if (tx is ExpenseEntity) {
      categoryId = tx.categoryId;
    } else if (tx is IncomeEntity) {
      categoryId = tx.categoryId;
    }
    if (categoryId == null || categoryId.isEmpty) {
      return null;
    }

    for (final category in categories) {
      if (category.id == categoryId || category.remoteId == categoryId) {
        return category;
      }
    }
    return null;
  }

  AccountEntity? _findAccount(List<AccountEntity> accounts, String id) {
    for (final account in accounts) {
      if (account.id == id || account.remoteId == id) {
        return account;
      }
    }
    return null;
  }

  _TransactionDisplayData _displayData(
    List<AccountEntity> accounts,
    CategoryEntity? category,
  ) {
    final note = transaction.note.trim();

    if (transaction is TransferEntity) {
      final transfer = transaction as TransferEntity;
      final from = _findAccount(accounts, transfer.fromAccountId);
      final to = _findAccount(accounts, transfer.toAccountId);
      return _TransactionDisplayData(
        title: '${from?.name ?? 'Cuenta'} → ${to?.name ?? 'Cuenta'}',
        subtitle: note.isEmpty ? 'Transferencia' : note,
        color: const Color(0xFF3B82F6),
        icon: Icons.swap_horiz,
      );
    }

    if (transaction is IncomeEntity) {
      final account = _findAccount(
        accounts,
        (transaction as IncomeEntity).accountId,
      );
      return _TransactionDisplayData(
        title: category?.name ?? 'Ingreso',
        subtitle: note.isEmpty ? account?.name ?? 'Ingreso' : note,
        color: const Color(0xFF10B981),
        icon: category?.icon ?? TablerIcons.trending_up,
      );
    }

    final expense = transaction as ExpenseEntity;
    final account = _findAccount(accounts, expense.accountId);
    return _TransactionDisplayData(
      title: category?.name ?? 'Gasto',
      subtitle: note.isEmpty ? account?.name ?? 'Gasto' : note,
      color: const Color(0xFFEF4444),
      icon: category?.icon ?? TablerIcons.trending_down,
    );
  }

  Future<void> _confirmDelete(BuildContext context) async {
    final isTransfer = transaction is TransferEntity;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          backgroundColor: const Color(0xFFFDFBFF),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(28),
          ),
          title: Text(
            isTransfer ? '¿Eliminar transferencia?' : '¿Eliminar movimiento?',
            style: GoogleFonts.quicksand(fontWeight: FontWeight.bold),
          ),
          content: Text(
            isTransfer
                ? 'Se devolverá el monto a la cuenta de origen y se '
                      'descontará de la cuenta de destino. Los saldos '
                      'volverán a como estaban antes de la transferencia.'
                : 'El saldo de la cuenta y el acumulado de la categoría se '
                      'revertirán. Esta acción no se puede deshacer.',
            style: GoogleFonts.quicksand(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: Colors.grey[600],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: Text(
                'Cancelar',
                style: GoogleFonts.quicksand(
                  fontWeight: FontWeight.bold,
                  color: Colors.grey[600],
                ),
              ),
            ),
            FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: const Color(0xFFEF4444),
              ),
              onPressed: () => Navigator.pop(dialogContext, true),
              child: Text(
                'Eliminar',
                style: GoogleFonts.quicksand(fontWeight: FontWeight.bold),
              ),
            ),
          ],
        );
      },
    );

    if (confirmed == true && context.mounted) {
      context.read<TransactionBloc>().add(DeleteTransactionEvent(transaction));
    }
  }
}

class _TransactionDisplayData {
  final String title;
  final String subtitle;
  final Color color;
  final IconData icon;

  const _TransactionDisplayData({
    required this.title,
    required this.subtitle,
    required this.color,
    required this.icon,
  });
}


class _CategoryFilterPick {
  final CategoryEntity? category;

  const _CategoryFilterPick(this.category);
}

class _FilterChipButton extends StatelessWidget {
  final IconData icon;
  final String label;
  final bool active;
  final VoidCallback onTap;

  const _FilterChipButton({
    required this.icon,
    required this.label,
    required this.active,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final purple = const Color(0xFF9333EA);
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: active ? purple.withValues(alpha: 0.1) : Colors.white,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: active ? purple : const Color(0xFFE5E7EB),
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 15, color: active ? purple : Colors.grey[500]),
            const SizedBox(width: 6),
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 150),
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: GoogleFonts.quicksand(
                  fontSize: 11,
                  fontWeight: FontWeight.bold,
                  color: active ? purple : Colors.grey[600],
                ),
              ),
            ),
            if (active) ...[
              const SizedBox(width: 4),
              Icon(Icons.close_rounded, size: 13, color: purple),
            ],
          ],
        ),
      ),
    );
  }
}

class _DateFilterSheet extends StatelessWidget {
  final _DatePreset selected;
  final Map<_DatePreset, String> labels;

  const _DateFilterSheet({required this.selected, required this.labels});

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
            L10n.t('Filtrar por fecha'),
            style: GoogleFonts.quicksand(
              fontSize: 16,
              fontWeight: FontWeight.bold,
              color: const Color(0xFF1F2937),
            ),
          ),
          const SizedBox(height: 8),
          for (final preset in _DatePreset.values)
            InkWell(
              borderRadius: BorderRadius.circular(14),
              onTap: () => Navigator.of(context).pop(preset),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 11),
                child: Row(
                  children: [
                    Icon(
                      preset == selected
                          ? TablerIcons.circle_check
                          : TablerIcons.circle,
                      size: 20,
                      color: preset == selected
                          ? const Color(0xFF9333EA)
                          : Colors.grey[400],
                    ),
                    const SizedBox(width: 12),
                    Text(
                      labels[preset] ?? '',
                      style: GoogleFonts.quicksand(
                        fontSize: 14,
                        fontWeight: preset == selected
                            ? FontWeight.bold
                            : FontWeight.w600,
                        color: const Color(0xFF1F2937),
                      ),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _CategoryFilterSheet extends StatelessWidget {
  final List<CategoryEntity> categories;
  final String? selectedId;

  const _CategoryFilterSheet({
    required this.categories,
    required this.selectedId,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(24, 20, 24, 28),
      decoration: const BoxDecoration(
        color: Color(0xFFFDFBFB),
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      child: SafeArea(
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
              L10n.t('Filtrar por categoría'),
              style: GoogleFonts.quicksand(
                fontSize: 16,
                fontWeight: FontWeight.bold,
                color: const Color(0xFF1F2937),
              ),
            ),
            const SizedBox(height: 8),
            InkWell(
              borderRadius: BorderRadius.circular(14),
              onTap: () =>
                  Navigator.of(context).pop(const _CategoryFilterPick(null)),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 11),
                child: Row(
                  children: [
                    Icon(
                      selectedId == null
                          ? TablerIcons.circle_check
                          : TablerIcons.circle,
                      size: 20,
                      color: selectedId == null
                          ? const Color(0xFF9333EA)
                          : Colors.grey[400],
                    ),
                    const SizedBox(width: 12),
                    Text(
                      L10n.t('Todas las categorías'),
                      style: GoogleFonts.quicksand(
                        fontSize: 14,
                        fontWeight: selectedId == null
                            ? FontWeight.bold
                            : FontWeight.w600,
                        color: const Color(0xFF1F2937),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            ConstrainedBox(
              constraints: const BoxConstraints(maxHeight: 380),
              child: ListView.builder(
                shrinkWrap: true,
                itemCount: categories.length,
                itemBuilder: (context, index) {
                  final category = categories[index];
                  final id = category.remoteId.isNotEmpty
                      ? category.remoteId
                      : category.id;
                  final selected = id == selectedId;
                  return InkWell(
                    borderRadius: BorderRadius.circular(14),
                    onTap: () => Navigator.of(
                      context,
                    ).pop(_CategoryFilterPick(category)),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 9),
                      child: Row(
                        children: [
                          Icon(
                            selected
                                ? TablerIcons.circle_check
                                : TablerIcons.circle,
                            size: 20,
                            color: selected
                                ? const Color(0xFF9333EA)
                                : Colors.grey[400],
                          ),
                          const SizedBox(width: 12),
                          Icon(
                            category.icon,
                            size: 18,
                            color: category.color ?? const Color(0xFF9333EA),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              category.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: GoogleFonts.quicksand(
                                fontSize: 14,
                                fontWeight: selected
                                    ? FontWeight.bold
                                    : FontWeight.w600,
                                color: const Color(0xFF1F2937),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}
