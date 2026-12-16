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
  static const _dashboardRangeKey = 'dashboard_range';
  static const _dashboardChartKey = 'dashboard_chart';

  static const supportedLocaleCodes = ['es', 'en'];
  static const supportedCurrencies = ['DOP', 'USD'];
  static const supportedDashboardRanges = ['week', 'month', 'quarter'];
  static const supportedDashboardCharts = ['bars', 'line'];

  String _localeCode = 'es';
  String _primaryCurrency = 'DOP';
  String _dashboardRange = 'week';
  String _dashboardChart = 'bars';

  String get localeCode => _localeCode;
  Locale get locale => Locale(_localeCode);
  bool get isEnglish => _localeCode == 'en';

  String get primaryCurrency => _primaryCurrency;

  /// Periodo del gráfico de Inicio: 'week' (7 días), 'month' (mes actual) o
  /// 'quarter' (últimos 3 meses).
  String get dashboardRange => _dashboardRange;

  /// Tipo de gráfico de Inicio: 'bars' o 'line'.
  String get dashboardChart => _dashboardChart;

  /// Lee los valores guardados. Se llama en `main()` antes de `runApp`.
  Future<void> load() async {
    final prefs = await SharedPreferences.getInstance();
    final locale = prefs.getString(_localeKey) ?? 'es';
    _localeCode = supportedLocaleCodes.contains(locale) ? locale : 'es';
    final currency = prefs.getString(_primaryCurrencyKey) ?? 'DOP';
    _primaryCurrency = currency == 'USD' ? 'USD' : 'DOP';
    final range = prefs.getString(_dashboardRangeKey) ?? 'week';
    _dashboardRange = supportedDashboardRanges.contains(range) ? range : 'week';
    final chart = prefs.getString(_dashboardChartKey) ?? 'bars';
    _dashboardChart = supportedDashboardCharts.contains(chart) ? chart : 'bars';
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

  Future<void> setDashboardRange(String value) async {
    if (!supportedDashboardRanges.contains(value) || value == _dashboardRange) {
      return;
    }
    _dashboardRange = value;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_dashboardRangeKey, value);
  }

  Future<void> setDashboardChart(String value) async {
    if (!supportedDashboardCharts.contains(value) || value == _dashboardChart) {
      return;
    }
    _dashboardChart = value;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_dashboardChartKey, value);
  }
}
