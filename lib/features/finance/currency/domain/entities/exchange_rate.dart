/// Tipo de cambio del dólar frente al peso dominicano.
class ExchangeRate {
  /// Moneda base: siempre USD.
  final String base;

  /// Moneda cotizada: siempre DOP.
  final String quote;

  /// Cuántos pesos vale un dólar.
  final double rate;

  final DateTime date;

  /// `api` (traído de la API), `manual` (fijado por el usuario) o `cache`
  /// (último conocido, cuando no hay red).
  final String source;

  const ExchangeRate({
    this.base = 'USD',
    this.quote = 'DOP',
    required this.rate,
    required this.date,
    required this.source,
  });

  bool get isManual => source == 'manual';
  bool get isFresh => source == 'api' || source == 'manual';

  @override
  String toString() => 'ExchangeRate($rate DOP/USD, $source, $date)';
}
