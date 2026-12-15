import 'package:family_budget/features/auth/domain/entities/app_user.dart';
import 'package:family_budget/features/finance/presentation/finance_providers.dart';
import 'package:family_budget/features/main_navigation/presentation/pages/main_navigation_screen.dart';
import 'package:family_budget/features/vault/domain/repositories/vault_repository.dart';
import 'package:family_budget/features/vault/presentation/bloc/vault_bloc.dart';
import 'package:family_budget/features/vault/presentation/bloc/vault_event.dart';
import 'package:family_budget/features/vault/presentation/bloc/vault_state.dart';
import 'package:family_budget/features/vault/presentation/screens/vault_onboarding_screen.dart';
import 'package:flutter/material.dart' hide Text;
import 'package:family_budget/core/l10n/app_text.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:google_fonts/google_fonts.dart';

class VaultGate extends StatelessWidget {
  final AppUser user;

  const VaultGate({super.key, required this.user});

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) =>
          VaultBloc(repository: context.read<VaultRepository>(), user: user)
            ..add(const VaultStarted()),
      child: _VaultGateBody(user: user),
    );
  }
}

class _VaultGateBody extends StatelessWidget {
  final AppUser user;

  const _VaultGateBody({required this.user});

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<VaultBloc, VaultState>(
      builder: (context, state) {
        if (state.isLoading && state.vaults.isEmpty) {
          return const _VaultLoadingScreen();
        }

        final vault = state.activeVault;
        if (vault == null) {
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

class _VaultLoadingScreen extends StatelessWidget {
  const _VaultLoadingScreen();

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
          ],
        ),
      ),
    );
  }
}
