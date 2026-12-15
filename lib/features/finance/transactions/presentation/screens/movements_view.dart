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
class MovementsView extends StatelessWidget {
  const MovementsView({super.key});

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
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _buildHeader(context, state),
                Expanded(child: _buildBody(context, state)),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _buildHeader(BuildContext context, TransactionState state) {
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
          _buildSummary(state.transactions),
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

  Widget _buildBody(BuildContext context, TransactionState state) {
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

    return RefreshIndicator(
      color: const Color(0xFF9333EA),
      onRefresh: () async {
        context.read<TransactionBloc>().add(const LoadTransactionsEvent());
      },
      child: ListView.builder(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
        itemCount: state.transactions.length,
        itemBuilder: (context, index) {
          final transaction = state.transactions[index];
          return _TransactionTile(transaction: transaction);
        },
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
