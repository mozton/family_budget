import 'package:family_budget/features/profile/domain/repositories/account_deletion_repository.dart';
import 'package:family_budget/features/profile/domain/usecases/delete_account.dart';
import 'package:family_budget/features/profile/presentation/bloc/delete_account_bloc.dart';
import 'package:family_budget/features/profile/presentation/bloc/delete_account_event.dart';
import 'package:family_budget/features/profile/presentation/bloc/delete_account_state.dart';
import 'package:flutter/material.dart' hide Text;
import 'package:family_budget/core/l10n/l10n.dart';
import 'package:family_budget/core/l10n/app_text.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:google_fonts/google_fonts.dart';

/// Diálogo de borrado definitivo de la cuenta (guía 5.1.1(v) de Apple).
///
/// Pide la contraseña porque es la única prueba de identidad disponible: sin
/// ella, un teléfono desbloqueado bastaría para destruir la cuenta.
class DeleteAccountDialog extends StatefulWidget {
  const DeleteAccountDialog({super.key});

  /// Abre el diálogo con su propio BLoC, tomando el repositorio del árbol.
  static Future<void> show(BuildContext context) {
    return showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) => BlocProvider<DeleteAccountBloc>(
        create: (_) => DeleteAccountBloc(
          DeleteAccount(dialogContext.read<AccountDeletionRepository>()),
        ),
        child: const DeleteAccountDialog(),
      ),
    );
  }

  @override
  State<DeleteAccountDialog> createState() => _DeleteAccountDialogState();
}

class _DeleteAccountDialogState extends State<DeleteAccountDialog> {
  final _passwordController = TextEditingController();
  bool _obscure = true;

  /// Evita dos `pop` si el estado se emite más de una vez.
  bool _closing = false;

  @override
  void dispose() {
    _passwordController.dispose();
    super.dispose();
  }

  void _submit() {
    final password = _passwordController.text;
    if (password.isEmpty) {
      return;
    }
    context.read<DeleteAccountBloc>().add(
      DeleteAccountRequested(password: password),
    );
  }

  @override
  Widget build(BuildContext context) {
    return BlocConsumer<DeleteAccountBloc, DeleteAccountState>(
      listenWhen: (previous, current) =>
          previous.completed != current.completed,
      listener: (context, state) {
        if (!state.completed || _closing) {
          return;
        }
        _closing = true;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Tu cuenta y tus datos se eliminaron.'),
            backgroundColor: Color(0xFF10B981),
          ),
        );
        Navigator.of(context).pop();
      },
      builder: (context, state) {
        final isSubmitting = state.isSubmitting;
        // Sin recortar: una contraseña puede empezar o terminar en espacio.
        final canSubmit =
            !isSubmitting && _passwordController.text.isNotEmpty;

        return AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(24),
          ),
          title: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: const Color(0xFFFEE2E2),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Icon(
                  TablerIcons.trash,
                  size: 20,
                  color: Color(0xFFDC2626),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  'Eliminar mi cuenta',
                  style: GoogleFonts.quicksand(
                    fontWeight: FontWeight.bold,
                    fontSize: 18,
                  ),
                ),
              ),
            ],
          ),
          content: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  'Esta acción es permanente y no se puede deshacer. '
                  'Se borrarán tu cuenta de acceso, tu perfil y los datos '
                  'guardados en este teléfono.',
                  style: GoogleFonts.quicksand(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: const Color(0xFF4B5563),
                    height: 1.4,
                  ),
                ),
                const SizedBox(height: 12),
                _bullet('Los movimientos que solo tú podías ver.'),
                _bullet(
                  'Tu código de invitación, si creaste la bóveda.',
                ),
                _bullet(
                  'Si compartes la bóveda, los datos del hogar se conservan y '
                  'la bóveda pasa a otro miembro.',
                ),
                _bullet(
                  'Si eras el único miembro, la bóveda y todo su contenido se '
                  'eliminan.',
                ),
                const SizedBox(height: 16),
                TextField(
                  controller: _passwordController,
                  obscureText: _obscure,
                  autocorrect: false,
                  enableSuggestions: false,
                  keyboardType: TextInputType.visiblePassword,
                  textInputAction: TextInputAction.done,
                  enabled: !isSubmitting,
                  onChanged: (_) => setState(() {}),
                  onSubmitted: (_) => _submit(),
                  decoration: InputDecoration(
                    labelText: L10n.t('Tu contraseña'),
                    hintText: L10n.t('Para confirmar quién eres'),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                    suffixIcon: IconButton(
                      tooltip: _obscure ? 'Mostrar' : 'Ocultar',
                      icon: Icon(
                        _obscure ? Icons.visibility_off : Icons.visibility,
                        size: 20,
                      ),
                      onPressed: () => setState(() => _obscure = !_obscure),
                    ),
                  ),
                  style: GoogleFonts.quicksand(
                    fontWeight: FontWeight.w600,
                  ),
                ),
                if (state.errorMessage != null) ...[
                  const SizedBox(height: 12),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Icon(
                        TablerIcons.alert_triangle,
                        size: 16,
                        color: Color(0xFFDC2626),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          state.errorMessage!,
                          style: GoogleFonts.quicksand(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: const Color(0xFFDC2626),
                            height: 1.35,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: isSubmitting ? null : () => Navigator.of(context).pop(),
              child: const Text('Cancelar'),
            ),
            FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: const Color(0xFFEF4444),
              ),
              onPressed: canSubmit ? _submit : null,
              child: isSubmitting
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : const Text('Eliminar cuenta'),
            ),
          ],
        );
      },
    );
  }

  Widget _bullet(String text) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Padding(
            padding: EdgeInsets.only(top: 5),
            child: Icon(
              Icons.circle,
              size: 4,
              color: Color(0xFF9CA3AF),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              text,
              style: GoogleFonts.quicksand(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                color: const Color(0xFF6B7280),
                height: 1.35,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
