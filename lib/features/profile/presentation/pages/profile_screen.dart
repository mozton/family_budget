import 'package:family_budget/core/database/app_database.dart';
import 'package:family_budget/core/l10n/l10n.dart';
import 'package:family_budget/core/settings/app_settings.dart';
import 'package:family_budget/core/settings/voice_settings.dart';
import 'package:family_budget/features/auth/presentation/bloc/auth_bloc.dart';
import 'package:family_budget/features/auth/presentation/bloc/auth_event.dart';
import 'package:family_budget/features/finance/accounts/presentation/bloc/account_bloc.dart';
import 'package:family_budget/features/finance/accounts/presentation/bloc/account_event.dart';
import 'package:family_budget/features/finance/categories/presentation/bloc/category_bloc.dart';
import 'package:family_budget/features/finance/categories/presentation/bloc/category_event.dart';
import 'package:family_budget/features/finance/transactions/presentation/bloc/transaction_bloc.dart';
import 'package:family_budget/features/finance/sync/data/sync_engine.dart';
import 'package:family_budget/features/finance/sync/presentation/sync_status_card.dart';
import 'package:family_budget/features/finance/transactions/presentation/bloc/transaction_event.dart';
import 'package:family_budget/features/profile/presentation/pages/exchange_rate_screen.dart';
import 'package:family_budget/features/profile/presentation/pages/privacy_policy_screen.dart';
import 'package:family_budget/features/profile/presentation/widgets/delete_account_dialog.dart';
import 'package:family_budget/features/vault/domain/entities/vault_entity.dart';
import 'package:family_budget/features/vault/presentation/bloc/vault_bloc.dart';
import 'package:flutter/material.dart' hide Text;
import 'package:family_budget/core/l10n/app_text.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:google_fonts/google_fonts.dart';

class ProfileScreen extends StatelessWidget {
  const ProfileScreen({super.key});

  final Color background = const Color(0xFFFDFBFF);

