import 'package:family_budget/features/finance/currency/domain/entities/exchange_rate.dart';
import 'package:family_budget/features/finance/currency/domain/repositories/exchange_rate_repository.dart';
import 'package:flutter/material.dart' hide Text;
import 'package:family_budget/core/l10n/l10n.dart';
import 'package:family_budget/core/l10n/app_text.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';

/// Pantalla de la tasa USD → DOP: ver la vigente, actualizarla o fijarla a mano.
///
/// La tasa manual manda sobre la de la API hasta que se revierta; es útil para
/// usar la tasa del banco o de la casa de cambio con la que de verdad cambias.
class ExchangeRateScreen extends StatefulWidget {
  const ExchangeRateScreen({super.key});

  @override
  State<ExchangeRateScreen> createState() => _ExchangeRateScreenState();
}

class _ExchangeRateScreenState extends State<ExchangeRateScreen> {
  static const _purple = Color(0xFF7C3AED);

  ExchangeRate? _rate;
  bool _loading = true;
  bool _saving = false;
  final _manualController = TextEditingController();
  final _money = NumberFormat('#,##0.00', 'en_US');

  ExchangeRateRepository get _repository =>
      context.read<ExchangeRateRepository>();

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _manualController.dispose();
    super.dispose();
  }

  Future<void> _load({bool force = false}) async {
    setState(() => _loading = true);
    final rate = await _repository.usdToDop(forceRefresh: force);
    if (!mounted) return;
    setState(() {
      _rate = rate;
      _loading = false;
    });
  }

  Future<void> _saveManual() async {
    final value = double.tryParse(_manualController.text.replaceAll(',', '.'));
    if (value == null || value <= 0) {
      _snack('Escribe una tasa mayor que cero.', error: true);
      return;
    }
    setState(() => _saving = true);
    try {
      await _repository.setManualRate(value);
      await _load();
      if (mounted) {
        _snack('Tasa manual fijada: 1 USD = DOP ${_money.format(value)}.');
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _clearManual() async {
    setState(() => _saving = true);
    try {
      await _repository.clearManualRate();
      await _load(force: true);
      if (mounted) _snack('Volviste a la tasa de la API.');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  void _snack(String text, {bool error = false}) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(text),
          backgroundColor: error
              ? const Color(0xFFEF4444)
              : const Color(0xFF10B981),
        ),
      );
  }

  @override
  Widget build(BuildContext context) {
    final rate = _rate;

    return Scaffold(
      backgroundColor: const Color(0xFFFDFBFF),
      appBar: AppBar(
        backgroundColor: const Color(0xFFFDFBFF),
        elevation: 0,
        scrolledUnderElevation: 0,
        foregroundColor: const Color(0xFF1F2937),
        title: Text(
          'Tasa del dólar',
          style: GoogleFonts.quicksand(
            fontSize: 17,
            fontWeight: FontWeight.bold,
          ),
        ),
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(24, 8, 24, 40),
          children: [
            Container(
              padding: const EdgeInsets.all(24),
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [Color(0xFF7C3AED), Color(0xFFA18CD1)],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                borderRadius: BorderRadius.circular(24),
                boxShadow: [
                  BoxShadow(
                    color: _purple.withValues(alpha: 0.25),
                    blurRadius: 20,
                    offset: const Offset(0, 10),
                  ),
                ],
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '1 USD',
                    style: GoogleFonts.quicksand(
                      fontSize: 11,
                      fontWeight: FontWeight.bold,
                      color: Colors.white.withValues(alpha: 0.8),
                      letterSpacing: 1.4,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    rate == null
                        ? '—'
                        : 'DOP ${_money.format(rate.rate)}',
                    style: GoogleFonts.quicksand(
                      fontSize: 34,
                      fontWeight: FontWeight.bold,
                      color: Colors.white,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    _sourceLabel(rate),
                    style: GoogleFonts.quicksand(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: Colors.white.withValues(alpha: 0.9),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                onPressed: _loading
                    ? null
                    : () => _load(force: true),
                icon: _loading
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(TablerIcons.refresh, size: 16),
                label: Text(
                  'Actualizar desde internet',
                  style: GoogleFonts.quicksand(fontWeight: FontWeight.bold),
                ),
                style: OutlinedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 28),
            Text(
              'FIJAR TASA MANUAL',
              style: GoogleFonts.quicksand(
                fontSize: 10,
                fontWeight: FontWeight.bold,
                color: Colors.grey[400],
                letterSpacing: 1.4,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Se usa la tasa que escribas hasta que la quites. Útil si cambias '
              'con la tasa de tu banco o de una casa de cambio.',
              style: GoogleFonts.quicksand(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                color: Colors.grey[500],
                height: 1.4,
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _manualController,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              style: GoogleFonts.quicksand(fontWeight: FontWeight.bold),
              decoration: InputDecoration(
                labelText: L10n.t('DOP por 1 USD'),
                hintText: rate == null ? '62.35' : _money.format(rate.rate),
                filled: true,
                fillColor: Colors.white,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
            ),
            const SizedBox(height: 12),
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
                onPressed: _saving ? null : _saveManual,
                child: Text(
                  'Fijar tasa manual',
                  style: GoogleFonts.quicksand(fontWeight: FontWeight.bold),
                ),
              ),
            ),
            if (rate?.isManual == true) ...[
              const SizedBox(height: 10),
              SizedBox(
                width: double.infinity,
                child: TextButton(
                  onPressed: _saving ? null : _clearManual,
                  child: Text(
                    'Volver a la tasa de la API',
                    style: GoogleFonts.quicksand(
                      fontWeight: FontWeight.bold,
                      color: _purple,
                    ),
                  ),
                ),
              ),
            ],
            const SizedBox(height: 20),
            Text(
              'La tasa se guarda por día: mientras haya una de hoy no se toca '
              'internet. Sin conexión se usa la última conocida.',
              style: GoogleFonts.quicksand(
                fontSize: 10,
                fontWeight: FontWeight.w600,
                color: Colors.grey[400],
                height: 1.4,
              ),
            ),
          ],
        ),
      ),
    );
  }

  String _sourceLabel(ExchangeRate? rate) {
    if (rate == null) {
      return 'Todavía no hay ninguna tasa conocida.';
    }
    switch (rate.source) {
      case 'manual':
        return 'Tasa manual · fijada por ti';
      case 'api':
        return 'Tasa de la API · actualizada hoy';
      default:
        return 'Última tasa conocida (sin conexión)';
    }
  }
}
