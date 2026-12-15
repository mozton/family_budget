import 'package:drift/native.dart';
import 'package:family_budget/core/database/app_database.dart';
import 'package:family_budget/features/finance/accounts/data/datasources/account_local_datasource_impl.dart';
import 'package:family_budget/features/finance/accounts/domain/entities/account_entity.dart';
import 'package:family_budget/features/finance/categories/data/datasources/category_local_datasource_impl.dart';
import 'package:family_budget/features/finance/categories/domain/entities/category_entity.dart';
import 'package:family_budget/features/finance/categories/domain/repositories/category_reposiroty.dart';
import 'package:family_budget/features/finance/categories/domain/usercases/delete_category.dart';
import 'package:family_budget/features/finance/categories/domain/usercases/get_category.dart';
import 'package:family_budget/features/finance/categories/domain/usercases/save_category.dart';
import 'package:family_budget/features/finance/categories/domain/usercases/update_category.dart';
import 'package:family_budget/features/finance/categories/presentation/bloc/category_bloc.dart';
import 'package:family_budget/features/finance/categories/presentation/bloc/category_state.dart';
import 'package:family_budget/features/finance/categories/presentation/bloc/category_event.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

const _vaultId = 'vault-1';

AccountEntity _account({
  required String remoteId,
  required bool isPrivate,
  required String ownerId,
}) {
  return AccountEntity(
    id: '',
    remoteId: remoteId,
    name: remoteId,
    icon: const IconData(0xe000),
    color: const Color(0xFF000000),
    type: AccountType.cash,
    balance: 100,
    isPrivate: isPrivate,
    ownerId: ownerId,
    vaultId: _vaultId,
  );
}

CategoryEntity _category({
  required String remoteId,
  required bool isPrivate,
  required String ownerId,
}) {
  return CategoryEntity(
    id: '',
    remoteId: remoteId,
    name: remoteId,
    icon: const IconData(0xe000),
    color: const Color(0xFF000000),
    type: CategoryType.expense,
    currentAmount: 0,
    targetAmount: 0,
    isPrivate: isPrivate,
    ownerId: ownerId,
    vaultId: _vaultId,
  );
}

void main() {
  late AppDatabase database;

  setUp(() {
    database = AppDatabase.forTesting(NativeDatabase.memory());
  });

  tearDown(() async => database.close());

  test('las cuentas privadas de otra persona no se muestran', () async {
    final local = AccountLocalDataSourceImpl(
      database: database,
      vaultId: _vaultId,
      userId: 'user-1',
    );

    await local.saveAccount(
      _account(remoteId: 'shared', isPrivate: false, ownerId: 'user-2'),
    );
    await local.saveAccount(
      _account(remoteId: 'mine', isPrivate: true, ownerId: 'user-1'),
    );
    await local.saveAccount(
      _account(remoteId: 'theirs', isPrivate: true, ownerId: 'user-2'),
    );

    final visible = (await local.getAccounts())
        .map((account) => account.remoteId)
        .toSet();

    expect(visible, contains('shared'));
    expect(visible, contains('mine'));
    expect(visible, isNot(contains('theirs')));
  });

  test('las categorías privadas de otra persona no se muestran', () async {
    final local = CategoryLocalDataSourceImpl(
      database: database,
      vaultId: _vaultId,
      userId: 'user-1',
    );

    await local.saveCategory(
      _category(remoteId: 'shared', isPrivate: false, ownerId: 'user-2'),
    );
    await local.saveCategory(
      _category(remoteId: 'mine', isPrivate: true, ownerId: 'user-1'),
    );
    await local.saveCategory(
      _category(remoteId: 'theirs', isPrivate: true, ownerId: 'user-2'),
    );

    final visible = (await local.getCategories())
        .map((category) => category.remoteId)
        .toSet();

    expect(visible, contains('shared'));
    expect(visible, contains('mine'));
    expect(visible, isNot(contains('theirs')));
  });

  test('crear una categoría privada la guarda como privada del dueño', () async {
    final repository = _FakeCategoryRepository();
    final bloc = CategoryBloc(
      CategoryState(),
      SaveCategory(repository),
      GetCategories(repository),
      DeleteCategory(repository),
      UpdateCategory(repository),
      vaultId: _vaultId,
      ownerId: 'user-1',
    );
    addTearDown(bloc.close);

    bloc.add(
      CreateCategory(
        name: 'Regalos',
        icon: const IconData(0xe000),
        type: 'expense',
        color: const Color(0xFF7C3AED),
        currentAmount: 0,
        targetAmount: 1000,
        remoteId: 'cat-1',
        vaultId: _vaultId,
        isPrivate: true,
      ),
    );
    await Future<void>.delayed(const Duration(milliseconds: 20));

    expect(repository.saved, hasLength(1));
    expect(repository.saved.single.isPrivate, isTrue);
    expect(repository.saved.single.ownerId, 'user-1');
  });
}

class _FakeCategoryRepository implements CategoryRepository {
  final List<CategoryEntity> saved = [];

  @override
  Future<List<CategoryEntity>> getCategories() async => List.of(saved);

  @override
  Future<void> saveCategory(CategoryEntity category) async {
    saved.add(category);
  }

  @override
  Future<void> deleteCategory(String id) async {}

  @override
  Future<CategoryEntity> updateCategory(CategoryEntity category) async =>
      category;
}