  @override
  Widget build(BuildContext context) {
    final authState = context.watch<AuthBloc>().state;
    final user = authState.user;
    final displayName = user?.displayName?.trim();
    final name = displayName == null || displayName.isEmpty
        ? L10n.t('Mi cuenta')
        : displayName;
    final email = user?.email ?? L10n.t('Sesión activa');
    final photoUrl = user?.photoUrl;
    final vault = context.watch<VaultBloc>().state.activeVault;

    return Scaffold(
      backgroundColor: background,
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              const SizedBox(height: 48),
              Container(
                height: 96,
                width: 96,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(color: Colors.purple[200]!, width: 4),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: .1),
                      blurRadius: 20,
                      offset: const Offset(0, 10),
                    ),
                  ],
                ),
                child: CircleAvatar(
                  backgroundColor: Colors.white,
                  backgroundImage: photoUrl != null && photoUrl.isNotEmpty
                      ? NetworkImage(photoUrl)
                      : null,
                  child: photoUrl == null || photoUrl.isEmpty
                      ? const Icon(
                          TablerIcons.user,
                          color: Color(0xFF9333EA),
                          size: 42,
                        )
                      : null,
                ),
              ),
              const SizedBox(height: 16),
              Text(
                name,
                style: GoogleFonts.quicksand(
                  fontSize: 24,
                  fontWeight: FontWeight.bold,
                  color: const Color(0xFF1F2937),
                ),
              ),
              const SizedBox(height: 4),
              Text(
                email,
                style: GoogleFonts.quicksand(
                  fontSize: 14,
                  fontWeight: FontWeight.w500,
                  color: Colors.grey[400],
                ),
              ),
              const SizedBox(height: 32),
              Row(
                children: [
                  Expanded(
                    child: _buildStatCard(
                      L10n.t("BÓVEDA"),
                      vault?.name ?? L10n.t("Sin bóveda"),
                      Colors.purple[600]!,
                    ),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: _buildStatCard(
                      L10n.t("MIEMBROS"),
                      (vault?.memberCount ?? 1).toString(),
                      Colors.green[500]!,
                    ),
                  ),
                ],
              ),
              if (vault != null) ...[
                const SizedBox(height: 20),
                _buildInviteCard(context, vault),
              ],
              if (_syncEngine(context) != null) ...[
                const SizedBox(height: 20),
                SyncStatusCard(engine: _syncEngine(context)!),
              ],
              const SizedBox(height: 32),
              _sectionTitle(L10n.t('Configuraciones de cuenta')),
              const SizedBox(height: 10),
              _buildLanguageTile(context),
              const SizedBox(height: 12),
              _buildPrimaryCurrencyTile(context),
              const SizedBox(height: 12),
              const _VoiceAutoSaveTile(),
              const SizedBox(height: 12),
              _buildExchangeRateTile(context),
              const SizedBox(height: 12),
              _buildPrivacyTile(context),
              const SizedBox(height: 12),
              // Reset Database
              GestureDetector(
                onTap: () => _confirmClearCache(context),
                child: Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  decoration: BoxDecoration(
                    color: Colors.redAccent[100],
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: Colors.grey[100]!),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(TablerIcons.restore, size: 24, color: Colors.black),
                      const SizedBox(width: 12),
                      Text(
                        L10n.t("Limpiar caché local"),
                        style: GoogleFonts.quicksand(
                          fontWeight: FontWeight.bold,
                          color: Colors.black,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 12),
              const SizedBox(height: 12),
              GestureDetector(
                onTap: () {
                  context.read<AuthBloc>().add(const AuthSignOutRequested());
                },
                child: Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  decoration: BoxDecoration(
                    color: Colors.red[50],
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Center(
                    child: Text(
                      L10n.t("Cerrar Sesión"),
                      style: GoogleFonts.quicksand(
                        fontWeight: FontWeight.bold,
                        color: Colors.red[500],
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 8),
              // Requisito de Apple (5.1.1(v)): eliminar la cuenta debe poder
              // hacerse desde la app, no por correo a soporte.
              TextButton(
                onPressed: () => DeleteAccountDialog.show(context),
                child: Text(
                  L10n.t("Eliminar mi cuenta"),
                  style: GoogleFonts.quicksand(
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                    color: Colors.grey[400],
                  ),
                ),
              ),
              const SizedBox(height: 100), // Espacio para el Navbar
            ],
          ),
        ),
      ),
    );
  }

  /// Motor de sincronización del vault activo, si está disponible.
  SyncEngine? _syncEngine(BuildContext context) =>
      SyncStatusCard.maybeEngineOf(context);

  Widget _sectionTitle(String text) {
    return Align(
      alignment: Alignment.centerLeft,
      child: Text(
        text,
        style: GoogleFonts.quicksand(
          fontSize: 10,
          fontWeight: FontWeight.bold,
          color: Colors.grey[500],
          letterSpacing: 1.5,
        ),
      ),
    );
  }

  Widget _buildSettingTile({
    required IconData icon,
    required String title,
    required String value,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: const Color(0xFFF3F4F6)),
        ),
        child: Row(
          children: [
            Icon(icon, size: 20, color: const Color(0xFF7C3AED)),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                title,
                style: GoogleFonts.quicksand(
                  fontWeight: FontWeight.bold,
                  fontSize: 13,
                  color: const Color(0xFF1F2937),
                ),
              ),
            ),
            Text(
              value,
              style: GoogleFonts.quicksand(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                color: Colors.grey[500],
              ),
            ),
            const SizedBox(width: 6),
            const Icon(
              Icons.chevron_right_rounded,
              size: 20,
              color: Colors.grey,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildLanguageTile(BuildContext context) {
    return ListenableBuilder(
      listenable: AppSettings.instance,
      builder: (context, _) {
        final current = AppSettings.instance.localeCode == 'en'
            ? 'English'
            : 'Español';
        return _buildSettingTile(
          icon: TablerIcons.language,
          title: L10n.t('Idioma'),
          value: current,
          onTap: () => _pickLanguage(context),
        );
      },
    );
  }

  Widget _buildPrimaryCurrencyTile(BuildContext context) {
    return ListenableBuilder(
      listenable: AppSettings.instance,
      builder: (context, _) {
        return _buildSettingTile(
          icon: TablerIcons.coin,
          title: L10n.t('Moneda principal'),
          value: AppSettings.instance.primaryCurrency,
          onTap: () => _pickPrimaryCurrency(context),
        );
      },
    );
  }

  Future<void> _pickLanguage(BuildContext context) async {
    final selected = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (_) => _OptionSheet(
        title: L10n.t('Idioma'),
        selected: AppSettings.instance.localeCode,
        options: const [('es', 'Español'), ('en', 'English')],
      ),
    );
    if (selected != null && selected != AppSettings.instance.localeCode) {
      await AppSettings.instance.setLocaleCode(selected);
    }
  }

  Future<void> _pickPrimaryCurrency(BuildContext context) async {
    final selected = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (_) => _OptionSheet(
        title: L10n.t('Moneda principal'),
        selected: AppSettings.instance.primaryCurrency,
        options: [
          ('DOP', L10n.t('Peso dominicano (DOP)')),
          ('USD', L10n.t('Dólar estadounidense (USD)')),
        ],
      ),
    );
    if (selected != null) {
      await AppSettings.instance.setPrimaryCurrency(selected);
    }
  }

  /// Ajuste de la tasa USD→DOP (ver la vigente y fijarla a mano).
  Widget _buildExchangeRateTile(BuildContext context) {
    return GestureDetector(
      onTap: () => Navigator.of(context).push(
        MaterialPageRoute<void>(builder: (_) => const ExchangeRateScreen()),
      ),
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: const Color(0xFFF3F4F6)),
        ),
        child: Row(
          children: [
            const Icon(
              TablerIcons.currency_dollar,
              size: 20,
              color: Color(0xFF7C3AED),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                "Tasa del dólar",
                style: GoogleFonts.quicksand(
                  fontWeight: FontWeight.bold,
                  fontSize: 13,
                  color: const Color(0xFF1F2937),
                ),
              ),
            ),
            const Icon(
              Icons.chevron_right_rounded,
              size: 20,
              color: Colors.grey,
            ),
          ],
        ),
      ),
    );
  }

  /// Acceso a la política de privacidad: Apple la exige alcanzable desde la
  /// propia app (guía 5.1.1), no solo en la ficha de la tienda.
  Widget _buildPrivacyTile(BuildContext context) {
    return GestureDetector(
      onTap: () => Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => const PrivacyPolicyScreen(),
        ),
      ),
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: const Color(0xFFF3F4F6)),
        ),
        child: Row(
          children: [
            const Icon(
              TablerIcons.shield_lock,
              size: 20,
              color: Color(0xFF7C3AED),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                "Política de privacidad",
                style: GoogleFonts.quicksand(
                  fontWeight: FontWeight.bold,
                  fontSize: 13,
                  color: const Color(0xFF1F2937),
                ),
              ),
            ),
            const Icon(
              Icons.chevron_right_rounded,
              size: 20,
              color: Colors.grey,
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _confirmClearCache(BuildContext context) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(24),
          ),
          title: Text(
            L10n.t('¿Limpiar la caché local?'),
            style: GoogleFonts.quicksand(fontWeight: FontWeight.bold),
          ),
          content: Text(
            'Se borrarán las cuentas, categorías y movimientos guardados en '
            'este dispositivo. Si tienes conexión, se volverán a descargar '
            'desde Firestore. Los cambios que aún no se hayan sincronizado '
            'se perderán.',
            style: GoogleFonts.quicksand(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: Colors.grey[600],
              height: 1.4,
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: Text(L10n.t('Cancelar')),
            ),
            FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: const Color(0xFFEF4444),
              ),
              onPressed: () => Navigator.pop(dialogContext, true),
              child: Text(L10n.t('Limpiar')),
            ),
          ],
        );
      },
    );

    if (confirmed != true || !context.mounted) {
      return;
    }

    await context.read<AppDatabase>().clearLocalCache();
    if (!context.mounted) {
      return;
    }
    context.read<AccountBloc>().add(LoadAccountsEvent());
    context.read<CategoryBloc>().add(LoadCategoriesEvent());
    context.read<TransactionBloc>().add(const LoadTransactionsEvent());
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(L10n.t('Caché local limpiada. Recargando desde Firestore...')),
        backgroundColor: const Color(0xFF10B981),
      ),
    );
  }

  Widget _buildInviteCard(BuildContext context, VaultEntity vault) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: const Color(0xFFE9D5FF)),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF9333EA).withValues(alpha: .06),
            blurRadius: 16,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(TablerIcons.users, size: 18, color: Color(0xFF9333EA)),
              const SizedBox(width: 8),
              Text(
                L10n.t('CÓDIGO DE INVITACIÓN'),
                style: GoogleFonts.quicksand(
                  fontSize: 9,
                  fontWeight: FontWeight.bold,
                  color: const Color(0xFF9333EA),
                  letterSpacing: 1.2,
                ),
              ),
              const Spacer(),
              GestureDetector(
                onTap: () async {
                  await Clipboard.setData(
                    ClipboardData(text: vault.inviteCode),
                  );
                  if (context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text(L10n.t('Código copiado')),
                        backgroundColor: const Color(0xFF10B981),
                      ),
                    );
                  }
                },
                child: const Icon(
                  Icons.copy_rounded,
                  size: 18,
                  color: Colors.grey,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            vault.inviteCode,
            style: GoogleFonts.quicksand(
              fontSize: 22,
              fontWeight: FontWeight.bold,
              color: const Color(0xFF1F2937),
              letterSpacing: 3,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            '${L10n.t('Comparte este código con tu pareja para que se una a')} "${vault.name}".',
            style: GoogleFonts.quicksand(
              fontSize: 10,
              fontWeight: FontWeight.w600,
              color: Colors.grey[500],
              height: 1.35,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStatCard(String title, String value, Color valueColor) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.grey[50]!),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: .02),
            blurRadius: 4,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: GoogleFonts.quicksand(
              fontSize: 10,
              fontWeight: FontWeight.bold,
              color: Colors.grey[400],
              letterSpacing: 1.5,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: GoogleFonts.quicksand(
              fontSize: 20,
              fontWeight: FontWeight.bold,
              color: valueColor,
            ),
          ),
        ],
      ),
    );
  }
}


