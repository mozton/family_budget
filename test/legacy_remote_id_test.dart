import 'package:drift/drift.dart' hide isNotNull, isNull;
import 'package:drift/native.dart';
import 'package:family_budget/core/database/app_database.dart';
import 'package:family_budget/core/database/sync_columns.dart';
import 'package:family_budget/features/finance/accounts/data/datasources/account_local_datasource_impl.dart';
import 'package:family_budget/features/finance/categories/data/datasources/category_local_datasource_impl.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late AppDatabase database;

  setUp(() {
    database = AppDatabase.forTesting(NativeDatabase.memory());
  });

  tearDown(() async => database.close());

  test('una categoría antigua sin remoteId recibe uno y queda pendiente', () async {
    await database
        .into(database.categories)
        .insert(
          CategoriesCompanion.insert(
            name: 'Comida vieja',
            iconCodePoint: 0xe000,
            colorValue: 0xFF000000,
            type: 0,
            date: DateTime(2026, 1, 1),
            ownerId: 'user-1',
            vaultId: const Value('vault-1'),
          ),
        );

    final local = CategoryLocalDataSourceImpl(
      database: database,
      vaultId: 'vault-1',
    );
    final categorias = await local.getCategories();

    expect(categorias, hasLength(1));
    expect(categorias.single.remoteId, isNotEmpty);

    final fila = await database.select(database.categories).getSingle();
    expect(
      fila.remoteId,
      isNotNull,
      reason: 'el id debe quedar guardado, no generarse en cada lectura',
    );
    expect(
      fila.syncStatus,
      SyncStatus.pendingCreate,
      reason: 'sin id remoto nunca se publicaba y quedaba pendiente para siempre',
    );
  });

  test('una cuenta antigua sin remoteId recibe uno y queda pendiente', () async {
    await database
        .into(database.accounts)
        .insert(
          AccountsCompanion.insert(
            name: 'Banco viejo',
            iconCodePoint: 0xe000,
            colorValue: 0xFF000000,
            type: 1,
            date: DateTime(2026, 1, 1),
            ownerId: 'user-1',
            vaultId: const Value('vault-1'),
          ),
        );

    final local = AccountLocalDataSourceImpl(
      database: database,
      vaultId: 'vault-1',
    );
    final cuentas = await local.getAccounts();

    expect(cuentas.single.remoteId, isNotEmpty);
    final fila = await database.select(database.accounts).getSingle();
    expect(fila.syncStatus, SyncStatus.pendingCreate);
  });
}
