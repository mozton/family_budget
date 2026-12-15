import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Preferencias de la app que se guardan en el dispositivo: idioma de la
/// interfaz y moneda principal de visualización / por defecto.
///
/// Es un `ChangeNotifier` para que `MaterialApp` (idioma) y las pantallas
/// (moneda principal) se actualicen al cambiarlas. Los valores también se
/// pueden leer de forma síncrona con [AppSettings.instance].
class AppSettings extends ChangeNotifier {
  AppSettings._();

  static final AppSettings instance = AppSettings._();

  static const _localeKey = 'app_locale';
  static const _primaryCurrencyKey = 'app_primary_currency';

  static const supportedLocaleCodes = ['es', 'en'];
  static const supportedCurrencies = ['DOP', 'USD'];

  String _localeCode = 'es';
  String _primaryCurrency = 'DOP';

  String get localeCode => _localeCode;
  Locale get locale => Locale(_localeCode);
  bool get isEnglish => _localeCode == 'en';

  String get primaryCurrency => _primaryCurrency;

  /// Lee los valores guardados. Se llama en `main()` antes de `runApp`.
  Future<void> load() async {
    final prefs = await SharedPreferences.getInstance();
    final locale = prefs.getString(_localeKey) ?? 'es';
    _localeCode = supportedLocaleCodes.contains(locale) ? locale : 'es';
    final currency = prefs.getString(_primaryCurrencyKey) ?? 'DOP';
    _primaryCurrency = currency == 'USD' ? 'USD' : 'DOP';
    notifyListeners();
  }

  Future<void> setLocaleCode(String code) async {
    if (!supportedLocaleCodes.contains(code) || code == _localeCode) return;
    _localeCode = code;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_localeKey, code);
  }

  Future<void> setPrimaryCurrency(String code) async {
    if (!supportedCurrencies.contains(code) || code == _primaryCurrency) {
      return;
    }
    _primaryCurrency = code;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_primaryCurrencyKey, code);
  }
}
