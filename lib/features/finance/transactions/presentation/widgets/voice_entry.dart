import 'package:family_budget/features/finance/accounts/presentation/bloc/account_bloc.dart';
import 'package:family_budget/features/finance/categories/domain/entities/category_entity.dart';
import 'package:family_budget/features/finance/categories/presentation/bloc/category_bloc.dart';
import 'package:family_budget/features/finance/transactions/domain/entities/transaction_entity.dart';
import 'package:family_budget/features/finance/transactions/domain/voice/voice_parser.dart';
import 'package:family_budget/features/finance/transactions/presentation/bloc/transaction_bloc.dart';
import 'package:family_budget/features/finance/transactions/presentation/bloc/transaction_event.dart';
import 'package:flutter/material.dart' hide Text;
import 'package:family_budget/core/l10n/app_text.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:speech_to_text/speech_recognition_error.dart';
import 'package:speech_to_text/speech_recognition_result.dart';
import 'package:speech_to_text/speech_to_text.dart';

/// Decisión que el usuario toma en la hoja de confirmación de la voz.
enum VoiceDecision { save, edit, cancel }

const _purple = Color(0xFF9333EA);

/// Botón «Dictar»: escucha, interpreta la frase y entrega el comando ya
/// parseado. La pantalla decide si prellena el formulario y si guarda.
class VoiceEntryButton extends StatefulWidget {
  /// Qué pestaña lo muestra: sirve solo para el ejemplo de la hoja.
  final VoiceKind expectedKind;
  final ValueChanged<VoiceParsedCommand> onParsed;

  const VoiceEntryButton({
    super.key,
    required this.expectedKind,
    required this.onParsed,
  });

  @override
  State<VoiceEntryButton> createState() => _VoiceEntryButtonState();
}

class _VoiceEntryButtonState extends State<VoiceEntryButton> {
  bool _busy = false;

  Future<void> _start() async {
    FocusScope.of(context).unfocus();
    setState(() => _busy = true);
    try {
      final transcript = await showVoiceListeningSheet(
        context,
        expectedKind: widget.expectedKind,
      );
      if (!mounted) return;
      if (transcript == null || transcript.trim().isEmpty) return;

      final accounts = context.read<AccountBloc>().state.accounts;
      final categories = context.read<CategoryBloc>().state.categories;
      final parsed = const VoiceParser().parse(
        transcript,
        expenseCategories: [
          for (final category in categories)
            if (category.type == CategoryType.expense) category.name,
        ],
        incomeCategories: [
          for (final category in categories)
            if (category.type == CategoryType.income) category.name,
        ],
        accounts: [for (final account in accounts) account.name],
      );
      widget.onParsed(parsed);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.end,
      children: [
        TextButton.icon(
          onPressed: _busy ? null : _start,
          icon: _busy
              ? const SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Icon(
                  TablerIcons.microphone,
                  size: 18,
                  color: _purple,
                ),
          label: Text(
            'Dictar',
            style: GoogleFonts.quicksand(
              fontWeight: FontWeight.bold,
              color: _purple,
            ),
          ),
        ),
      ],
    );
  }
}

// ── Hoja de escucha ────────────────────────────────────────────────────────

Future<String?> showVoiceListeningSheet(
  BuildContext context, {
  required VoiceKind expectedKind,
}) {
  return showModalBottomSheet<String>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (_) => _VoiceListeningSheet(expectedKind: expectedKind),
  );
}

class _VoiceListeningSheet extends StatefulWidget {
  final VoiceKind expectedKind;

  const _VoiceListeningSheet({required this.expectedKind});

  @override
  State<_VoiceListeningSheet> createState() => _VoiceListeningSheetState();
}

class _VoiceListeningSheetState extends State<_VoiceListeningSheet> {
  final SpeechToText _speech = SpeechToText();
  bool _listening = false;
  bool _initializing = true;
  String _text = '';
  String? _error;
  bool _finished = false;

  String get _example => switch (widget.expectedKind) {
    VoiceKind.expense =>
      '«Gasté 50 dólares en comida en Lafise»',
    VoiceKind.income =>
      '«Me pagaron dos mil pesos de salario en Banco»',
    VoiceKind.transfer =>
      '«Transferí 100 de Banco a Efectivo»',
  };

  @override
  void initState() {
    super.initState();
    _start();
  }

  @override
  void dispose() {
    try {
      _speech.cancel();
    } catch (_) {
      // Si aún no estaba escuchando, no hay nada que cancelar.
    }
    super.dispose();
  }

