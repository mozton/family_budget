import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:family_budget/features/finance/accounts/presentation/bloc/account_bloc.dart';
import 'package:family_budget/features/finance/accounts/presentation/bloc/account_event.dart';
import 'package:family_budget/features/finance/categories/presentation/bloc/category_bloc.dart';
import 'package:family_budget/features/finance/categories/presentation/bloc/category_event.dart';
import 'package:family_budget/features/finance/goals/presentation/bloc/goal_bloc.dart';
import 'package:family_budget/features/finance/goals/presentation/bloc/goal_event.dart';
import 'package:family_budget/features/finance/sync/data/sync_engine.dart';
import 'package:family_budget/features/finance/transactions/presentation/bloc/transaction_bloc.dart';
import 'package:family_budget/features/finance/transactions/presentation/bloc/transaction_event.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

/// Escucha los cambios de Firestore mientras la app está abierta y pide a los
/// BLoC que recarguen desde la caché local.
///
/// La recarga vuelve a descargar y reconciliar los snapshots, así que un
/// borrado hecho en otro dispositivo se refleja aquí (y no solo los cambios).
class FinanceRealtimeSync extends StatefulWidget {
  final FirebaseFirestore firestore;
  final String vaultId;
  final String userId;
  final SyncEngine syncEngine;
  final Widget child;

  const FinanceRealtimeSync({
    super.key,
    required this.firestore,
    required this.vaultId,
    required this.userId,
    required this.syncEngine,
    required this.child,
  });

  @override
  State<FinanceRealtimeSync> createState() => _FinanceRealtimeSyncState();
}

class _FinanceRealtimeSyncState extends State<FinanceRealtimeSync> {
  final List<StreamSubscription<QuerySnapshot<Map<String, dynamic>>>>
  _subscriptions = [];
  Timer? _accountsTimer;
  Timer? _categoriesTimer;
  Timer? _transactionsTimer;
  Timer? _goalsTimer;

  @override
  void initState() {
    super.initState();
    _subscribe();
  }

  @override
  void didUpdateWidget(covariant FinanceRealtimeSync oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.vaultId != widget.vaultId ||
        oldWidget.userId != widget.userId ||
        oldWidget.firestore != widget.firestore) {
      _cancelSubscriptions();
      _subscribe();
    }
  }

  @override
  void dispose() {
    _cancelSubscriptions();
    _accountsTimer?.cancel();
    _categoriesTimer?.cancel();
    _transactionsTimer?.cancel();
    _goalsTimer?.cancel();
    super.dispose();
  }

  void _subscribe() {
    final vault = widget.firestore.collection('vaults').doc(widget.vaultId);

    // Cuentas y categorías también tienen privadas: mismas dos consultas
    // (compartidas + propias) que los movimientos y las metas.
    final accounts = vault.collection('accounts');
    _subscriptions.add(
      accounts
          .where('isPrivate', isEqualTo: false)
          .snapshots()
          .listen(
            (_) => _scheduleAccountsReload(),
            onError: (Object error) {
              debugPrint('Error escuchando cuentas compartidas: $error');
            },
          ),
    );
    if (widget.userId.isNotEmpty) {
      _subscriptions.add(
        accounts
            .where('ownerId', isEqualTo: widget.userId)
            .snapshots()
            .listen(
              (_) => _scheduleAccountsReload(),
              onError: (Object error) {
                debugPrint('Error escuchando cuentas propias: $error');
              },
            ),
      );
    }

    final categories = vault.collection('categories');
    _subscriptions.add(
      categories
          .where('isPrivate', isEqualTo: false)
          .snapshots()
          .listen(
            (_) => _scheduleCategoriesReload(),
            onError: (Object error) {
              debugPrint('Error escuchando categorías compartidas: $error');
            },
          ),
    );
    if (widget.userId.isNotEmpty) {
      _subscriptions.add(
        categories
            .where('ownerId', isEqualTo: widget.userId)
            .snapshots()
            .listen(
              (_) => _scheduleCategoriesReload(),
              onError: (Object error) {
                debugPrint('Error escuchando categorías propias: $error');
              },
            ),
      );
    }

    // Las reglas solo dejan leer lo compartido y lo privado del propio usuario,
    // así que se usan las mismas dos consultas que la descarga. Una consulta
    // sin filtros no puede demostrarle a Firestore que es segura.
    final transactions = vault.collection('transactions');
    _subscriptions.add(
      transactions
          .where('isPrivate', isEqualTo: false)
          .snapshots()
          .listen(
            (_) => _scheduleTransactionsReload(),
            onError: (Object error) {
              debugPrint(
                'Error escuchando transacciones compartidas en tiempo real: '
                '$error',
              );
            },
          ),
    );
    if (widget.userId.isNotEmpty) {
      _subscriptions.add(
        transactions
            .where('ownerId', isEqualTo: widget.userId)
            .snapshots()
            .listen(
              (_) => _scheduleTransactionsReload(),
              onError: (Object error) {
                debugPrint(
                  'Error escuchando transacciones propias en tiempo real: '
                  '$error',
                );
              },
            ),
      );
    }
    // Metas: mismas dos consultas que los movimientos (compartidas + propias)
    // porque una consulta sin filtros no puede demostrarle a Firestore que es
    // segura cuando hay metas privadas.
    final goals = vault.collection('goals');
    _subscriptions.add(
      goals
          .where('isPrivate', isEqualTo: false)
          .snapshots()
          .listen(
            (_) => _scheduleGoalsReload(),
            onError: (Object error) {
              debugPrint('Error escuchando metas compartidas: $error');
            },
          ),
    );
    if (widget.userId.isNotEmpty) {
      _subscriptions.add(
        goals
            .where('ownerId', isEqualTo: widget.userId)
            .snapshots()
            .listen(
              (_) => _scheduleGoalsReload(),
              onError: (Object error) {
                debugPrint('Error escuchando metas propias: $error');
              },
            ),
      );
    }
  }

  void _cancelSubscriptions() {
    for (final subscription in _subscriptions) {
      subscription.cancel();
    }
    _subscriptions.clear();
  }

  void _scheduleAccountsReload() {
    _accountsTimer?.cancel();
    _accountsTimer = Timer(const Duration(milliseconds: 250), () {
      if (mounted) {
        context.read<AccountBloc>().add(LoadAccountsEvent());
      }
    });
  }

  void _scheduleCategoriesReload() {
    _categoriesTimer?.cancel();
    _categoriesTimer = Timer(const Duration(milliseconds: 250), () {
      if (mounted) {
        context.read<CategoryBloc>().add(LoadCategoriesEvent());
      }
    });
  }

  void _scheduleGoalsReload() {
    _goalsTimer?.cancel();
    _goalsTimer = Timer(const Duration(milliseconds: 250), () {
      if (mounted) {
        context.read<GoalBloc>().add(const LoadGoalsEvent(silent: true));
      }
    });
  }

  void _scheduleTransactionsReload() {
    _transactionsTimer?.cancel();
    _transactionsTimer = Timer(const Duration(milliseconds: 250), () {
      if (!mounted) {
        return;
      }
      // Un cambio remoto puede haber sido rechazado por las reglas: reintentar
      // lo pendiente deja la cola en un estado consistente.
      widget.syncEngine.requestSync();
      context.read<TransactionBloc>().add(const LoadTransactionsEvent());
    });
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
