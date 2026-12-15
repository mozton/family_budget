import 'package:family_budget/core/currency/currency.dart';
import 'package:flutter/material.dart' hide Text;
import 'package:family_budget/core/l10n/app_text.dart';
import 'package:google_fonts/google_fonts.dart';

/// Selector de moneda de la cuenta (DOP / USD).
///
/// Mismo lenguaje visual que el selector de tipo de cuenta.
class CurrencySelector extends StatelessWidget {
  final String selected;
  final ValueChanged<String> onChanged;

  /// Título sobre los dos botones; por defecto «MONEDA».
  final String title;

  const CurrencySelector({
    super.key,
    required this.selected,
    required this.onChanged,
    this.title = 'MONEDA',
  });

  static const _purple = Color(0xFF9333EA);

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: GoogleFonts.quicksand(
            fontSize: 10,
            fontWeight: FontWeight.bold,
            color: Colors.grey[500],
            letterSpacing: 1.5,
          ),
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            for (final code in Currencies.supported) ...[
              if (code != Currencies.supported.first) const SizedBox(width: 12),
              Expanded(
                child: GestureDetector(
                  onTap: () => onChanged(code),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 180),
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    decoration: BoxDecoration(
                      color: selected == code
                          ? _purple.withValues(alpha: 0.1)
                          : Colors.grey[50],
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(
                        color: selected == code
                            ? _purple
                            : Colors.grey[200]!,
                        width: 2,
                      ),
                    ),
                    child: Column(
                      children: [
                        Text(
                          code,
                          style: GoogleFonts.quicksand(
                            fontSize: 14,
                            fontWeight: FontWeight.bold,
                            color: selected == code
                                ? _purple
                                : Colors.grey[500],
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          Currencies.label(code),
                          style: GoogleFonts.quicksand(
                            fontSize: 9,
                            fontWeight: FontWeight.w600,
                            color: Colors.grey[500],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ],
        ),
      ],
    );
  }
}
