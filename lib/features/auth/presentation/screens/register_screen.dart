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

class RegisterScreen extends StatefulWidget {
  const RegisterScreen({super.key});

  @override
  State<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends State<RegisterScreen> {
  final _nameController = TextEditingController();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _confirmController = TextEditingController();
  String? _localError;

  @override
  void dispose() {
    _nameController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    _confirmController.dispose();
    super.dispose();
  }

  void _submit() {
    final name = _nameController.text.trim();
    final email = _emailController.text.trim();
    final password = _passwordController.text;
    final confirm = _confirmController.text;

    if (name.isEmpty) {
      setState(() => _localError = 'Escribe tu nombre.');
      return;
    }
    if (email.isEmpty || !email.contains('@')) {
      setState(() => _localError = 'Escribe un correo electrónico válido.');
      return;
    }
    if (password.length < 6) {
      setState(
        () => _localError = 'La contraseña debe tener al menos 6 caracteres.',
      );
      return;
    }
    if (password != confirm) {
      setState(() => _localError = 'Las contraseñas no coinciden.');
      return;
    }

    setState(() => _localError = null);
    context.read<AuthBloc>().add(AuthErrorCleared());
    context.read<AuthBloc>().add(
      AuthRegisterRequested(name: name, email: email, password: password),
    );
  }

  @override
  Widget build(BuildContext context) {
    return BlocConsumer<AuthBloc, AuthState>(
      listenWhen: (previous, current) =>
          previous.status != current.status ||
          previous.errorMessage != current.errorMessage,
      listener: (context, state) {
        if (state.isAuthenticated) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (context.mounted) {
              Navigator.of(context).popUntil((route) => route.isFirst);
            }
          });
        }
      },
      builder: (context, state) {
        final error = _localError ?? state.errorMessage;

        return AuthScaffold(
          title: 'Crea tu cuenta',
          subtitle:
              'Después podrás crear la bóveda familiar e invitar a tu pareja.',
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              AuthTextField(
                label: 'Tu nombre',
                hint: 'Ej. Zamir',
                controller: _nameController,
                textInputAction: TextInputAction.next,
                autofillHints: const [AutofillHints.name],
              ),
              const SizedBox(height: 14),
              AuthTextField(
                label: 'Correo electrónico',
                hint: 'tu@correo.com',
                controller: _emailController,
                keyboardType: TextInputType.emailAddress,
                textInputAction: TextInputAction.next,
                autofillHints: const [AutofillHints.email],
              ),
              const SizedBox(height: 14),
              AuthTextField(
                label: 'Contraseña',
                hint: 'Mínimo 6 caracteres',
                controller: _passwordController,
                obscureText: true,
                textInputAction: TextInputAction.next,
                autofillHints: const [AutofillHints.newPassword],
              ),
              const SizedBox(height: 14),
              AuthTextField(
                label: 'Confirmar contraseña',
                hint: 'Repite la contraseña',
                controller: _confirmController,
                obscureText: true,
                textInputAction: TextInputAction.done,
                onSubmitted: (_) => _submit(),
              ),
              if (error != null) ...[
                const SizedBox(height: 14),
                AuthErrorBanner(message: error),
              ],
              const SizedBox(height: 18),
              AuthPrimaryButton(
                label: 'Crear cuenta',
                isLoading: state.isSubmitting,
                onPressed: _submit,
              ),
              const SizedBox(height: 10),
              Text(
                'Al crear la cuenta enviaremos un correo de verificación.',
                textAlign: TextAlign.center,
                style: GoogleFonts.quicksand(
                  fontSize: 9,
                  fontWeight: FontWeight.w600,
                  color: Colors.grey[400],
                ),
              ),
            ],
          ),
          footer: TextButton(
            onPressed: state.isSubmitting
                ? null
                : () => Navigator.of(context).pop(),
            child: Text(
              '¿Ya tienes cuenta? Inicia sesión',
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
