import 'package:flutter/material.dart' hide Text;
import 'package:family_budget/core/l10n/app_text.dart';

import 'package:google_fonts/google_fonts.dart';

class TransactionItem extends StatelessWidget {
  final IconData? icon;
  // final IconData? iconTo;
  final Color iconColor;
  final String title;
  final String date;
  final String user;
  final String amount;
  final String currency;
  final Color amountColor;
  final bool isPrivate;

  const TransactionItem({
    super.key,
    this.icon,
    // this.iconTo,
    required this.iconColor,
    required this.title,
    required this.date,
    required this.user,
    required this.amount,
    this.currency = 'DOP',
    required this.amountColor,
    required this.isPrivate,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 6),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: const Color(0xFFF9FAFB)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: .02),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Row(
        children: [
          _buildCategoryAndAccount(icon ?? Icons.abc, iconColor),

          // SizedBox(width: 5),

          // Icon(TablerIcons.arrow_narrow_right_dashed, color: Colors.grey),

          // SizedBox(width: 5),

          // _buildCategoryAndAccount(iconTo ?? Icons.abc, iconColor),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.quicksand(
                    fontWeight: FontWeight.bold,
                    color: const Color(0xFF1F2937),
                  ),
                ),
                Text(
                  "${date.length >= 10 ? date.substring(0, 10) : date} • $user",
                  style: GoogleFonts.quicksand(
                    fontSize: 10,
                    fontWeight: FontWeight.w600,
                    color: Colors.grey[400],
                  ),
                ),
              ],
            ),
          ),
          Text(
            "$currency $amount",
            style: GoogleFonts.quicksand(
              fontWeight: FontWeight.bold,
              color: amountColor,
            ),
          ),
        ],
      ),
    );
  }

  Container _buildCategoryAndAccount(IconData icon, Color iconColor) {
    return Container(
      height: 48,
      width: 48,
      decoration: BoxDecoration(
        color: iconColor.withValues(alpha: .15),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Stack(
        alignment: Alignment.center,
        children: [
          Icon(icon, size: 24, color: iconColor),
          if (isPrivate)
            Positioned(
              top: 0,
              right: 0,
              child: Container(
                padding: const EdgeInsets.all(2),
                decoration: const BoxDecoration(
                  color: Colors.white,
                  shape: BoxShape.circle,
                ),
                child: const Icon(Icons.lock, size: 10, color: Colors.grey),
              ),
            ),
        ],
      ),
    );
  }
}
