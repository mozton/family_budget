/// Convierte el texto que escribe el usuario en un `double`.
///
/// Acepta formatos como:
/// - `5000`
/// - `5,000.00`
/// - `5.000,00`
/// - `$ 1,250.50`
/// - `-500`
///
/// Si el texto no contiene un número válido devuelve `0`.
double parseAmount(String raw) {
  var text = raw.trim().replaceAll(RegExp(r'[^0-9,.\-]'), '');
  if (text.isEmpty) {
    return 0;
  }

  // Un único signo negativo al inicio.
  final isNegative = text.startsWith('-');
  text = text.replaceAll('-', '');
  if (text.isEmpty) {
    return 0;
  }

  final lastComma = text.lastIndexOf(',');
  final lastDot = text.lastIndexOf('.');

  if (lastComma != -1 && lastDot != -1) {
    if (lastComma > lastDot) {
      // Formato europeo: 1.234,56
      text = text.replaceAll('.', '').replaceAll(',', '.');
    } else {
      // Formato inglés: 1,234.56
      text = text.replaceAll(',', '');
    }
  } else if (lastComma != -1) {
    final parts = text.split(',');
    // Si hay varios separadores o el último grupo tiene 3 dígitos,
    // se interpreta como separador de miles (5,000).
    if (parts.length > 2 || (parts.length == 2 && parts.last.length == 3)) {
      text = text.replaceAll(',', '');
    } else {
      text = text.replaceAll(',', '.');
    }
  }

  final value = double.tryParse(text);
  if (value == null) {
    return 0;
  }
  return isNegative ? -value : value;
}

/// Redondea un valor monetario a dos decimales para evitar errores de
/// precisión al sumar/restar saldos con `double`.
double roundMoney(double value) => (value * 100).roundToDouble() / 100;
