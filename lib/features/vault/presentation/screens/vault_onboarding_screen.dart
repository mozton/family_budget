import 'package:family_budget/features/auth/presentation/bloc/auth_bloc.dart';
import 'package:family_budget/features/auth/presentation/bloc/auth_event.dart';
import 'package:family_budget/features/auth/presentation/widgets/auth_primary_button.dart';
import 'package:family_budget/features/auth/presentation/widgets/auth_scaffold.dart';
import 'package:family_budget/features/auth/presentation/widgets/auth_text_field.dart';
import 'package:family_budget/features/vault/presentation/bloc/vault_bloc.dart';
import 'package:family_budget/features/vault/presentation/bloc/vault_event.dart';
import 'package:family_budget/features/vault/presentation/bloc/vault_state.dart';
import 'package:flutter/material.dart' hide Text;
import 'package:family_budget/core/l10n/app_text.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:google_fonts/google_fonts.dart';

class VaultOnboardingScreen extends StatefulWidget {
  const VaultOnboardingScreen({super.key});

  @override
  State<VaultOnboardingScreen> createState() => _VaultOnboardingScreenState();
}

class _VaultOnboardingScreenState extends State<VaultOnboardingScreen> {
  final _nameController = TextEditingController();
  final _codeController = TextEditingController();
  String? _localError;

  @override
  void dispose() {
    _nameController.dispose();
    _codeController.dispose();
    super.dispose();
  }

  void _createVault() {
    final name = _nameController.text.trim();
    if (name.isEmpty) {
      setState(() => _localError = 'Escribe un nombre para tu bóveda.');
      return;
    }

    setState(() => _localError = null);
    context.read<VaultBloc>().add(VaultErrorCleared());
    context.read<VaultBloc>().add(VaultCreateRequested(name));
  }

  void _joinVault() {
    final code = _codeController.text.trim();
    if (code.length < 4) {
      setState(() => _localError = 'Escribe el código que te compartieron.');
      return;
    }

    setState(() => _localError = null);
    context.read<VaultBloc>().add(VaultErrorCleared());
    context.read<VaultBloc>().add(VaultJoinRequested(code));
  }

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<VaultBloc, VaultState>(
      builder: (context, state) {
        final error = _localError ?? state.errorMessage;

        return AuthScaffold(
          title: 'Tu bóveda familiar',
          subtitle:
              'Crea una bóveda nueva o únete con el código que te compartió tu pareja.',
          footer: TextButton(
            onPressed: state.isSubmitting
                ? null
                : () {
                    context.read<AuthBloc>().add(const AuthSignOutRequested());
                  },
            child: Text(
              'Cerrar sesión',
              style: GoogleFonts.quicksand(
                fontSize: 11,
                fontWeight: FontWeight.bold,
                color: Colors.grey[500],
              ),
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'CREAR UNA BÓVEDA',
                style: GoogleFonts.quicksand(
                  fontSize: 9,
                  fontWeight: FontWeight.bold,
                  color: const Color(0xFF9333EA),
                  letterSpacing: 1.4,
                ),
              ),
              const SizedBox(height: 10),
              AuthTextField(
                label: 'Nombre de la bóveda',
                hint: 'Ej. Nuestra casa',
                controller: _nameController,
                textInputAction: TextInputAction.next,
              ),
              const SizedBox(height: 12),
              AuthPrimaryButton(
                label: 'Crear bóveda',
                isLoading: state.isSubmitting,
                onPressed: _createVault,
              ),
              const SizedBox(height: 22),
              Row(
                children: [
                  const Expanded(child: Divider(color: Color(0xFFF0F1F5))),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    child: Text(
                      'o',
                      style: GoogleFonts.quicksand(
                        fontSize: 11,
                        fontWeight: FontWeight.bold,
                        color: Colors.grey[400],
                      ),
                    ),
                  ),
                  const Expanded(child: Divider(color: Color(0xFFF0F1F5))),
                ],
              ),
              const SizedBox(height: 18),
              Text(
                'UNIRME CON CÓDIGO',
                style: GoogleFonts.quicksand(
                  fontSize: 9,
                  fontWeight: FontWeight.bold,
                  color: const Color(0xFF9333EA),
                  letterSpacing: 1.4,
                ),
              ),
              const SizedBox(height: 10),
              AuthTextField(
                label: 'Código de invitación',
                hint: 'Ej. ABC12345',
                controller: _codeController,
                textInputAction: TextInputAction.done,
                onSubmitted: (_) => _joinVault(),
              ),
              const SizedBox(height: 12),
              AuthPrimaryButton(
                label: 'Unirme a la bóveda',
                isLoading: state.isSubmitting,
                onPressed: _joinVault,
              ),
              if (error != null) ...[
                const SizedBox(height: 14),
                AuthErrorBanner(message: error),
              ],
              const SizedBox(height: 12),
              Text(
                'Comparte el código con tu pareja para que vean las mismas cuentas y categorías.',
                textAlign: TextAlign.center,
                style: GoogleFonts.quicksand(
                  fontSize: 9,
                  fontWeight: FontWeight.w600,
                  color: Colors.grey[400],
                  height: 1.35,
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
