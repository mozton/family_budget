import 'package:family_budget/features/finance/accounts/domain/entities/account_entity.dart';
import 'package:family_budget/features/finance/accounts/presentation/bloc/account_bloc.dart';
import 'package:family_budget/features/finance/accounts/presentation/bloc/account_event.dart';
import 'package:family_budget/features/finance/goals/domain/entities/goal_entity.dart';
import 'package:family_budget/features/finance/goals/presentation/bloc/goal_bloc.dart';
import 'package:family_budget/features/finance/goals/presentation/bloc/goal_event.dart';
import 'package:family_budget/features/finance/goals/presentation/bloc/goal_state.dart';
import 'package:family_budget/features/finance/goals/presentation/screens/goal_form_screen.dart';
import 'package:family_budget/features/finance/transactions/domain/entities/transaction_entity.dart';
import 'package:family_budget/features/finance/transactions/domain/entities/transfer_entity.dart';
import 'package:family_budget/features/finance/transactions/presentation/bloc/transaction_bloc.dart';
import 'package:family_budget/features/finance/transactions/presentation/bloc/transaction_event.dart';
import 'package:family_budget/features/finance/transactions/presentation/bloc/transaction_state.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';

/// Detalle de una meta: progreso, aportes, abonar y retirar.
class GoalDetailScreen extends StatelessWidget {
  final String goalRemoteId;

  const GoalDetailScreen({super.key, required this.goalRemoteId});

  static const _purple = Color(0xFF7C3AED);

