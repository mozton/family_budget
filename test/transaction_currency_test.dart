import 'package:drift/drift.dart' hide isNotNull, isNull;
import 'package:drift/native.dart';
import 'package:family_budget/core/database/app_database.dart';
import 'package:family_budget/features/finance/accounts/domain/entities/account_entity.dart';
import 'package:family_budget/features/finance/accounts/presentation/widgets/account_item.dart';
import 'package:family_budget/features/finance/transactions/data/datasources/transaction_local_datasource_impl.dart';
import 'package:family_budget/features/finance/transactions/data/models/transaction_firebase_mapper.dart';
import 'package:family_budget/features/finance/transactions/domain/entities/expense_entity.dart';
import 'package:family_budget/features/finance/transactions/domain/entities/transfer_entity.dart';
import 'package:family_budget/features/finance/transactions/presentation/widgets/textfield_amount_input.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

const _vaultId = 'vault-1';
const _userId = 'user-1';
const _dopAccount = 'account-dop';
const _dopAccount2 = 'account-dop-2';
const _usdAccount = 'account-usd';

void main() {
  late AppDatabase database;
  late TransactionLocalDataSourceImpl dataSource;
  double rate = 62.0;

  setUp(() async {
    rate = 62.0;
    database = AppDatabase.forTesting(NativeDatabase.memory());
    dataSource = TransactionLocalDataSourceImpl(
      database: database,
      vaultId: _vaultId,
      userId: _userId,
      usdToDop: () => rate,
    );

    final now = DateTime(2026, 12, 14, 9);
    // Cada cuenta tiene saldo en pesos y en dólares.
    for (final entry in [
      (_dopAccount, 'Banco', 'DOP', 10000.0, 0.0),
      (_dopAccount2, 'Efectivo', 'DOP', 500.0, 0.0),
      (_usdAccount, 'Dólares', 'USD', 0.0, 300.0),
    ]) {
      await database.into(database.accounts).insert(
        AccountsCompanion.insert(
          remoteId: Value(entry.$1),
          name: entry.$2,
          iconCodePoint: 0xe000,
          colorValue: 0xFF000000,
          type: 1,
          balance: Value(entry.$4),
          usdBalance: Value(entry.$5),
          currency: Value(entry.$3),
          ownerId: _userId,
          vaultId: const Value(_vaultId),
          date: now,
        ),
      );
    }
  });

  tearDown(() async => database.close());

  ExpenseEntity gasto({
    required String remoteId,
    required String accountId,
    double amount = 50,
    String currency = 'DOP',
  }) {
    return ExpenseEntity(
      id: '',
      remoteId: remoteId,
      amount: amount,
      note: 'gasto',
      date: DateTime(2026, 12, 14, 10),
      isPrivate: false,
      ownerId: _userId,
      vaultId: _vaultId,
      accountId: accountId,
      categoryId: '',
      currency: currency,
    );
  }

  test('un gasto en dólares queda sellado en USD con la tasa', () async {
    await dataSource.saveTransaction(
      gasto(remoteId: 'tx-usd', accountId: _usdAccount, currency: 'USD'),
    );

    final row = await database.select(database.transactions).getSingle();
    expect(row.currency, 'USD');
    expect(row.fxRate, 62.0);
    expect(row.fxDate, isNotNull);

    // Baja el saldo en dólares de la cuenta (300 USD - 50 USD); el saldo en
    // pesos no se toca.
    final account = await (database.select(database.accounts)
          ..where((a) => a.remoteId.equals(_usdAccount)))
        .getSingle();
    expect(account.usdBalance, 250.0);
    expect(account.balance, 0.0);

    // El saldo en pesos de la otra cuenta está intacto.
    final dop = await (database.select(database.accounts)
          ..where((a) => a.remoteId.equals(_dopAccount)))
        .getSingle();
    expect(dop.balance, 10000.0);
  });

  test('un gasto en pesos queda con tasa 1 y sin fecha de tasa', () async {
    await dataSource.saveTransaction(
      gasto(remoteId: 'tx-dop', accountId: _dopAccount),
    );

    final row = await database.select(database.transactions).getSingle();
    expect(row.currency, 'DOP');
    expect(row.fxRate, 1.0);
    expect(row.fxDate, isNull);
  });

  test('editar un gasto en dólares conserva la tasa original', () async {
    final original = gasto(
      remoteId: 'tx-usd',
      accountId: _usdAccount,
      currency: 'USD',
    );
    await dataSource.saveTransaction(original);
    final stored = await database.select(database.transactions).getSingle();

    // Cambia la tasa del día y se edita el importe con la tasa ya congelada.
    rate = 70.0;
    final edited = original.copyWith(
      amount: 80,
      currency: stored.currency,
      fxRate: stored.fxRate,
      fxDate: stored.fxDate == null ? null : DateTime.fromMillisecondsSinceEpoch(stored.fxDate!),
    );
    await dataSource.updateTransaction(edited);

    final row = await database.select(database.transactions).getSingle();
    expect(row.amount, 80);
    expect(row.currency, 'USD');
    expect(row.fxRate, 62.0, reason: 'no debe adoptar la tasa de hoy');
    final account = await (database.select(database.accounts)
          ..where((a) => a.remoteId.equals(_usdAccount)))
        .getSingle();
    expect(account.usdBalance, 220.0);
  });

  test('una transferencia entre monedas mueve cada cuenta en su moneda',
      () async {
    // 6 200 pesos → 100 dólares con la tasa 62.
    await dataSource.saveTransaction(
      TransferEntity(
        id: '',
        remoteId: 'tx-cross',
        amount: 6200,
        toAmount: 100,
        note: 'cambiar dólares',
        date: DateTime(2026, 12, 14, 11),
        isPrivate: false,
        ownerId: _userId,
        vaultId: _vaultId,
        fromAccountId: _dopAccount,
        toAccountId: _usdAccount,
      ),
    );

    final row = await database.select(database.transactions).getSingle();
    expect(row.currency, 'DOP');
    expect(row.fxRate, 62.0);
    expect(row.fxDate, isNotNull);
    expect(row.toAmount, 100.0);

    final dop = await (database.select(database.accounts)
          ..where((a) => a.remoteId.equals(_dopAccount)))
        .getSingle();
    final usd = await (database.select(database.accounts)
          ..where((a) => a.remoteId.equals(_usdAccount)))
        .getSingle();
    expect(dop.balance, 3800.0);
    expect(usd.usdBalance, 400.0);
    expect(usd.balance, 0.0);
  });

  test('cambiar de moneda dentro de la misma cuenta mueve sus dos saldos',
      () async {
    // Comprar dólares con los pesos de la misma cuenta: 6 200 DOP → 100 USD.
    await dataSource.saveTransaction(
      TransferEntity(
        id: '',
        remoteId: 'tx-convert',
        amount: 6200,
        toAmount: 100,
        note: 'comprar dólares',
        date: DateTime(2026, 12, 14, 11),
        isPrivate: false,
        ownerId: _userId,
        vaultId: _vaultId,
        fromAccountId: _dopAccount,
        toAccountId: _dopAccount,
      ),
    );

    final row = await database.select(database.transactions).getSingle();
    expect(row.currency, 'DOP');
    expect(row.toAmount, 100.0);
    expect(row.fxRate, 62.0);

    final account = await (database.select(database.accounts)
          ..where((a) => a.remoteId.equals(_dopAccount)))
        .getSingle();
    expect(account.balance, 3800.0);
    expect(account.usdBalance, 100.0);
  });

  test('la misma cuenta sin cambio de moneda se rechaza', () async {
    await expectLater(
      dataSource.saveTransaction(
        TransferEntity(
          id: '',
          remoteId: 'tx-same-account',
          amount: 100,
          note: 'misma cuenta',
          date: DateTime(2026, 12, 14, 11),
          isPrivate: false,
          ownerId: _userId,
          vaultId: _vaultId,
          fromAccountId: _dopAccount,
          toAccountId: _dopAccount,
        ),
      ),
      throwsA(
        predicate(
          (error) => error.toString().contains('deben ser diferentes'),
          'aviso de cuentas iguales',
        ),
      ),
    );

    expect(await database.select(database.transactions).get(), isEmpty);
  });

  test('una transferencia en la misma moneda no guarda toAmount', () async {
    await dataSource.saveTransaction(
      TransferEntity(
        id: '',
        remoteId: 'tx-same',
        amount: 100,
        note: 'entre cuentas en pesos',
        date: DateTime(2026, 12, 14, 11),
        isPrivate: false,
        ownerId: _userId,
        vaultId: _vaultId,
        fromAccountId: _dopAccount,
        toAccountId: _dopAccount2,
      ),
    );

    final row = await database.select(database.transactions).getSingle();
    expect(row.toAmount, isNull, reason: 'misma moneda: no hay monto de destino');
    expect(row.currency, 'DOP');
    final bank = await (database.select(database.accounts)
          ..where((a) => a.remoteId.equals(_dopAccount)))
        .getSingle();
    final cash = await (database.select(database.accounts)
          ..where((a) => a.remoteId.equals(_dopAccount2)))
        .getSingle();
    expect(bank.balance, 9900.0);
    expect(cash.balance, 600.0);
    // Los saldos en dólares no se mueven en una transferencia en pesos.
    expect(bank.usdBalance, 0.0);
    expect(cash.usdBalance, 0.0);
  });

  test('editar entre monedas conserva el monto de destino', () async {
    await dataSource.saveTransaction(
      TransferEntity(
        id: '',
        remoteId: 'tx-cross-edit',
        amount: 6200,
        toAmount: 100,
        note: 'cambiar',
        date: DateTime(2026, 12, 14, 11),
        isPrivate: false,
        ownerId: _userId,
        vaultId: _vaultId,
        fromAccountId: _dopAccount,
        toAccountId: _usdAccount,
      ),
    );
    final stored = await database.select(database.transactions).getSingle();

    final edited = TransferEntity(
      id: '',
      remoteId: 'tx-cross-edit',
      amount: 3100,
      toAmount: 50,
      note: 'cambiar',
      date: DateTime(2026, 12, 14, 11),
      isPrivate: false,
      ownerId: _userId,
      vaultId: _vaultId,
      fromAccountId: _dopAccount,
      toAccountId: _usdAccount,
      currency: stored.currency,
      fxRate: stored.fxRate,
      fxDate: stored.fxDate == null
          ? null
          : DateTime.fromMillisecondsSinceEpoch(stored.fxDate!),
    );
    await dataSource.updateTransaction(edited);

    final row = await database.select(database.transactions).getSingle();
    expect(row.amount, 3100);
    expect(row.toAmount, 50);
    expect(row.fxRate, 62.0);
    final usd = await (database.select(database.accounts)
          ..where((a) => a.remoteId.equals(_usdAccount)))
        .getSingle();
    expect(usd.usdBalance, 350.0);
  });

  test('el mapper de Firestore conserva moneda, tasa y fecha de tasa', () {
    final expense = ExpenseEntity(
      id: '',
      remoteId: 'tx-1',
      amount: 50,
      note: 'gasto en dólares',
      date: DateTime(2026, 12, 14),
      isPrivate: false,
      ownerId: _userId,
      vaultId: _vaultId,
      accountId: _usdAccount,
      categoryId: '',
      currency: 'USD',
      fxRate: 62.35,
      fxDate: DateTime.utc(2026, 12, 14, 9),
    );

    final map = expense.toFirebaseMap(_vaultId, _userId);
    expect(map['currency'], 'USD');
    expect(map['fxRate'], 62.35);
    expect(map['fxDate'], isNotNull);

    final back = TransactionFirebaseMapper.fromFirebaseMap(map, 'tx-1');
    expect(back.currency, 'USD');
    expect(back.fxRate, 62.35);
    expect(back.fxDate, isNotNull);

    // Un documento antiguo sin los campos se interpreta como pesos.
    final old = TransactionFirebaseMapper.fromFirebaseMap(
      {...map}..remove('currency')..remove('fxRate')..remove('fxDate'),
      'tx-1',
    );
    expect(old.currency, 'DOP');
    expect(old.fxRate, 1.0);
    expect(old.fxDate, isNull);
  });

  test('un gasto en USD suma a la categoría su equivalente en DOP',
      () async {
    await database.into(database.categories).insert(
      CategoriesCompanion.insert(
        remoteId: const Value('cat-1'),
        name: 'Comida',
        iconCodePoint: 0xe000,
        colorValue: 0xFF000000,
        type: 1,
        date: DateTime(2026, 12, 14, 9),
        ownerId: _userId,
        vaultId: const Value(_vaultId),
        currentAmount: const Value(0),
      ),
    );

    await dataSource.saveTransaction(
      ExpenseEntity(
        id: '',
        remoteId: 'tx-usd-cat',
        amount: 50,
        note: 'cena',
        date: DateTime(2026, 12, 14, 10),
        isPrivate: false,
        ownerId: _userId,
        vaultId: _vaultId,
        accountId: _usdAccount,
        categoryId: 'cat-1',
        currency: 'USD',
      ),
    );

    final category = await database.select(database.categories).getSingle();
    // El presupuesto de la categoría está en DOP: 50 USD × 62 = 3 100 DOP.
    expect(category.currentAmount, 3100.0);
  });

  testWidgets('la tarjeta de la cuenta muestra solo la moneda pedida', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Row(
            children: [
              AccountItem(
                name: 'Lafise',
                amount: 50,
                currency: 'USD',
                isSelected: false,
                icon: const IconData(0xe000),
                color: Colors.blue,
                onTap: () {},
              ),
            ],
          ),
        ),
      ),
    );

    expect(find.text('Lafise'), findsOneWidget);
    expect(find.text('USD 50'), findsOneWidget);
    expect(find.textContaining('DOP'), findsNothing);
  });

  testWidgets('el campo de monto muestra la moneda del formulario', (
    tester,
  ) async {
    final controller = TextEditingController();
    addTearDown(controller.dispose);

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: TextfieldAmountInput(
            color: Colors.red,
            controller: controller,
            currency: 'USD',
          ),
        ),
      ),
    );

    expect(find.text('MONTO'), findsOneWidget);
    expect(find.text('USD'), findsOneWidget);
    expect(find.text('DOP'), findsNothing);
  });

  test('AccountEntity por defecto está en DOP y sin saldo en dólares', () {
    const account = AccountEntity(
      id: '',
      remoteId: 'a',
      name: 'Cuenta',
      icon: IconData(0xe000),
      color: Color(0xFF000000),
      type: AccountType.bank,
      balance: 0,
      isPrivate: false,
      ownerId: _userId,
    );
    expect(account.currency, 'DOP');
    expect(account.usdBalance, 0);
  });
}
