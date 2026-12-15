import 'package:family_budget/features/finance/goals/domain/entities/goal_entity.dart';
import 'package:flutter/material.dart' hide Text;
import 'package:family_budget/core/l10n/l10n.dart';
import 'package:family_budget/core/l10n/app_text.dart';
import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:google_fonts/google_fonts.dart';

/// Menú de acciones de una meta (los tres puntos del detalle).
///
/// El menú por defecto de Material sale con el tinte de superficie gris y las
/// esquinas de la versión de Android: aquí se pinta blanco, redondeado y con la
/// tipografía de la app para que no desentone con las tarjetas.
class GoalMenuButton extends StatelessWidget {
  final GoalEntity goal;
  final ValueChanged<String> onSelected;

  const GoalMenuButton({
    super.key,
    required this.goal,
    required this.onSelected,
  });

  static const _danger = Color(0xFFEF4444);

  @override
  Widget build(BuildContext context) {
    return PopupMenuButton<String>(
      icon: const Icon(TablerIcons.dots, size: 20),
      tooltip: L10n.t('Acciones de la meta'),
      color: Colors.white,
      surfaceTintColor: Colors.white,
      elevation: 10,
      offset: const Offset(0, 8),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: const BorderSide(color: Color(0xFFF3F4F6)),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      onSelected: onSelected,
      itemBuilder: (_) => [
        _item(
          value: 'edit',
          icon: TablerIcons.pencil,
          label: 'Editar',
        ),
        _item(
          value: 'archive',
          icon: goal.isArchived ? TablerIcons.archive_off : TablerIcons.archive,
          label: goal.isArchived ? 'Desarchivar' : 'Archivar',
        ),
        const PopupMenuDivider(
          height: 1,
          thickness: 1,
          color: Color(0xFFF3F4F6),
        ),
        _item(
          value: 'delete',
          icon: TablerIcons.trash,
          label: 'Eliminar meta',
          danger: true,
        ),
      ],
    );
  }

  PopupMenuItem<String> _item({
    required String value,
    required IconData icon,
    required String label,
    bool danger = false,
  }) {
    final color = danger ? _danger : const Color(0xFF1F2937);

    return PopupMenuItem<String>(
      value: value,
      height: 44,
      padding: const EdgeInsets.symmetric(horizontal: 10),
      child: Row(
        children: [
          Icon(icon, size: 17, color: color),
          const SizedBox(width: 12),
          Text(
            label,
            style: GoogleFonts.quicksand(
              fontSize: 13,
              fontWeight: FontWeight.bold,
              color: color,
            ),
          ),
        ],
      ),
    );
  }
}
