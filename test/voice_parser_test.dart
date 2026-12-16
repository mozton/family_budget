import 'package:family_budget/features/finance/transactions/domain/voice/voice_parser.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const parser = VoiceParser();
  const expenseCategories = ['Comida', 'Transporte', 'Salud'];
  const incomeCategories = ['Salario', 'Negocio'];
  const accounts = ['Banco', 'Efectivo', 'Lafise', 'Tarjeta Visa'];

  VoiceParsedCommand parse(String text) => parser.parse(
    text,
    expenseCategories: expenseCategories,
    incomeCategories: incomeCategories,
    accounts: accounts,
  );

  test('gasto con cifras, moneda, categoría y cuenta', () {
    final c = parse('gasté 50 pesos en comida en Lafise');
    expect(c.kind, VoiceKind.expense);
    expect(c.amount, 50);
    expect(c.currency, 'DOP');
    expect(c.categoryName, 'Comida');
    expect(c.accountName, 'Lafise');
    expect(c.doubts, isEmpty);
    expect(c.confident, isTrue);
  });

  test('gasto en dólares con número en palabras', () {
    final c = parse('pagué cincuenta dólares en transporte con Cashback');
    // Cashback no está en la lista de cuentas: no se inventa.
    expect(c.kind, VoiceKind.expense);
    expect(c.amount, 50);
    expect(c.currency, 'USD');
    expect(c.categoryName, 'Transporte');
    expect(c.accountName, isNull);
    expect(c.confident, isFalse);
  });

  test('ingreso con «me pagaron» y número en palabras', () {
    final c = parse('me pagaron dos mil quinientos pesos de salario en Banco');
    expect(c.kind, VoiceKind.income);
    expect(c.amount, 2500);
    expect(c.currency, 'DOP');
    expect(c.categoryName, 'Salario');
    expect(c.accountName, 'Banco');
    expect(c.confident, isTrue);
  });

  test('monto compuesto con «con» y cifras decimales', () {
    expect(
      parse(
        'compré mil doscientos con cincuenta pesos en comida en Banco',
      ).amount,
      1200.50,
    );
    expect(parse('gasté 50.50 en Comida en Banco').amount, 50.5);
    expect(parse('gasté 50,50 en Comida en Banco').amount, 50.5);
    expect(parse('gasté 2,000 pesos en Comida en Banco').amount, 2000);
  });

  test('un dólar', () {
    final c = parse('gasté un dólar en Comida en Banco');
    expect(c.amount, 1);
    expect(c.currency, 'USD');
  });

  test('transferencia: origen y destino por preposición', () {
    final c = parse('transferí 100 de Banco a Efectivo');
    expect(c.kind, VoiceKind.transfer);
    expect(c.amount, 100);
    expect(c.accountName, 'Banco');
    expect(c.toAccountName, 'Efectivo');
    expect(c.currency, isNull);
    expect(c.doubts, isEmpty);
  });

  test('transferencia en dólares: desde/hacia', () {
    final c = parse('transferí cien dólares desde Banco hacia Efectivo');
    expect(c.kind, VoiceKind.transfer);
    expect(c.amount, 100);
    expect(c.currency, 'USD');
    expect(c.accountName, 'Banco');
    expect(c.toAccountName, 'Efectivo');
  });

  test('transferencia sin destino se duda', () {
    final c = parse('transferí 100 de Banco');
    expect(c.kind, VoiceKind.transfer);
    expect(c.accountName, 'Banco');
    expect(c.toAccountName, isNull);
    expect(c.doubts, contains('No entendí la cuenta de destino.'));
    expect(c.confident, isFalse);
  });

  test('gasto sin cuenta o sin categoría pide confirmación', () {
    final sinCuenta = parse('gasté 50 en comida');
    expect(sinCuenta.accountName, isNull);
    expect(sinCuenta.doubts, contains('No entendí de qué cuenta.'));
    expect(sinCuenta.confident, isFalse);

    final sinCategoria = parse('gasté 50 en Banco');
    expect(sinCategoria.categoryName, isNull);
    expect(sinCategoria.doubts, contains('No reconocí la categoría.'));
  });

  test('frase sin monto o sin verbo', () {
    final sinMonto = parse('gasté en comida en Banco');
    expect(sinMonto.amount, isNull);
    expect(sinMonto.doubts, contains('No entendí el monto.'));

    final sinVerbo = parse('hola');
    expect(sinVerbo.kind, isNull);
    expect(sinVerbo.amount, isNull);
    expect(sinVerbo.confident, isFalse);
  });

  test('mezcla de gasto e ingreso se marca como duda', () {
    final c = parse(
      'gasté 50 en comida en Banco y recibí 20 de Salario en Banco',
    );
    expect(c.doubts, contains('La frase mezcla gasto e ingreso.'));
    expect(c.confident, isFalse);
  });

  test('la nota conserva lo que sobra', () {
    final c = parse('gasté 50 pesos en comida en Lafise super del barrio');
    expect(c.note, 'super barrio');
  });

  test('inglés básico', () {
    final c = parse('spent fifty dollars on Comida using Banco');
    // Las preposiciones inglesas no están en las listas: cuenta por nombre.
    expect(c.kind, VoiceKind.expense);
    expect(c.amount, 50);
    expect(c.currency, 'USD');
    expect(c.accountName, 'Banco');
  });
}
