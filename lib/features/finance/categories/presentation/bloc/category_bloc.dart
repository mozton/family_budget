import 'package:family_budget/features/finance/categories/domain/entities/category_entity.dart';
import 'package:family_budget/features/finance/categories/domain/usercases/get_category.dart';
import 'package:family_budget/features/finance/categories/domain/usercases/save_category.dart';
import 'package:family_budget/features/finance/categories/domain/usercases/delete_category.dart';
import 'package:family_budget/features/finance/categories/domain/usercases/update_category.dart';
import 'package:family_budget/features/finance/categories/presentation/bloc/category_event.dart';
import 'package:family_budget/features/finance/categories/presentation/bloc/category_state.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:uuid/uuid.dart';

class CategoryBloc extends Bloc<CategoryEvent, CategoryState> {
  final SaveCategory usecaseSave;
  final GetCategories usecaseGet;
  final DeleteCategory usecaseDelete;
  final UpdateCategory usecaseUpdate;
  final String vaultId;
  final String ownerId;

  CategoryBloc(
    super.categoryState,
    this.usecaseSave,
    this.usecaseGet,
    this.usecaseDelete,
    this.usecaseUpdate, {
    this.vaultId = '',
    this.ownerId = 'zamir_uid',
  }) {
    on<CreateCategory>((event, emit) async {
      final newName = event.name;
      final newIcon = event.icon;
      final newColor = event.color;
      final newType = event.type;
      final newEstimate = event.targetAmount;
      final newCurrentAmount = event.currentAmount;
      final newRemoteId = event.remoteId;
      final newVault = event.vaultId;

      final newCategory = CategoryEntity(
        name: newName,
        icon: newIcon,
        color: newColor,
        type: CategoryType.values.firstWhere(
          (e) => e.name == newType,
          orElse: () => CategoryType.expense,
        ),
        currentAmount: newCurrentAmount,
        targetAmount: newEstimate,
        id: '', // Drift asigna el id local autoincremental.
        remoteId: newRemoteId.isNotEmpty ? newRemoteId : const Uuid().v4(),
        vaultId: newVault.isNotEmpty ? newVault : vaultId,
        ownerId: ownerId,
        isPrivate: event.isPrivate,
      );
      await usecaseSave.saveCategory(newCategory);
      add(LoadCategoriesEvent());
    });

    on<DeleteCategoryEvent>((event, emit) async {
      await usecaseDelete(event.categoryRemotreId);
      add(LoadCategoriesEvent());
    });

    on<LoadCategoriesEvent>((event, emit) async {
      final categories = await usecaseGet.getCategories();
      emit(CategoryState(categories: categories));
    });

    on<UpdateCategoryEvent>((event, emit) async {
      await usecaseUpdate.updateCategory(event.category);
      add(LoadCategoriesEvent());
    });

    on<SelectedCategoryEvent>((event, emit) {
      emit(state.copyWith(selectedCategory: event.selectCategory));
    });
  }
}
