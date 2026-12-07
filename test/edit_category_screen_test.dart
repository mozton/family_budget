import 'package:family_budget/features/finance/categories/domain/entities/category_entity.dart';
import 'package:family_budget/features/finance/categories/domain/repositories/category_reposiroty.dart';
import 'package:family_budget/features/finance/categories/domain/usercases/delete_category.dart';
import 'package:family_budget/features/finance/categories/domain/usercases/get_category.dart';
import 'package:family_budget/features/finance/categories/domain/usercases/save_category.dart';
import 'package:family_budget/features/finance/categories/domain/usercases/update_category.dart';
import 'package:family_budget/features/finance/categories/presentation/bloc/category_bloc.dart';
import 'package:family_budget/features/finance/categories/presentation/bloc/category_state.dart';
import 'package:family_budget/features/finance/categories/presentation/screens/edit_category_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';

class _FakeCategoryRepository implements CategoryRepository {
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

CategoryEntity _categoria({
  CategoryType? type,
  Color? color,
  double? targetAmount,
}) {
  return CategoryEntity(
    id: '1',
    remoteId: 'cat-1',
    name: 'Comida',
    icon: Icons.restaurant,
    color: color,
    type: type,
    currentAmount: 120,
    targetAmount: targetAmount,
    ownerId: 'user-1',
    vaultId: 'vault-1',
  );
}

Future<void> _montar(WidgetTester tester, CategoryEntity categoria) async {
  final repo = _FakeCategoryRepository();
  final bloc = CategoryBloc(
    CategoryState(),
    SaveCategory(repo),
    GetCategories(repo),
    DeleteCategory(repo),
    UpdateCategory(repo),
  );
  addTearDown(bloc.close);
  await tester.pumpWidget(
    MaterialApp(
      home: BlocProvider<CategoryBloc>.value(
        value: bloc,
        child: EditCategoryScreen(category: categoria),
      ),
    ),
  );
  await tester.pump();
}

void main() {
  testWidgets('abre con una categoría completa', (tester) async {
    await _montar(
      tester,
      _categoria(
        type: CategoryType.expense,
        color: const Color(0xFF9333EA),
        targetAmount: 500,
      ),
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('abre con una categoría sin type, color ni presupuesto '
      '(como la que devuelve Firestore)', (tester) async {
    await _montar(tester, _categoria());
    expect(tester.takeException(), isNull);
  });
}
