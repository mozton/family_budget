import 'dart:convert';

import 'package:family_budget/features/finance/currency/data/repositories/http_exchange_rate_repository.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  http.Response ok(double rate) => http.Response(
    jsonEncode({
      'result': 'success',
      'rates': {'DOP': rate},
    }),
    200,
  );

  test('trae la tasa de la API y la cachea para el resto del día', () async {
    var calls = 0;
    final repository = HttpExchangeRateRepository(
      client: MockClient((_) async {
        calls++;
        return ok(62.35);
      }),
      clock: () => DateTime(2026, 12, 14, 9),
    );

    final first = await repository.usdToDop();
    expect(first?.rate, 62.35);
    expect(first?.source, 'api');

    final second = await repository.usdToDop();
    expect(second?.rate, 62.35);
    expect(calls, 1, reason: 'la tasa del día ya está cacheada');
  });

  test('sin red, con tasa previa, devuelve la última conocida', () async {
    var fail = false;
    final repository = HttpExchangeRateRepository(
      client: MockClient((_) async {
        if (fail) {
          throw Exception('sin red');
        }
        return ok(62.35);
      }),
      clock: () => DateTime(2026, 12, 15, 9),
    );
    await repository.usdToDop();

    // Día siguiente y sin conexión: devuelve la de ayer como cache.
    fail = true;
    final rate = await repository.usdToDop(
      forceRefresh: true,
    );
    expect(rate?.rate, 62.35);
    expect(rate?.source, 'cache');
  });

  test('sin red ni tasa previa devuelve null (no inventa)', () async {
    final repository = HttpExchangeRateRepository(
      client: MockClient((_) async => throw Exception('sin red')),
    );

    expect(await repository.usdToDop(), isNull);
  });

  test('la tasa manual manda y se puede borrar', () async {
    final repository = HttpExchangeRateRepository(
      client: MockClient((_) async => ok(62.35)),
    );

    await repository.setManualRate(58.0);
    final manual = await repository.usdToDop();
    expect(manual?.rate, 58.0);
    expect(manual?.source, 'manual');
    expect(manual?.isManual, isTrue);

    await repository.clearManualRate();
    final api = await repository.usdToDop();
    expect(api?.rate, 62.35);
    expect(api?.source, 'api');
  });

  test('rechaza una tasa manual no positiva', () async {
    final repository = HttpExchangeRateRepository(
      client: MockClient((_) async => ok(62.35)),
    );

    await expectLater(repository.setManualRate(0), throwsArgumentError);
    await expectLater(repository.setManualRate(-5), throwsArgumentError);
  });
}
