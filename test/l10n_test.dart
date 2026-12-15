import 'package:family_budget/core/l10n/app_text.dart' as app_text;
import 'package:family_budget/core/l10n/l10n.dart';
import 'package:family_budget/core/settings/app_settings.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await AppSettings.instance.setLocaleCode('es');
    await AppSettings.instance.load();
  });

  tearDown(() async {
    await AppSettings.instance.setLocaleCode('es');
  });

  test('español por defecto y traducción al cambiar a inglés', () async {
    expect(L10n.t('Guardar'), 'Guardar');
    expect(L10n.t('Configuraciones de cuenta'), 'Configuraciones de cuenta');

    await AppSettings.instance.setLocaleCode('en');
    expect(L10n.t('Guardar'), 'Save');
    expect(L10n.t('Configuraciones de cuenta'), 'Account settings');
    // Los rótulos se pintan en mayúsculas; se traducen igual.
    expect(L10n.t('GUARDAR'), 'Save');
    expect(L10n.t('Registrar Gasto'), 'Record Expense');
    expect(L10n.t('REGISTRAR GASTO'), 'Record Expense');
    // Lo que no tiene traducción se queda en español.
    expect(L10n.t('texto inventado sin traducción'), 'texto inventado sin traducción');
  });

  test('el idioma y la moneda principal se guardan en el dispositivo', () async {
    await AppSettings.instance.setLocaleCode('en');
    await AppSettings.instance.setPrimaryCurrency('USD');

    SharedPreferences.setMockInitialValues({
      'app_locale': 'en',
      'app_primary_currency': 'USD',
    });
    await AppSettings.instance.load();
    expect(AppSettings.instance.localeCode, 'en');
    expect(AppSettings.instance.locale, const Locale('en'));
    expect(AppSettings.instance.primaryCurrency, 'USD');

    // Un valor inválido cae a los valores por defecto.
    SharedPreferences.setMockInitialValues({
      'app_locale': 'fr',
      'app_primary_currency': 'EUR',
    });
    await AppSettings.instance.load();
    expect(AppSettings.instance.localeCode, 'es');
    expect(AppSettings.instance.primaryCurrency, 'DOP');
  });

  testWidgets('el Text de la app traduce su contenido en inglés', (
    tester,
  ) async {
    await AppSettings.instance.setLocaleCode('en');
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: app_text.Text('Aún no hay movimientos'),
        ),
      ),
    );
    expect(find.text('No transactions yet'), findsOneWidget);
    expect(find.text('Aún no hay movimientos'), findsNothing);
  });
}