  @override
  Widget build(BuildContext context) {
    return BlocListener<TransactionBloc, TransactionState>(
      listenWhen: (previous, current) =>
          previous.mutationCount != current.mutationCount,
      listener: (context, _) {
        context.read<GoalBloc>().add(const LoadGoalsEvent(silent: true));
      },
      child: BlocBuilder<GoalBloc, GoalState>(
      builder: (context, state) {
        final goal = state.byRemoteId(goalRemoteId);
        if (goal == null) {
          return Scaffold(
            backgroundColor: const Color(0xFFFDFBFF),
            appBar: AppBar(backgroundColor: const Color(0xFFFDFBFF)),
            body: Center(
              child: Text(
                'Esta meta ya no existe.',
                style: GoogleFonts.quicksand(fontWeight: FontWeight.w600),
              ),
            ),
          );
        }

        final savings = _savingsAccount(context);
        final contributions = _contributions(context, goal.remoteId, savings);

        return Scaffold(
          backgroundColor: const Color(0xFFFDFBFF),
          appBar: AppBar(
            backgroundColor: const Color(0xFFFDFBFF),
            elevation: 0,
            scrolledUnderElevation: 0,
            foregroundColor: const Color(0xFF1F2937),
            title: Text(
              goal.name,
              style: GoogleFonts.quicksand(
                fontSize: 16,
                fontWeight: FontWeight.bold,
              ),
            ),
            actions: [
              PopupMenuButton<String>(
                icon: const Icon(TablerIcons.dots, size: 20),
                onSelected: (value) => _onMenu(context, goal, value),
                itemBuilder: (_) => [
                  const PopupMenuItem(value: 'edit', child: Text('Editar')),
                  PopupMenuItem(
                    value: 'archive',
                    child: Text(
                      goal.isArchived ? 'Desarchivar' : 'Archivar',
                    ),
                  ),
                  const PopupMenuItem(
                    value: 'delete',
                    child: Text(
                      'Eliminar meta',
                      style: TextStyle(color: Color(0xFFEF4444)),
                    ),
                  ),
                ],
              ),
            ],
          ),
          body: SafeArea(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(24, 8, 24, 32),
              children: [
                _ProgressCard(goal: goal),
                const SizedBox(height: 16),
                Row(
                  children: [
                    Expanded(
                      child: FilledButton.icon(
                        style: FilledButton.styleFrom(
                          backgroundColor: _purple,
                          padding: const EdgeInsets.symmetric(vertical: 14),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                        ),
                        onPressed: state.isSubmitting
                            ? null
                            : () => _move(context, goal, isContribution: true),
                        icon: const Icon(TablerIcons.arrow_down, size: 16),
                        label: Text(
                          'Abonar',
                          style: GoogleFonts.quicksand(
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: OutlinedButton.icon(
                        style: OutlinedButton.styleFrom(
                          padding: const EdgeInsets.symmetric(vertical: 14),
                          side: const BorderSide(color: Color(0xFFE5E7EB)),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                        ),
                        onPressed:
                            state.isSubmitting || goal.savedAmount <= 0
                            ? null
                            : () =>
                                  _move(context, goal, isContribution: false),
                        icon: const Icon(TablerIcons.arrow_up, size: 16),
                        label: Text(
                          'Retirar',
                          style: GoogleFonts.quicksand(
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 24),
                Text(
                  'APORTES',
                  style: GoogleFonts.quicksand(
                    fontSize: 10,
                    fontWeight: FontWeight.bold,
                    color: Colors.grey[400],
                    letterSpacing: 1.4,
                  ),
                ),
                const SizedBox(height: 10),
                if (contributions.isEmpty)
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: const Color(0xFFF3F4F6)),
                    ),
                    child: Text(
                      'Aún no hay aportes. Pulsa "Abonar" y el dinero saldrá '
                      'de la cuenta que elijas.',
                      style: GoogleFonts.quicksand(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: Colors.grey[500],
                        height: 1.4,
                      ),
                    ),
                  )
                else
                  for (final item in contributions)
                    _ContributionTile(item: item, savings: savings),
              ],
            ),
          ),
        );
      },
      ),
    );
  }

  AccountEntity? _savingsAccount(BuildContext context) {
    final accounts = context.watch<AccountBloc>().state.accounts;
    for (final account in accounts) {
      if (account.isSavings && !account.isDeleted) {
        return account;
      }
    }
    return null;
  }

  /// Movimientos etiquetados con esta meta, del más reciente al más antiguo.
  List<_Contribution> _contributions(
    BuildContext context,
    String remoteId,
    AccountEntity? savings,
  ) {
    final transactions = context.watch<TransactionBloc>().state.transactions;
    final items = transactions
        .where(
          (transaction) =>
              transaction.goalRemoteId == remoteId && !transaction.isDeleted,
        )
        .map((transaction) {
          final isWithdrawal =
              savings != null &&
              transaction is TransferEntity &&
              transaction.fromAccountId == savings.remoteId;
          return _Contribution(
            transaction: transaction,
            isWithdrawal: isWithdrawal,
          );
        })
        .toList();

    items.sort((a, b) => b.transaction.date.compareTo(a.transaction.date));
    return items;
  }

  Future<void> _onMenu(
    BuildContext context,
    GoalEntity goal,
    String action,
  ) async {
    final bloc = context.read<GoalBloc>();
    switch (action) {
      case 'edit':
        Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (_) => BlocProvider.value(
              value: bloc,
              child: GoalFormScreen(goal: goal),
            ),
          ),
        );
        break;
      case 'archive':
        bloc.add(
          UpdateGoalEvent(
            GoalEntity(
              id: goal.id,
              remoteId: goal.remoteId,
              name: goal.name,
              targetAmount: goal.targetAmount,
              targetDate: goal.targetDate,
              icon: goal.icon,
              color: goal.color,
              isArchived: !goal.isArchived,
              isPrivate: goal.isPrivate,
              ownerId: goal.ownerId,
              vaultId: goal.vaultId,
              updatedAt: goal.updatedAt,
            ),
          ),
        );
        break;
      case 'delete':
        final confirmed = await showDialog<bool>(
          context: context,
          builder: (dialogContext) => AlertDialog(
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(24),
            ),
            title: Text(
              '¿Eliminar la meta?',
              style: GoogleFonts.quicksand(fontWeight: FontWeight.bold),
            ),
            content: Text(
              'Solo se borra el objetivo. El dinero ahorrado sigue en tu '
              'cuenta "${_savingsAccount(context)?.name ?? "Ahorros"}".',
              style: GoogleFonts.quicksand(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: Colors.grey[600],
                height: 1.4,
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(dialogContext, false),
                child: const Text('Cancelar'),
              ),
              FilledButton(
                style: FilledButton.styleFrom(
                  backgroundColor: const Color(0xFFEF4444),
                ),
                onPressed: () => Navigator.pop(dialogContext, true),
                child: const Text('Eliminar'),
              ),
            ],
          ),
        );
        if (confirmed == true) {
          bloc.add(DeleteGoalEvent(goal.remoteId));
          if (context.mounted) {
            Navigator.of(context).pop();
          }
        }
        break;
    }
  }

  Future<void> _move(
    BuildContext context,
    GoalEntity goal, {
    required bool isContribution,
  }) async {
    final accounts = context
        .read<AccountBloc>()
        .state
        .accounts
        .where((account) => !account.isSavings && !account.isDeleted)
        .toList(growable: false);

    if (accounts.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Necesitas una cuenta para mover dinero a la meta.'),
          backgroundColor: Color(0xFFEF4444),
        ),
      );
      return;
    }

