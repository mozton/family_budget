import 'package:family_budget/features/auth/presentation/bloc/auth_bloc.dart';
import 'package:family_budget/features/auth/presentation/bloc/auth_event.dart';
import 'package:family_budget/features/auth/presentation/bloc/auth_state.dart';
import 'package:family_budget/features/auth/presentation/screens/forgot_password_screen.dart';
import 'package:family_budget/features/auth/presentation/screens/register_screen.dart';
import 'package:family_budget/features/auth/presentation/widgets/auth_primary_button.dart';
import 'package:family_budget/features/auth/presentation/widgets/auth_scaffold.dart';
import 'package:family_budget/features/auth/presentation/widgets/auth_text_field.dart';
import 'package:flutter/material.dart' hide Text;
import 'package:family_budget/core/l10n/app_text.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:google_fonts/google_fonts.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  String? _localError;

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  void _submit() {
    final email = _emailController.text.trim();
    final password = _passwordController.text;

    if (email.isEmpty || !email.contains('@')) {
      setState(() => _localError = 'Escribe un correo electrónico válido.');
      return;
    }
    if (password.isEmpty) {
      setState(() => _localError = 'Escribe tu contraseña.');
      return;
    }

    setState(() => _localError = null);
    context.read<AuthBloc>().add(AuthErrorCleared());
    context.read<AuthBloc>().add(
      AuthSignInRequested(email: email, password: password),
    );
  }

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<AuthBloc, AuthState>(
      builder: (context, state) {
        final error = _localError ?? state.errorMessage;

        return AuthScaffold(
          title: 'Bienvenido de nuevo',
          subtitle: 'Entra para seguir cuidando las finanzas de tu familia.',
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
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
                hint: '••••••••',
                controller: _passwordController,
                obscureText: true,
                textInputAction: TextInputAction.done,
                onSubmitted: (_) => _submit(),
                autofillHints: const [AutofillHints.password],
              ),
              Align(
                alignment: Alignment.centerRight,
                child: TextButton(
                  style: TextButton.styleFrom(
                    padding: EdgeInsets.zero,
                    minimumSize: Size.zero,
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  ),
                  onPressed: () {
                    context.read<AuthBloc>().add(const AuthErrorCleared());
                    Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => const ForgotPasswordScreen(),
                      ),
                    );
                  },
                  child: Text(
                    '¿Olvidaste tu contraseña?',
                    style: GoogleFonts.quicksand(
                      fontSize: 11,
                      fontWeight: FontWeight.bold,
                      color: const Color(0xFF9333EA),
                    ),
                  ),
                ),
              ),
              if (error != null) ...[
                const SizedBox(height: 6),
                AuthErrorBanner(message: error),
              ],
              const SizedBox(height: 18),
              AuthPrimaryButton(
                label: 'Entrar',
                isLoading: state.isSubmitting,
                onPressed: _submit,
              ),
              const SizedBox(height: 18),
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
              const SizedBox(height: 14),
              OutlinedButton(
                style: OutlinedButton.styleFrom(
                  foregroundColor: const Color(0xFF9333EA),
                  side: const BorderSide(color: Color(0xFFE9D5FF)),
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                  ),
                ),
                onPressed: state.isSubmitting
                    ? null
                    : () {
                        context.read<AuthBloc>().add(const AuthErrorCleared());
                        Navigator.of(context).push(
                          MaterialPageRoute<void>(
                            builder: (_) => const RegisterScreen(),
                          ),
                        );
                      },
                child: Text(
                  'Crear una cuenta',
                  style: GoogleFonts.quicksand(
                    fontSize: 13,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ],
          ),
          footer: Text(
            'Finanzas compartidas, decisiones en pareja.',
            textAlign: TextAlign.center,
            style: GoogleFonts.quicksand(
              fontSize: 10,
              fontWeight: FontWeight.w600,
              color: Colors.grey[400],
            ),
          ),
        );
      },
    );
  }
}
