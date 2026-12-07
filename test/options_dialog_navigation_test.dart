import 'package:family_budget/core/router/finance_routes.dart';
import 'package:family_budget/features/finance/categories/domain/entities/category_entity.dart';
import 'package:family_budget/features/finance/categories/domain/repositories/category_reposiroty.dart';
import 'package:family_budget/features/finance/categories/domain/usercases/delete_category.dart';
import 'package:family_budget/features/finance/categories/domain/usercases/get_category.dart';
import 'package:family_budget/features/finance/categories/domain/usercases/save_category.dart';
import 'package:family_budget/features/finance/categories/domain/usercases/update_category.dart';
import 'package:family_budget/features/finance/categories/presentation/bloc/category_bloc.dart';
import 'package:family_budget/features/finance/categories/presentation/bloc/category_state.dart';
import 'package:family_budget/features/finance/categories/presentation/screens/edit_category_screen.dart';
import 'package:family_budget/features/finance/categories/presentation/utils/categories_dialogs.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';

class _RepoFake implements CategoryRepository {
  @override
  Future<List<CategoryEntity>> getCategories() async => [];
  @override
  Future<void> saveCategory(CategoryEntity category) async {}
  @override
  Future<void> deleteCategory(String name) async {}
  @override
  Future<CategoryEntity> updateCategory(CategoryEntity category) async =>
      category;
}

/// Observador que cuenta pushes y pops: es la única forma fiable de detectar
/// un pop de más (que cerraba la pantalla de origen).
class _Observer extends NavigatorObserver {
  int pushes = 0;
  int pops = 0;

  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) {
    pushes++;
  }

  @override
  void didPop(Route<dynamic> route, Route<dynamic>? previousRoute) {
    pops++;
  }
}

void main() {
  testWidgets('Editar en el diálogo de categoría solo cierra el diálogo, '
      'no la pantalla de origen', (tester) async {
    final observer = _Observer();
    final repo = _RepoFake();
    final bloc = CategoryBloc(
      CategoryState(),
      SaveCategory(repo),
      GetCategories(repo),
      DeleteCategory(repo),
      UpdateCategory(repo),
    );
    addTearDown(bloc.close);

    final categoria = CategoryEntity(
      id: '1',
      remoteId: 'cat-1',
      name: 'Comida',
      icon: Icons.restaurant,
      color: const Color(0xFF9333EA),
      type: CategoryType.expense,
      currentAmount: 0,
      targetAmount: 500,
      ownerId: 'u1',
      vaultId: 'v1',
    );

    // Igual que en la app: los BLoC viven por encima del Navigator.
    await tester.pumpWidget(
      BlocProvider<CategoryBloc>.value(
        value: bloc,
        child: MaterialApp(
          navigatorObservers: [observer],
          onGenerateRoute: (settings) {
            if (settings.name == Navigator.defaultRouteName) {
              return MaterialPageRoute<void>(
                builder: (context) => Scaffold(
                  body: Center(
                    child: ElevatedButton(
                      onPressed: () =>
                          showCategoryOptionsDialog(context, categoria),
                      child: const Text('ABRIR'),
                    ),
                  ),
                ),
              );
            }
            return generateFinanceRoute(settings);
          },
        ),
      ),
    );

    await tester.tap(find.text('ABRIR'));
    await tester.pumpAndSettle();
    expect(find.text('Editar'), findsOneWidget);

    final popsAntes = observer.pops;
    await tester.tap(find.text('Editar'));
    await tester.pumpAndSettle();

    // Se abre la pantalla de edición...
    expect(find.byType(EditCategoryScreen), findsOneWidget);
    // ...y solo se cerró el diálogo (un único pop). Con el doble pop anterior
    // se cerraban dos rutas y la pantalla de origen desaparecía.
    expect(
      observer.pops - popsAntes,
      1,
      reason: 'el diálogo debe cerrarse una sola vez',
    );
  });
}