    final result = await showModalBottomSheet<_MovementResult>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _MovementSheet(
        accounts: accounts,
        goal: goal,
        isContribution: isContribution,
      ),
    );
    if (result == null || !context.mounted) {
      return;
    }

    final bloc = context.read<GoalBloc>();
    if (isContribution) {
      bloc.add(
        ContributeToGoalEvent(
          goal: goal,
          fromAccountRemoteId: result.account.remoteId,
          amount: result.amount,
        ),
      );
    } else {
      bloc.add(
        WithdrawFromGoalEvent(
          goal: goal,
          toAccountRemoteId: result.account.remoteId,
          amount: result.amount,
        ),
      );
    }

    // El movimiento cambia saldos y la lista de movimientos: se recargan.
    context.read<AccountBloc>().add(LoadAccountsEvent());
    context.read<TransactionBloc>().add(const LoadTransactionsEvent());
  }
}

class _Contribution {
  final TransactionEntity transaction;
  final bool isWithdrawal;

  const _Contribution({required this.transaction, required this.isWithdrawal});
}

class _ContributionTile extends StatelessWidget {
  final _Contribution item;
  final AccountEntity? savings;

  const _ContributionTile({required this.item, required this.savings});

  @override
  Widget build(BuildContext context) {
    final transaction = item.transaction;
    const green = Color(0xFF10B981);
    final color = item.isWithdrawal ? const Color(0xFFF59E0B) : green;
    final sign = item.isWithdrawal ? '−' : '+';

    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFF3F4F6)),
      ),
      child: Row(
        children: [
          Icon(
            item.isWithdrawal ? TablerIcons.arrow_up : TablerIcons.arrow_down,
            size: 16,
            color: color,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  transaction.note,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.quicksand(
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                    color: const Color(0xFF1F2937),
                  ),
                ),
                Text(
                  DateFormat('dd/MM/yyyy').format(transaction.date),
                  style: GoogleFonts.quicksand(
                    fontSize: 10,
                    fontWeight: FontWeight.w600,
                    color: Colors.grey[400],
                  ),
                ),
              ],
            ),
          ),
          Text(
            '$sign DOP ${NumberFormat('#,##0.00', 'en_US').format(transaction.amount)}',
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

class _ProgressCard extends StatelessWidget {
  final GoalEntity goal;

  const _ProgressCard({required this.goal});

  @override
  Widget build(BuildContext context) {
    final achieved = goal.isAchieved;
    final accent = achieved ? const Color(0xFF10B981) : const Color(0xFF7C3AED);

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: const Color(0xFFF3F4F6)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: accent.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Icon(goal.icon, size: 22, color: accent),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'AHORRADO',
                      style: GoogleFonts.quicksand(
                        fontSize: 9,
                        fontWeight: FontWeight.bold,
                        color: Colors.grey[400],
                        letterSpacing: 1.4,
                      ),
                    ),
                    Text(
                      'DOP ${NumberFormat('#,##0.00', 'en_US').format(goal.savedAmount)}',
                      style: GoogleFonts.quicksand(
                        fontSize: 24,
                        fontWeight: FontWeight.bold,
                        color: const Color(0xFF1F2937),
                      ),
                    ),
                  ],
                ),
              ),
              if (achieved)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: accent.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    'CONSEGUIDA',
                    style: GoogleFonts.quicksand(
                      fontSize: 9,
                      fontWeight: FontWeight.bold,
                      color: accent,
                      letterSpacing: 0.8,
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 14),
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: LinearProgressIndicator(
              value: goal.progress,
              minHeight: 9,
              backgroundColor: const Color(0xFFF3F4F6),
              valueColor: AlwaysStoppedAnimation<Color>(accent),
            ),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Text(
                'Objetivo DOP '
                '${NumberFormat('#,##0.00', 'en_US').format(goal.targetAmount)}',
                style: GoogleFonts.quicksand(
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                  color: Colors.grey[500],
                ),
              ),
              const Spacer(),
              Text(
                goal.isAchieved
                    ? '¡Completada!'
                    : 'Faltan DOP '
                          '${NumberFormat('#,##0.00', 'en_US').format(goal.remaining)}',
                style: GoogleFonts.quicksand(
                  fontSize: 11,
                  fontWeight: FontWeight.bold,
                  color: accent,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _MovementResult {
  final double amount;
  final AccountEntity account;

  const _MovementResult({required this.amount, required this.account});
}

class _MovementSheet extends StatefulWidget {
  final List<AccountEntity> accounts;
  final GoalEntity goal;
  final bool isContribution;

  const _MovementSheet({
    required this.accounts,
    required this.goal,
    required this.isContribution,
  });

  @override
  State<_MovementSheet> createState() => _MovementSheetState();
}

class _MovementSheetState extends State<_MovementSheet> {
  final _amount = TextEditingController();
  late AccountEntity _account = widget.accounts.first;
  String? _error;

  @override
  void dispose() {
    _amount.dispose();
    super.dispose();
  }

  void _confirm() {
    final amount = double.tryParse(_amount.text.replaceAll(',', '.'));
    if (amount == null || amount <= 0) {
      setState(() => _error = 'Escribe un monto mayor que cero.');
      return;
    }
    if (!widget.isContribution && amount - 0.001 > widget.goal.savedAmount) {
      setState(
        () => _error =
            'La meta solo tiene '
            '${NumberFormat('#,##0.00', 'en_US').format(widget.goal.savedAmount)} '
            'ahorrado.',
      );
      return;
    }
    Navigator.of(
      context,
    ).pop(_MovementResult(amount: amount, account: _account));
  }

  @override
  Widget build(BuildContext context) {
    final isContribution = widget.isContribution;

    return Padding(
      padding: EdgeInsets.only(
        bottom: MediaQuery.of(context).viewInsets.bottom,
      ),
      child: Container(
        padding: const EdgeInsets.fromLTRB(24, 20, 24, 28),
        decoration: const BoxDecoration(
          color: Color(0xFFFDFBFF),
          borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              isContribution ? 'Abonar a "${widget.goal.name}"' : 'Retirar de "${widget.goal.name}"',
              style: GoogleFonts.quicksand(
                fontSize: 16,
                fontWeight: FontWeight.bold,
                color: const Color(0xFF1F2937),
              ),
            ),
            const SizedBox(height: 4),
            Text(
              isContribution
                  ? 'El dinero saldrá de la cuenta que elijas y se guardará '
                        'en "Ahorros".'
                  : 'El dinero volverá de "Ahorros" a la cuenta que elijas.',
              style: GoogleFonts.quicksand(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                color: Colors.grey[500],
                height: 1.35,
              ),
            ),
            const SizedBox(height: 16),
            Text(
              isContribution ? 'DESDE' : 'HACIA',
              style: GoogleFonts.quicksand(
                fontSize: 10,
                fontWeight: FontWeight.bold,
                color: Colors.grey[400],
                letterSpacing: 1.4,
              ),
            ),
            const SizedBox(height: 8),
            SizedBox(
              height: 74,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: widget.accounts.length,
                separatorBuilder: (_, _) => const SizedBox(width: 8),
                itemBuilder: (context, index) {
                  final account = widget.accounts[index];
                  final selected = account.remoteId == _account.remoteId;
                  return GestureDetector(
                    onTap: () => setState(() => _account = account),
                    child: Container(
                      width: 130,
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: selected
                            ? const Color(0xFF7C3AED).withValues(alpha: 0.1)
                            : Colors.white,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: selected
                              ? const Color(0xFF7C3AED)
                              : const Color(0xFFF3F4F6),
                        ),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            account.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: GoogleFonts.quicksand(
                              fontSize: 11,
                              fontWeight: FontWeight.bold,
                              color: const Color(0xFF1F2937),
                            ),
                          ),
                          const Spacer(),
                          Text(
                            'DOP ${NumberFormat('#,##0.00', 'en_US').format(account.balance)}',
                            style: GoogleFonts.quicksand(
                              fontSize: 10,
                              fontWeight: FontWeight.w600,
                              color: Colors.grey[500],
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
            const SizedBox(height: 16),
            TextField(
              controller: _amount,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              autofocus: true,
              style: GoogleFonts.quicksand(
                fontWeight: FontWeight.bold,
                fontSize: 18,
              ),
              onChanged: (_) {
                if (_error != null) {
                  setState(() => _error = null);
                }
              },
              decoration: InputDecoration(
                labelText: 'Monto (DOP)',
                filled: true,
                fillColor: Colors.white,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
            ),
            if (_error != null) ...[
              const SizedBox(height: 8),
              Text(
                _error!,
                style: GoogleFonts.quicksand(
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                  color: const Color(0xFFEF4444),
                ),
              ),
            ],
            const SizedBox(height: 20),
            SizedBox(
              width: double.infinity,
              child: FilledButton(
                style: FilledButton.styleFrom(
                  backgroundColor: const Color(0xFF7C3AED),
                  padding: const EdgeInsets.symmetric(vertical: 15),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                onPressed: _confirm,
                child: Text(
                  isContribution ? 'Abonar' : 'Retirar',
                  style: GoogleFonts.quicksand(
                    fontWeight: FontWeight.bold,
                    fontSize: 14,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
