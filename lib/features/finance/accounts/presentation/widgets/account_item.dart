import 'package:flutter/material.dart' hide Text;
import 'package:family_budget/core/l10n/app_text.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';

class AccountItem extends StatelessWidget {
  final String name;
  /// Saldo que se muestra, en la moneda indicada por [currency].
  final double amount;
  final String currency;
  final bool isSelected;
  final IconData icon;
  final Color color;
  final VoidCallback onTap;
  final VoidCallback? onLongPress;

  AccountItem({
    super.key,
    required this.name,
    required this.amount,
    this.currency = 'DOP',
    required this.isSelected,
    required this.icon,
    required this.color,
    required this.onTap,
    this.onLongPress,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(right: 16),
      child: GestureDetector(
        onTap: onTap,
        onLongPress: onLongPress,
        child: Column(
          children: [
            AnimatedContainer(
              duration: const Duration(milliseconds: 0),
              height: 64,
              width: 64,
              decoration: BoxDecoration(
                color: isSelected
                    ? color.withValues(alpha: 0.20)
                    : color.withValues(alpha: 0.15),
                borderRadius: BorderRadius.circular(20),
                border: Border.all(
                  color: isSelected ? color : Colors.transparent,
                  width: 2,
                ),
                boxShadow: isSelected
                    ? [
                        BoxShadow(
                          color: color.withValues(alpha: 0.1),
                          blurRadius: 8,
                          offset: const Offset(0, 4),
                        ),
                      ]
                    : [],
              ),
              child: Center(
                child: Icon(
                  icon,
                  size: 30,
                  color: isSelected ? color : color.withValues(alpha: 0.8),
                ),
              ),
            ),
            const SizedBox(height: 4),
            Text(
              name,
              style: GoogleFonts.quicksand(
                fontSize: 10,
                fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
                color: isSelected ? const Color(0xFF1F2937) : Colors.grey[800],
              ),
              overflow: TextOverflow.ellipsis,
            ),
            const SizedBox(height: 1), // Un pequeño espacio
            // 💡 3. Nuevo Text para el Balance
            // Se muestra el saldo de la moneda que el formulario está usando
            // (el selector de moneda decide cuál): una sola línea, así caben
            // los 4 iconos por fila sin desbordar.
            Text(
              "$currency ${NumberFormat('#,##0', 'en_US').format(amount)}",
              style: GoogleFonts.quicksand(
                fontSize: 9, // Letra un poco más pequeña que el título
                fontWeight: FontWeight.w700,
                color: isSelected ? const Color(0xFF1F2937) : Colors.grey[400],
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ],
        ),
      ),
    );
  }
}
