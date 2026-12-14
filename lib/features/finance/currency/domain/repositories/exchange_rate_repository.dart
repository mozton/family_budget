import 'package:family_budget/features/finance/currency/domain/entities/exchange_rate.dart';

abstract class ExchangeRateRepository {
  /// Tasa USD→DOP vigente.
  ///
  /// Devuelve la manual si el usuario la fijó; si no, la de hoy (API o caché).
  /// Con [forceRefresh] se pide a la API aunque ya haya tasa de hoy.
  /// Devuelve `null` si no hay ninguna tasa conocida (primera ejecución sin red).
  Future<ExchangeRate?> usdToDop({bool forceRefresh = false});

  /// Fija la tasa a mano hasta que se borre. Lanza [ArgumentError] si no es > 0.
  Future<void> setManualRate(double rate);

  /// Vuelve a usar la tasa de la API.
  Future<void> clearManualRate();
}
