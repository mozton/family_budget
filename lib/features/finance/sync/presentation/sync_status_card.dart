import 'package:family_budget/features/finance/sync/data/sync_engine.dart';
import 'package:flutter/material.dart' hide Text;
import 'package:family_budget/core/l10n/app_text.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:google_fonts/google_fonts.dart';

/// Estado visible de la cola de sincronización.
///
/// Muestra si hay cambios locales esperando publicarse y permite forzar un
/// envío sin esperar al reintento automático.
class SyncStatusCard extends StatelessWidget {
  final SyncEngine engine;

  const SyncStatusCard({super.key, required this.engine});

  /// Motor del vault activo, o `null` si la pantalla se renderiza fuera del
  /// ámbito financiero (por ejemplo en una prueba aislada).
  static SyncEngine? maybeEngineOf(BuildContext context) {
    try {
      return context.read<SyncEngine>();
    } on ProviderNotFoundException {
      return null;
    }
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<int>(
      stream: engine.watchPendingCount(),
      initialData: engine.pendingCount,
      builder: (context, snapshot) {
        final pending = snapshot.data ?? 0;
        final isSynced = pending == 0;
        return Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          decoration: BoxDecoration(
            color: isSynced ? Colors.green[50] : Colors.amber[50],
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: isSynced ? Colors.green[100]! : Colors.amber[200]!,
            ),
          ),
          child: Row(
            children: [
              Icon(
                isSynced ? TablerIcons.cloud_check : TablerIcons.cloud_upload,
                size: 22,
                color: isSynced ? Colors.green[600] : Colors.amber[800],
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  isSynced
                      ? 'Todo sincronizado'
                      : pending == 1
                      ? '1 cambio pendiente de subir'
                      : '$pending cambios pendientes de subir',
                  style: GoogleFonts.quicksand(
                    fontWeight: FontWeight.bold,
                    fontSize: 13,
                    color: isSynced ? Colors.green[800] : Colors.amber[900],
                  ),
                ),
              ),
              if (!isSynced)
                TextButton(
                  onPressed: () => engine.drain(),
                  style: TextButton.styleFrom(
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                    minimumSize: const Size(0, 32),
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  ),
                  child: Text(
                    'Reintentar',
                    style: GoogleFonts.quicksand(
                      fontWeight: FontWeight.bold,
                      fontSize: 12,
                      color: Colors.amber[900],
                    ),
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}
