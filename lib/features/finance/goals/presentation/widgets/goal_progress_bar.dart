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
    this.height = 7,
  });

  @override
  Widget build(BuildContext context) {
    final value = progress.isNaN ? 0.0 : progress.clamp(0.0, 1.0);

    return ClipRRect(
      borderRadius: BorderRadius.circular(height),
      child: Container(
        height: height,
        color: const Color(0xFFF1F2F4),
        child: Align(
          alignment: Alignment.centerLeft,
          child: FractionallySizedBox(
            widthFactor: value == 0 ? 0.0001 : value,
            child: Container(
              height: height,
              decoration: BoxDecoration(
                gradient: LinearGradient(colors: goalGradient(color)),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Degradado vivo del color de la meta: de un tono más claro al pleno.
///
/// Se usa en el badge del icono y en la barra, para que ambos sean el mismo
/// color. Un tono translúcido lavaba el conjunto; este mantiene el color de la
/// meta reconocible.
List<Color> goalGradient(Color color) {
  return [
    Color.lerp(color, Colors.white, 0.22)!,
    color,
  ];
}

/// Caja del icono: degradado del color de la meta con el icono en negro.
///
/// El negro conserva el contraste sobre el degradado sin competir con el color.
class GoalIconBadge extends StatelessWidget {
  final IconData icon;
  final Color color;
  final double size;

  const GoalIconBadge({
    super.key,
    required this.icon,
    required this.color,
    this.size = 64,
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
          colors: goalGradient(color),
        ),
        borderRadius: BorderRadius.circular(size * 0.30),
      ),
      child: Icon(
        icon,
        size: size * 0.42,
        color: const Color(0xFF111827),
      ),
    );
  }
}