  Future<void> _start() async {
    setState(() {
      _initializing = true;
      _error = null;
      _text = '';
      _finished = false;
    });
    bool available = false;
    try {
      available = await _speech.initialize(
        onError: _onError,
        onStatus: _onStatus,
      );
    } catch (_) {
      available = false;
    }
    if (!mounted) return;
    if (!available) {
      setState(() {
        _initializing = false;
        _error = 'El reconocimiento de voz no está disponible en este '
            'dispositivo. Revisa el permiso de micrófono y de voz.';
      });
      return;
    }

    final locale = await _pickLocale();
    if (!mounted) return;
    setState(() {
      _initializing = false;
      _listening = true;
    });
    try {
      await _speech.listen(
        onResult: _onResult,
        listenOptions: SpeechListenOptions(
          localeId: locale,
          listenFor: const Duration(seconds: 45),
          pauseFor: const Duration(seconds: 3),
          partialResults: true,
          cancelOnError: true,
        ),
      );
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _listening = false;
        _error = 'No pude usar el micrófono. Revisa los permisos de voz.';
      });
    }
  }

  /// Spanish locales the OS actually has. `es_DO` no suele existir; se usan
  /// es_ES / es_US y, si hay, el primero en español.
  Future<String?> _pickLocale() async {
    try {
      final locales = await _speech.locales();
      const preferred = [
        'es_DO',
        'es_ES',
        'es_US',
        'es_MX',
        'es_419',
        'es_CO',
        'es_AR',
      ];
      for (final code in preferred) {
        for (final locale in locales) {
          if (locale.localeId == code) return code;
        }
      }
      for (final locale in locales) {
        if (locale.localeId.toLowerCase().startsWith('es')) {
          return locale.localeId;
        }
      }
    } catch (_) {
      // Sin lista de idiomas: deja que el sistema elija.
    }
    return null;
  }

  void _onResult(SpeechRecognitionResult result) {
    if (!mounted) return;
    setState(() => _text = result.recognizedWords);
    if (result.finalResult && !_finished) {
      _finish();
    }
  }

  void _onStatus(String status) {
    if (!mounted) return;
    if (status == 'notListening' || status == 'done') {
      setState(() => _listening = false);
    }
  }

  void _onError(SpeechRecognitionError error) {
    if (!mounted) return;
    if (error.errorMsg == 'error_speech_timeout' && _text.trim().isNotEmpty) {
      _finish();
      return;
    }
    setState(() {
      _listening = false;
      if (error.errorMsg == 'error_no_match') {
        _error = 'No te entendí. Intenta de nuevo.';
      } else if (error.errorMsg.contains('permission')) {
        _error = 'Falta permiso para el micrófono o el reconocimiento de voz.';
      } else {
        _error = 'No pude escuchar (${error.errorMsg}).';
      }
    });
  }

  Future<void> _finish() async {
    if (_finished) return;
    _finished = true;
    try {
      await _speech.stop();
    } catch (_) {
      // Ignorar: igualmente cerramos.
    }
    if (!mounted) return;
    final text = _text.trim();
    if (text.isEmpty) {
      setState(() {
        _listening = false;
        _error = 'No escuché nada. Intenta de nuevo.';
      });
      _finished = false;
      return;
    }
    Navigator.of(context).pop(text);
  }

  Future<void> _cancel() async {
    _finished = true;
    try {
      await _speech.cancel();
    } catch (_) {
      // Ignorar.
    }
    if (mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final hasText = _text.trim().isNotEmpty;

    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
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
            Row(
              children: [
                Icon(
                  _listening ? TablerIcons.microphone : TablerIcons.microphone_off,
                  color: _purple,
                  size: 20,
                ),
                const SizedBox(width: 8),
                Text(
                  _initializing
                      ? 'Preparando micrófono…'
                      : _listening
                      ? 'Escuchando…'
                      : 'Dictado',
                  style: GoogleFonts.quicksand(
                    fontSize: 15,
                    fontWeight: FontWeight.bold,
                    color: const Color(0xFF1F2937),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Text(
              hasText ? _text : _example,
              style: GoogleFonts.quicksand(
                fontSize: hasText ? 16 : 13,
                fontWeight: hasText ? FontWeight.bold : FontWeight.w600,
                color: hasText ? const Color(0xFF1F2937) : Colors.grey[500],
                height: 1.35,
              ),
            ),
            if (_listening && !hasText) ...[
              const SizedBox(height: 10),
              Text(
                'Habla claro y espera unos segundos: se detiene solo.',
                style: GoogleFonts.quicksand(
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                  color: Colors.grey[400],
                ),
              ),
            ],
            if (_error != null) ...[
              const SizedBox(height: 10),
              Text(
                _error!,
                style: GoogleFonts.quicksand(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: const Color(0xFFEF4444),
                ),
              ),
            ],
            const SizedBox(height: 18),
            Row(
              children: [
                TextButton(
                  onPressed: _cancel,
                  child: Text(
                    'Cancelar',
                    style: GoogleFonts.quicksand(
                      fontWeight: FontWeight.bold,
                      color: Colors.grey[600],
                    ),
                  ),
                ),
                const Spacer(),
                if (_error != null && !_initializing)
                  TextButton(
                    onPressed: _start,
                    child: Text(
                      'Reintentar',
                      style: GoogleFonts.quicksand(
                        fontWeight: FontWeight.bold,
                        color: _purple,
                      ),
                    ),
                  ),
                if (_error == null)
                  FilledButton(
                    style: FilledButton.styleFrom(backgroundColor: _purple),
                    onPressed: _initializing ? null : _finish,
                    child: Text(
                      hasText ? 'Listo' : 'Detener',
                      style: GoogleFonts.quicksand(
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

// ── Hoja de confirmación ───────────────────────────────────────────────────

/// Resumen de lo que se va a guardar. `Guardar` ejecuta; `Editar` deja el
/// formulario prellenado; `Cancelar` no hace nada.
Future<VoiceDecision> showVoiceDecisionSheet(
  BuildContext context, {
  required String title,
  required List<String> lines,
  List<String> doubts = const [],
}) async {
  final decision = await showModalBottomSheet<VoiceDecision>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (sheetContext) {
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
              title,
              style: GoogleFonts.quicksand(
                fontSize: 16,
                fontWeight: FontWeight.bold,
                color: const Color(0xFF1F2937),
              ),
            ),
            const SizedBox(height: 4),
            Text(
              'Esto es lo que entendí de tu voz:',
              style: GoogleFonts.quicksand(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                color: Colors.grey[500],
              ),
            ),
            const SizedBox(height: 14),
            for (final line in lines)
              Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: Row(
                  children: [
                    const Icon(
                      TablerIcons.check,
                      size: 16,
                      color: Color(0xFF10B981),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        line,
                        style: GoogleFonts.quicksand(
                          fontSize: 13,
                          fontWeight: FontWeight.bold,
                          color: const Color(0xFF1F2937),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            if (doubts.isNotEmpty) ...[
              const SizedBox(height: 6),
              for (final doubt in doubts)
                Padding(
                  padding: const EdgeInsets.only(bottom: 4),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Icon(
                        TablerIcons.alert_triangle,
                        size: 15,
                        color: Color(0xFFF59E0B),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          doubt,
                          style: GoogleFonts.quicksand(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            color: Colors.grey[600],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
            ],
            const SizedBox(height: 16),
            SizedBox(
              width: double.infinity,
              child: FilledButton(
                style: FilledButton.styleFrom(
                  backgroundColor: _purple,
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                onPressed: () =>
                    Navigator.of(sheetContext).pop(VoiceDecision.save),
                child: Text(
                  'Guardar',
                  style: GoogleFonts.quicksand(fontWeight: FontWeight.bold),
                ),
              ),
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    style: OutlinedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    onPressed: () =>
                        Navigator.of(sheetContext).pop(VoiceDecision.edit),
                    child: Text(
                      'Editar',
                      style: GoogleFonts.quicksand(fontWeight: FontWeight.bold),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: TextButton(
                    style: TextButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 12),
                    ),
                    onPressed: () =>
                        Navigator.of(sheetContext).pop(VoiceDecision.cancel),
                    child: Text(
                      'Cancelar',
                      style: GoogleFonts.quicksand(
                        fontWeight: FontWeight.bold,
                        color: Colors.grey[600],
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      );
    },
  );
  return decision ?? VoiceDecision.cancel;
}

// ── Deshacer y anti-duplicado ──────────────────────────────────────────────

/// Muestra «guardado» con la acción de deshacer: borra el movimiento recién
/// creado y revierte saldos, categoría y metas (es el borrado de siempre).
void showVoiceSavedSnack(
  BuildContext context, {
  required String label,
  required String remoteId,
}) {
  final bloc = context.read<TransactionBloc>();
  final messenger = ScaffoldMessenger.of(context);
  messenger.hideCurrentSnackBar();
  messenger.showSnackBar(
    SnackBar(
      content: Text('$label.'),
      duration: const Duration(seconds: 7),
      action: SnackBarAction(
        label: 'DESHACER',
        onPressed: () {
          TransactionEntity? target;
          for (final transaction in bloc.state.transactions) {
            if (transaction.remoteId == remoteId) {
              target = transaction;
              break;
            }
          }
          if (target != null) {
            bloc.add(DeleteTransactionEvent(target));
          }
        },
      ),
    ),
  );
}

/// Evita guardar dos veces la misma orden de voz seguida (por ejemplo si el
/// sistema entrega el resultado final dos veces).
class VoiceDedupe {
  static String? _lastSignature;
  static DateTime? _lastAt;

  static String signatureOf(VoiceParsedCommand command) => [
    command.kind,
    command.amount,
    command.currency,
    command.accountName,
    command.toAccountName,
    command.categoryName,
    command.note,
  ].join('|');

  static bool isDuplicate(VoiceParsedCommand command) {
    final signature = signatureOf(command);
    final now = DateTime.now();
    final last = _lastAt;
    if (_lastSignature == signature &&
        last != null &&
        now.difference(last) < const Duration(seconds: 10)) {
      return true;
    }
    _lastSignature = signature;
    _lastAt = now;
    return false;
  }
}
