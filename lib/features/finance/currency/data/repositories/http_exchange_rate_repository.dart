import 'dart:convert';

import 'package:family_budget/features/finance/currency/domain/entities/exchange_rate.dart';
import 'package:family_budget/features/finance/currency/domain/repositories/exchange_rate_repository.dart';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

/// Tasa USD→DOP desde una API pública y gratuita (ExchangeRate-API, sin clave).
///
/// La tasa se guarda por fecha: durante el día se reutiliza sin tocar la red.
/// Si no hay conexión se devuelve la última conocida; si el usuario fijó una
/// tasa manual, esa manda hasta que la borre.
class HttpExchangeRateRepository implements ExchangeRateRepository {
  final http.Client client;
  final DateTime Function() clock;

  static const String _endpoint = 'https://open.er-api.com/v6/latest/USD';
  static const _manualRateKey = 'fx_usd_dop_manual_rate';
  static const _rateKey = 'fx_usd_dop_rate';
  static const _dateKey = 'fx_usd_dop_date';
  static const _sourceKey = 'fx_usd_dop_source';

  HttpExchangeRateRepository({http.Client? client, this.clock = DateTime.now})
    : client = client ?? http.Client();

  @override
  Future<ExchangeRate?> usdToDop({bool forceRefresh = false}) async {
    final prefs = await SharedPreferences.getInstance();
    final today = _dayKey(clock());

    // 1. La tasa manual manda.
    final manual = prefs.getDouble(_manualRateKey);
    if (manual != null && manual > 0) {
      return ExchangeRate(
        rate: manual,
        date: clock(),
        source: 'manual',
      );
    }

    // 2. La de hoy ya está en caché: no se toca la red.
    final cachedRate = prefs.getDouble(_rateKey);
    final cachedDate = prefs.getString(_dateKey);
    if (!forceRefresh &&
        cachedRate != null &&
        cachedRate > 0 &&
        cachedDate == today) {
      return ExchangeRate(
        rate: cachedRate,
        date: clock(),
        source: prefs.getString(_sourceKey) ?? 'cache',
      );
    }

    // 3. Preguntar a la API (con timeout corto: nunca bloquea una compra).
    try {
      final response = await client
          .get(Uri.parse(_endpoint))
          .timeout(const Duration(seconds: 6));
      if (response.statusCode == 200) {
        final body = jsonDecode(response.body) as Map<String, dynamic>;
        final rates = body['rates'] as Map<String, dynamic>?;
        final rate = (rates?['DOP'] as num?)?.toDouble();
        if (rate != null && rate > 0) {
          await prefs.setDouble(_rateKey, rate);
          await prefs.setString(_dateKey, today);
          await prefs.setString(_sourceKey, 'api');
          return ExchangeRate(rate: rate, date: clock(), source: 'api');
        }
      }
    } catch (error) {
      debugPrint('Tasa USD→DOP: sin conexión o respuesta inválida ($error)');
    }

    // 4. Última conocida, aunque sea de otro día.
    if (cachedRate != null && cachedRate > 0) {
      return ExchangeRate(rate: cachedRate, date: clock(), source: 'cache');
    }
    return null;
  }

  @override
  Future<void> setManualRate(double rate) async {
    if (rate.isNaN || rate <= 0) {
      throw ArgumentError('La tasa debe ser mayor que cero.');
    }
    final prefs = await SharedPreferences.getInstance();
    await prefs.setDouble(_manualRateKey, rate);
  }

  @override
  Future<void> clearManualRate() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_manualRateKey);
  }

  String _dayKey(DateTime date) {
    final m = date.month.toString().padLeft(2, '0');
    final d = date.day.toString().padLeft(2, '0');
    return '${date.year}-$m-$d';
  }
}
