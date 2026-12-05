import 'dart:async';

import 'package:family_budget/features/finance/sync/data/sync_engine.dart';
import 'package:flutter/widgets.dart';

/// Da vida al motor de sincronización mientras el vault está montado.
///
/// El motor no se crea aquí (lo arma `FinanceProviders` con los repositorios
/// del vault) pero sí se arranca y se libera con el widget, para que no queden
/// temporizadores vivos al cambiar de bóveda o cerrar sesión.
class FinanceSyncLifecycle extends StatefulWidget {
  final SyncEngine engine;
  final Widget child;

  const FinanceSyncLifecycle({
    super.key,
    required this.engine,
    required this.child,
  });

  @override
  State<FinanceSyncLifecycle> createState() => _FinanceSyncLifecycleState();
}

class _FinanceSyncLifecycleState extends State<FinanceSyncLifecycle> {
  @override
  void initState() {
    super.initState();
    widget.engine.start();
  }

  @override
  void didUpdateWidget(covariant FinanceSyncLifecycle oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.engine != widget.engine) {
      unawaited(oldWidget.engine.dispose());
      widget.engine.start();
    }
  }

  @override
  void dispose() {
    unawaited(widget.engine.dispose());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
