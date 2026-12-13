import 'package:flutter/material.dart';

/// Barra de progreso con el degradado de la tarjeta.
///
/// `LinearProgressIndicator` solo admite un color sólido, así que la barra se
/// pinta a mano: un carril gris y un relleno con el degradado que se recorta al
/// porcentaje.
class GoalProgressBar extends StatelessWidget {
  /// Progreso entre 0 y 1.
  final double progress;
  final Color color;
  final double height;

  const GoalProgressBar({
    super.key,
    required this.progress,
    required this.color,
    this.height = 8,
  });

  @override
  Widget build(BuildContext context) {
    final value = progress.isNaN ? 0.0 : progress.clamp(0.0, 1.0);

    return ClipRRect(
      borderRadius: BorderRadius.circular(height),
      child: Container(
        height: height,
        color: const Color(0xFFF3F4F6),
        child: Align(
          alignment: Alignment.centerLeft,
          child: FractionallySizedBox(
            widthFactor: value == 0 ? 0.0001 : value,
            child: Container(
              height: height,
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [
                    color.withValues(alpha: 0.55),
                    color,
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Caja del icono: degradado translúcido del color de la meta.
///
/// El icono va oscuro a propósito: sobre un tinte claro de baja opacidad el
/// blanco se lava y el negro conserva el contraste.
class GoalIconBadge extends StatelessWidget {
  final IconData icon;
  final Color color;
  final double size;

  const GoalIconBadge({
    super.key,
    required this.icon,
    required this.color,
    this.size = 44,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            color.withValues(alpha: 0.30),
            color.withValues(alpha: 0.08),
          ],
        ),
        borderRadius: BorderRadius.circular(size * 0.32),
        border: Border.all(color: color.withValues(alpha: 0.22)),
      ),
      child: Icon(
        icon,
        size: size * 0.48,
        color: const Color(0xFF111827),
      ),
    );
  }
}
