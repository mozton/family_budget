import 'package:family_budget/features/finance/accounts/presentation/bloc/account_event.dart';
import 'package:family_budget/features/finance/accounts/presentation/bloc/account_state.dart';
import 'package:family_budget/features/finance/accounts/domain/entities/account_entity.dart';
import 'package:family_budget/features/finance/accounts/domain/usecases/get_accounts.dart';
import 'package:family_budget/features/finance/accounts/domain/usecases/save_account.dart';
import 'package:family_budget/features/finance/accounts/domain/usecases/update_account.dart';
import 'package:family_budget/features/finance/accounts/domain/usecases/delete_account.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:uuid/uuid.dart';

class AccountBloc extends Bloc<AccountEvent, AccountState> {
  final GetAccountsUseCase getAccountsUseCase;
  final SaveAccountUseCase saveAccountUseCase;
  final UpdateAccountUseCase updateAccountUseCase;
  final DeleteAccountUseCase deleteAccountUseCase;
  final String vaultId;
  final String ownerId;

  AccountBloc({
    required this.getAccountsUseCase,
    required this.saveAccountUseCase,
    required this.updateAccountUseCase,
    required this.deleteAccountUseCase,
    this.vaultId = '',
    this.ownerId = 'zamir_uid',
  }) : super(const AccountState()) {
    on<LoadAccountsEvent>(_onGetAccounts);
    on<CreateAccountEvent>(_onCreateAccount);
    on<UpdateAccountEvent>(_onUpdateAccount);
    on<DeleteAccountEvent>(_onDeleteAccount);
    on<SelectAccountEvent>(_onSelectAccount);
    on<SelectToAccountEven>(_onSelectToAccount);
  }

  Future<void> _onGetAccounts(
    LoadAccountsEvent event,
    Emitter<AccountState> emit,
  ) async {
    emit(state.copyWith(isLoading: true, error: null));
    try {
      final accounts = await getAccountsUseCase.call();
      emit(state.copyWith(accounts: accounts, isLoading: false));
    } catch (e) {
      emit(
        state.copyWith(
          isLoading: false,
          error: "Error al cargar cuentas: ${e.toString()}",
        ),
      );
    }
  }

  Future<void> _onCreateAccount(
    CreateAccountEvent event,
    Emitter<AccountState> emit,
  ) async {
    emit(state.copyWith(isLoading: true, error: null));
    try {
      final accountToSave = AccountEntity(
        id: event.account.id,
        // Conservamos el remoteId generado por la pantalla; solo creamos uno
        // nuevo si por alguna razón llegó vacío.
        remoteId: event.account.remoteId.isNotEmpty
            ? event.account.remoteId
            : const Uuid().v4(),
        name: event.account.name,
        type: event.account.type,
        balance: event.account.balance,
        isPrivate: event.account.isPrivate,
        ownerId: event.account.ownerId.isNotEmpty
            ? event.account.ownerId
            : ownerId,
        icon: event.account.icon,
        color: event.account.color,
        vaultId: event.account.vaultId?.isNotEmpty == true
            ? event.account.vaultId
            : (vaultId.isNotEmpty ? vaultId : null),
      );

      await saveAccountUseCase.call(accountToSave);

      // Recargamos la lista automáticamente
      add(LoadAccountsEvent());
    } catch (e, st) {
      print(' Error al crear cuenta: $e\n$st');
      emit(
        state.copyWith(
          isLoading: false,
          error: "Error al crear cuenta: ${e.toString()}",
        ),
      );
    }
  }

  Future<void> _onUpdateAccount(
    UpdateAccountEvent event,
    Emitter<AccountState> emit,
  ) async {
    emit(state.copyWith(isLoading: true, error: null));
    try {
      await updateAccountUseCase.call(event.account);
      add(LoadAccountsEvent());
    } catch (e) {
      emit(
        state.copyWith(
          isLoading: false,
          error: "Error al actualizar cuenta: ${e.toString()}",
        ),
      );
    }
  }

  Future<void> _onDeleteAccount(
    DeleteAccountEvent event,
    Emitter<AccountState> emit,
  ) async {
    emit(state.copyWith(isLoading: true, error: null));
    try {
      await deleteAccountUseCase.call(event.accountRemoteId);
      add(LoadAccountsEvent());
    } catch (e) {
      emit(
        state.copyWith(
          isLoading: false,
          error: "Error al eliminar cuenta: ${e.toString()}",
        ),
      );
    }
  }

  void _onSelectAccount(SelectAccountEvent event, Emitter<AccountState> emit) {
    emit(state.copyWith(selectAcount: event.accountName));
  }

  void _onSelectToAccount(
    SelectToAccountEven event,
    Emitter<AccountState> emit,
  ) {
    emit(state.copyWith(selectToAccount: event.toAccountName));
  }
}
