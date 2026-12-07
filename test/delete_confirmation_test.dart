import 'package:drift/native.dart';
import 'package:family_budget/core/database/app_database.dart';
import 'package:family_budget/features/finance/categories/data/datasources/category_local_datasource_impl.dart';
import 'package:family_budget/features/finance/categories/data/repository/category_repository_imp.dart';
import 'package:family_budget/features/finance/categories/domain/entities/category_entity.dart';
import 'package:family_budget/features/finance/categories/domain/usercases/delete_category.dart';
import 'package:family_budget/features/finance/categories/domain/usercases/get_category.dart';
import 'package:family_budget/features/finance/categories/domain/usercases/save_category.dart';
import 'package:family_budget/features/finance/categories/domain/usercases/update_category.dart';
import 'package:family_budget/features/finance/categories/presentation/bloc/category_bloc.dart';
import 'package:family_budget/features/finance/categories/presentation/bloc/category_state.dart';
import 'package:family_budget/features/finance/categories/data/datasources/category_remote_datasource.dart';
import 'package:family_budget/features/finance/sync/data/models/remote_snapshot.dart';
import 'package:family_budget/features/finance/categories/presentation/utils/categories_dialogs.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late AppDatabase database;
  late CategoryLocalDataSourceImpl local;

  setUp(() {
    database = AppDatabase.forTesting(NativeDatabase.memory());
    local = CategoryLocalDataSourceImpl(database: database, vaultId: 'v1');
  });

  tearDown(() async => database.close());

  Future<CategoryBloc> montar(WidgetTester tester) async {
    // Repositorio real sobre la base en memoria: así comprobamos de verdad si
    // la categoría se borró o no.
    final repository = CategoryRepositoryImpl(
      categoryLocalDataSource: local,
      // El remoto no se usa al borrar sólo en local: el repo lo intentará con
      // el outbox, que es lo que probamos aquí.
      categoryRemoteDatasource: _RemoteQueNoSeUsa(),
      vaultId: 'v1',
    );
    final bloc = CategoryBloc(
      CategoryState(),
      SaveCategory(repository),
      GetCategories(repository),
      DeleteCategory(repository),
      UpdateCategory(repository),
      vaultId: 'v1',
    );
    addTearDown(bloc.close);

    await tester.pumpWidget(
      BlocProvider<CategoryBloc>.value(
        value: bloc,
        child: MaterialApp(
          home: Builder(
            builder: (context) => Scaffold(
              body: Center(
                child: ElevatedButton(
                  onPressed: () => showCategoryOptionsDialog(
                    context,
                    CategoryEntity(
                      id: '1',
                      remoteId: 'cat-1',
                      name: 'Comida',
                      icon: Icons.restaurant,
                      color: const Color(0xFF9333EA),
                      type: CategoryType.expense,
                      currentAmount: 0,
                      targetAmount: 100,
                      ownerId: 'u1',
                      vaultId: 'v1',
                    ),
                  ),
                  child: const Text('ABRIR'),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    return bloc;
  }

  testWidgets('eliminar pide confirmación y cancelar no borra nada',
      (tester) async {
    await montar(tester);
    await local.saveCategory(
      CategoryEntity(
        id: '',
        remoteId: 'cat-1',
        name: 'Comida',
        icon: Icons.restaurant,
        color: const Color(0xFF9333EA),
        type: CategoryType.expense,
        currentAmount: 0,
        targetAmount: 100,
        ownerId: 'u1',
        vaultId: 'v1',
      ),
    );

    await tester.tap(find.text('ABRIR'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Eliminar'));
    await tester.pumpAndSettle();

    // Aparece la confirmación.
    expect(find.text('¿Eliminar "Comida"?'), findsOneWidget);

    await tester.tap(find.text('Cancelar'));
    await tester.pumpAndSettle();

    expect(
      await local.getCategories(),
      hasLength(1),
      reason: 'cancelar no debe borrar la categoría',
    );
  });

  testWidgets('confirmar el diálogo borra la categoría', (tester) async {
    await montar(tester);
    await local.saveCategory(
      CategoryEntity(
        id: '',
        remoteId: 'cat-1',
        name: 'Comida',
        icon: Icons.restaurant,
        color: const Color(0xFF9333EA),
        type: CategoryType.expense,
        currentAmount: 0,
        targetAmount: 100,
        ownerId: 'u1',
        vaultId: 'v1',
      ),
    );

    await tester.tap(find.text('ABRIR'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Eliminar'));
    await tester.pumpAndSettle();

    // El botón de confirmar del segundo diálogo.
    await tester.tap(find.widgetWithText(FilledButton, 'Eliminar'));
    await tester.pumpAndSettle();

    expect(
      await local.getCategories(),
      isEmpty,
      reason: 'confirmar debe borrar (soft delete) la categoría',
    );
  });
}

/// El borrado local no necesita el remoto; cualquier llamada es un fallo del
/// test, no algo que debamos permitir en silencio.
class _RemoteQueNoSeUsa implements CategoryRemoteDatasource {
  @override
  Future<RemoteSnapshot<CategoryEntity>> fetchCategories() =>
      throw UnimplementedError();

  @override
  Future<void> upsertCategory(CategoryEntity category) =>
      throw UnimplementedError();
}
