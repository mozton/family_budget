import 'package:intl/intl.dart';

/// Monedas que entiende la app en esta fase.
///
/// La moneda base de la bóveda es el peso dominicano; una cuenta puede estar
/// en dólares. Los importes se guardan siempre en la moneda de la cuenta.
class Currencies {
  Currencies._();

  static const String dop = 'DOP';
  static const String usd = 'USD';

  static const List<String> supported = [dop, usd];

  static String label(String code) {
    switch (code) {
      case usd:
        return 'Dólar estadounidense';
      case dop:
        return 'Peso dominicano';
      default:
        return code;
    }
  }

  static String format(String currency, double amount, {int decimals = 2}) {
    final pattern = decimals == 0 ? '#,##0' : '#,##0.00';
    return '$currency ${NumberFormat(pattern, 'en_US').format(amount)}';
  }
}
