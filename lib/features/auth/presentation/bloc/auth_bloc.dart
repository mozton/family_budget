import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:family_budget/features/auth/domain/entities/app_user.dart';
import 'package:family_budget/features/auth/domain/repositories/auth_repository.dart';
import 'package:family_budget/features/auth/presentation/bloc/auth_event.dart';
import 'package:family_budget/features/auth/presentation/bloc/auth_state.dart';

class AuthBloc extends Bloc<AuthEvent, AuthState> {
  final AuthRepository repository;

  AuthBloc(this.repository) : super(const AuthState()) {
    on<AuthStarted>(_onStarted);
    on<AuthSignInRequested>(_onSignIn);
    on<AuthRegisterRequested>(_onRegister);
    on<AuthSignOutRequested>(_onSignOut);
    on<AuthPasswordResetRequested>(_onPasswordReset);
    on<AuthErrorCleared>(_onErrorCleared);
  }

  Future<void> _onStarted(AuthStarted event, Emitter<AuthState> emit) async {
    emit(
      state.copyWith(
        status: AuthStatus.unknown,
        clearUser: true,
        clearError: true,
        clearInfo: true,
      ),
    );

    await emit.forEach<AppUser?>(
      repository.authStateChanges(),
      onData: (user) {
        if (user == null) {
          return const AuthState(status: AuthStatus.unauthenticated);
        }
        return AuthState(status: AuthStatus.authenticated, user: user);
      },
    );
  }

  Future<void> _onSignIn(
    AuthSignInRequested event,
    Emitter<AuthState> emit,
  ) async {
    emit(state.copyWith(isSubmitting: true, clearError: true, clearInfo: true));

    try {
      await repository.signIn(email: event.email, password: event.password);
      // El cambio de estado lo emite authStateChanges() del repositorio.
    } on AuthException catch (e) {
      emit(state.copyWith(isSubmitting: false, errorMessage: e.message));
    } catch (_) {
      emit(
        state.copyWith(
          isSubmitting: false,
          errorMessage: 'No se pudo iniciar sesión. Inténtalo de nuevo.',
        ),
      );
    }
  }

  Future<void> _onRegister(
    AuthRegisterRequested event,
    Emitter<AuthState> emit,
  ) async {
    emit(state.copyWith(isSubmitting: true, clearError: true, clearInfo: true));

    try {
      await repository.register(email: event.email, password: event.password);
      // Completamos el perfil y enviamos verificación sin bloquear el acceso.
      try {
        await repository.updateDisplayName(event.name);
        await repository.sendEmailVerification();
      } catch (_) {
        // El usuario ya fue creado; el nombre se puede completar después.
      }
    } on AuthException catch (e) {
      emit(state.copyWith(isSubmitting: false, errorMessage: e.message));
    } catch (_) {
      emit(
        state.copyWith(
          isSubmitting: false,
          errorMessage: 'No se pudo crear la cuenta. Inténtalo de nuevo.',
        ),
      );
    }
  }

  Future<void> _onSignOut(
    AuthSignOutRequested event,
    Emitter<AuthState> emit,
  ) async {
    emit(state.copyWith(isSubmitting: true, clearError: true, clearInfo: true));
    try {
      await repository.signOut();
      // authStateChanges() emitirá null y AuthGate mostrará el login.
    } on AuthException catch (e) {
      emit(state.copyWith(isSubmitting: false, errorMessage: e.message));
    }
  }

  Future<void> _onPasswordReset(
    AuthPasswordResetRequested event,
    Emitter<AuthState> emit,
  ) async {
    emit(state.copyWith(isSubmitting: true, clearError: true, clearInfo: true));

    try {
      await repository.sendPasswordResetEmail(event.email);
      emit(
        state.copyWith(
          isSubmitting: false,
          infoMessage:
              'Te enviamos un correo con las instrucciones para recuperar tu contraseña.',
        ),
      );
    } on AuthException catch (e) {
      emit(state.copyWith(isSubmitting: false, errorMessage: e.message));
    } catch (_) {
      emit(
        state.copyWith(
          isSubmitting: false,
          errorMessage: 'No se pudo enviar el correo. Inténtalo de nuevo.',
        ),
      );
    }
  }

  void _onErrorCleared(AuthErrorCleared event, Emitter<AuthState> emit) {
    emit(state.copyWith(clearError: true));
  }
}