/// Interruptor de «guardar por voz sin confirmar».
class _VoiceAutoSaveTile extends StatefulWidget {
  const _VoiceAutoSaveTile();

  @override
  State<_VoiceAutoSaveTile> createState() => _VoiceAutoSaveTileState();
}

class _VoiceAutoSaveTileState extends State<_VoiceAutoSaveTile> {
  bool _enabled = false;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    VoiceSettings.autoSaveEnabled().then((value) {
      if (!mounted) return;
      setState(() {
        _enabled = value;
        _loading = false;
      });
    });
  }

  Future<void> _toggle(bool value) async {
    setState(() => _enabled = value);
    await VoiceSettings.setAutoSaveEnabled(value);
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFF3F4F6)),
      ),
      child: Row(
        children: [
          const Icon(
            TablerIcons.microphone,
            size: 20,
            color: Color(0xFF7C3AED),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  L10n.t('Guardar por voz sin confirmar'),
                  style: GoogleFonts.quicksand(
                    fontWeight: FontWeight.bold,
                    fontSize: 13,
                    color: const Color(0xFF1F2937),
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  L10n.t(
                    'Si la frase es clara, se guarda directo. Siempre puedes '
                    'deshacer.',
                  ),
                  style: GoogleFonts.quicksand(
                    fontSize: 10,
                    fontWeight: FontWeight.w600,
                    color: Colors.grey[500],
                    height: 1.3,
                  ),
                ),
              ],
            ),
          ),
          Switch(
            value: _enabled,
            activeThumbColor: const Color(0xFF9333EA),
            onChanged: _loading ? null : _toggle,
          ),
        ],
      ),
    );
  }
}


/// Hoja de opciones con check para elegir idioma o moneda principal.
class _OptionSheet extends StatelessWidget {
  final String title;
  final List<(String, String)> options;
  final String selected;

  const _OptionSheet({
    required this.title,
    required this.options,
    required this.selected,
  });

  @override
  Widget build(BuildContext context) {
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
          const SizedBox(height: 8),
          for (final option in options)
            InkWell(
              borderRadius: BorderRadius.circular(14),
              onTap: () => Navigator.of(context).pop(option.$1),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 12),
                child: Row(
                  children: [
                    Icon(
                      option.$1 == selected
                          ? TablerIcons.circle_check
                          : TablerIcons.circle,
                      size: 20,
                      color: option.$1 == selected
                          ? const Color(0xFF9333EA)
                          : Colors.grey[400],
                    ),
                    const SizedBox(width: 12),
                    Text(
                      option.$2,
                      style: GoogleFonts.quicksand(
                        fontSize: 14,
                        fontWeight: option.$1 == selected
                            ? FontWeight.bold
                            : FontWeight.w600,
                        color: const Color(0xFF1F2937),
                      ),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}
