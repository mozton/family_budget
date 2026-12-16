import 'dart:async';

import 'package:family_budget/core/l10n/app_text.dart';
import 'package:family_budget/core/l10n/l10n.dart';
import 'package:family_budget/features/auth/domain/entities/app_user.dart';
import 'package:family_budget/features/finance/presentation/finance_providers.dart';
import 'package:family_budget/features/main_navigation/presentation/pages/main_navigation_screen.dart';
import 'package:family_budget/features/vault/domain/repositories/vault_repository.dart';
import 'package:family_budget/features/vault/presentation/bloc/vault_bloc.dart';
import 'package:family_budget/features/vault/presentation/bloc/vault_event.dart';
import 'package:family_budget/features/vault/presentation/bloc/vault_state.dart';
import 'package:family_budget/features/vault/presentation/screens/vault_onboarding_screen.dart';
import 'package:flutter/material.dart' hide Text;
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:google_fonts/google_fonts.dart';

class VaultGate extends StatefulWidget {
  final AppUser user;

  const VaultGate({super.key, required this.user});

  @override
  State<VaultGate> createState() => _VaultGateState();
}

class _VaultGateState extends State<VaultGate> {
  int _attempt = 0;

  /// Vuelve a empezar la búsqueda de la bóveda: al cambiar la clave del
  /// BlocProvider se crea un VaultBloc nuevo y se escucha de nuevo.
  void _retry() {
    setState(() => _attempt++);
  }

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      key: ValueKey('${widget.user.uid}-$_attempt'),
      create: (_) =>
          VaultBloc(repository: context.read<VaultRepository>(), user: widget.user)
            ..add(const VaultStarted()),
      child: _VaultGateBody(user: widget.user, onRetry: _retry),
    );
  }
}

class _VaultGateBody extends StatelessWidget {
  final AppUser user;
  final VoidCallback onRetry;

  const _VaultGateBody({required this.user, required this.onRetry});

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<VaultBloc, VaultState>(
      builder: (context, state) {
        if (state.isLoading && state.vaults.isEmpty) {
          return _VaultLoadingScreen(onRetry: onRetry);
        }

        final vault = state.activeVault;
        if (vault == null) {
          // Un error (sin conexión, permisos…) no significa «no tienes
          // bóveda»: antes se mostraba el onboarding y parecía que había que
          // crear otra.
          if (state.errorMessage != null) {
            return _VaultErrorScreen(
              message: state.errorMessage!,
              onRetry: onRetry,
            );
          }
          return const VaultOnboardingScreen();
        }

        return FinanceProviders(
          key: ValueKey('${user.uid}-${vault.id}'),
          vault: vault,
          user: user,
          child: const MainNavigation(),
        );
      },
    );
  }
}

class _VaultLoadingScreen extends StatefulWidget {
  final VoidCallback onRetry;

  const _VaultLoadingScreen({required this.onRetry});

  @override
  State<_VaultLoadingScreen> createState() => _VaultLoadingScreenState();
}

class _VaultLoadingScreenState extends State<_VaultLoadingScreen> {
  bool _slow = false;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    // Sin conexión y sin caché, Firestore no responde nunca: pasados unos
    // segundos se ofrece reintentar en vez de dejar la pantalla girando.
    _timer = Timer(const Duration(seconds: 6), () {
      if (mounted) setState(() => _slow = true);
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFFDFBFF),
      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 64,
              height: 64,
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [Color(0xFF7C3AED), Color(0xFFA18CD1)],
                ),
                borderRadius: BorderRadius.circular(22),
              ),
              child: const Icon(
                TablerIcons.lock,
                color: Colors.white,
                size: 30,
              ),
            ),
            const SizedBox(height: 18),
            Text(
              'Cargando tu bóveda...',
              style: GoogleFonts.quicksand(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: Colors.grey[500],
              ),
            ),
            const SizedBox(height: 20),
            const SizedBox(
              width: 22,
              height: 22,
              child: CircularProgressIndicator(
                color: Color(0xFF9333EA),
                strokeWidth: 2.5,
              ),
            ),
            if (_slow) ...[
              const SizedBox(height: 16),
              Text(
                '¿Tarda demasiado?',
                style: GoogleFonts.quicksand(
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                  color: Colors.grey[500],
                ),
              ),
              TextButton(
                onPressed: widget.onRetry,
                child: Text(
                  L10n.t('Reintentar'),
                  style: GoogleFonts.quicksand(
                    fontWeight: FontWeight.bold,
                    color: const Color(0xFF9333EA),
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _VaultErrorScreen extends StatelessWidget {
  final String message;
  final VoidCallback onRetry;

  const _VaultErrorScreen({required this.message, required this.onRetry});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFFDFBFF),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(
                TablerIcons.cloud_off,
                color: Color(0xFF9333EA),
                size: 46,
              ),
              const SizedBox(height: 16),
              Text(
                'No se pudo cargar tu bóveda',
                textAlign: TextAlign.center,
                style: GoogleFonts.quicksand(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                  color: const Color(0xFF1F2937),
                ),
              ),
              const SizedBox(height: 8),
              Text(
                message,
                textAlign: TextAlign.center,
                style: GoogleFonts.quicksand(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: Colors.grey[500],
                  height: 1.4,
                ),
              ),
              const SizedBox(height: 20),
              FilledButton(
                style: FilledButton.styleFrom(
                  backgroundColor: const Color(0xFF9333EA),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 28,
                    vertical: 12,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                onPressed: onRetry,
                child: Text(
                  L10n.t('Reintentar'),
                  style: GoogleFonts.quicksand(fontWeight: FontWeight.bold),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
