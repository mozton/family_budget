import 'package:family_budget/features/auth/presentation/bloc/auth_bloc.dart';
import 'package:family_budget/features/auth/presentation/bloc/auth_event.dart';
import 'package:family_budget/features/auth/presentation/bloc/auth_state.dart';
import 'package:family_budget/features/auth/presentation/widgets/auth_primary_button.dart';
import 'package:family_budget/features/auth/presentation/widgets/auth_scaffold.dart';
import 'package:family_budget/features/auth/presentation/widgets/auth_text_field.dart';
import 'package:flutter/material.dart' hide Text;
import 'package:family_budget/core/l10n/app_text.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:google_fonts/google_fonts.dart';

class ForgotPasswordScreen extends StatefulWidget {
  const ForgotPasswordScreen({super.key});

  @override
  State<ForgotPasswordScreen> createState() => _ForgotPasswordScreenState();
}

class _ForgotPasswordScreenState extends State<ForgotPasswordScreen> {
  final _emailController = TextEditingController();
  String? _localError;

  @override
  void dispose() {
    _emailController.dispose();
    super.dispose();
  }

  void _submit() {
    final email = _emailController.text.trim();
    if (email.isEmpty || !email.contains('@')) {
      setState(() => _localError = 'Escribe un correo electrónico válido.');
      return;
    }

    setState(() => _localError = null);
    context.read<AuthBloc>().add(AuthErrorCleared());
    context.read<AuthBloc>().add(AuthPasswordResetRequested(email));
  }

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<AuthBloc, AuthState>(
      builder: (context, state) {
        final error = _localError ?? state.errorMessage;

        return AuthScaffold(
          title: 'Recuperar acceso',
          subtitle: 'Te enviaremos un enlace para restablecer tu contraseña.',
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              AuthTextField(
                label: 'Correo electrónico',
                hint: 'tu@correo.com',
                controller: _emailController,
                keyboardType: TextInputType.emailAddress,
                textInputAction: TextInputAction.done,
                onSubmitted: (_) => _submit(),
                autofillHints: const [AutofillHints.email],
              ),
              if (state.infoMessage != null) ...[
                const SizedBox(height: 14),
                AuthInfoBanner(message: state.infoMessage!),
              ],
              if (error != null) ...[
                const SizedBox(height: 14),
                AuthErrorBanner(message: error),
              ],
              const SizedBox(height: 18),
              AuthPrimaryButton(
                label: 'Enviar enlace',
                isLoading: state.isSubmitting,
                onPressed: _submit,
              ),
            ],
          ),
          footer: TextButton(
            onPressed: state.isSubmitting
                ? null
                : () => Navigator.of(context).pop(),
            child: Text(
              'Volver al inicio de sesión',
              style: GoogleFonts.quicksand(
                fontSize: 11,
                fontWeight: FontWeight.bold,
                color: const Color(0xFF9333EA),
              ),
            ),
          ),
        );
      },
    );
  }
}
