import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:family_budget/features/profile/domain/repositories/account_deletion_repository.dart';
import 'package:family_budget/features/profile/domain/usecases/delete_account.dart';
import 'package:family_budget/features/profile/presentation/bloc/delete_account_event.dart';
import 'package:family_budget/features/profile/presentation/bloc/delete_account_state.dart';

class DeleteAccountBloc extends Bloc<DeleteAccountEvent, DeleteAccountState> {
  final DeleteAccount _deleteAccount;

  DeleteAccountBloc(this._deleteAccount) : super(const DeleteAccountState()) {
    on<DeleteAccountRequested>(_onRequested);
  }

  Future<void> _onRequested(
    DeleteAccountRequested event,
    Emitter<DeleteAccountState> emit,
  ) async {
    // La contraseña no se recorta: un espacio puede formar parte de ella.
    if (event.password.isEmpty) {
      emit(state.copyWith(errorMessage: 'Escribe tu contraseña para confirmar.'));
      return;
    }

    emit(
      state.copyWith(isSubmitting: true, completed: false, clearError: true),
    );

    try {
      await _deleteAccount(password: event.password);
      emit(state.copyWith(isSubmitting: false, completed: true));
    } on AccountDeletionException catch (e) {
      emit(state.copyWith(isSubmitting: false, errorMessage: e.message));
    } catch (_) {
      emit(
        state.copyWith(
          isSubmitting: false,
          errorMessage:
              'No se pudo eliminar la cuenta. Revisa tu conexión e '
              'inténtalo de nuevo.',
        ),
      );
    }
  }
}
