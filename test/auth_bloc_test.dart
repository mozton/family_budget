import 'dart:async';

import 'package:family_budget/features/auth/domain/entities/app_user.dart';
import 'package:family_budget/features/auth/domain/repositories/auth_repository.dart';
import 'package:family_budget/features/auth/presentation/bloc/auth_bloc.dart';
import 'package:family_budget/features/auth/presentation/bloc/auth_event.dart';
import 'package:family_budget/features/auth/presentation/bloc/auth_state.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late _FakeAuthRepository repository;
  late AuthBloc bloc;

  setUp(() {
    repository = _FakeAuthRepository();
    bloc = AuthBloc(repository);
  });

  tearDown(() async {
    await bloc.close();
    await repository.dispose();
  });

  test(
    'empieza sin sesión y pasa a autenticado cuando Firebase emite usuario',
    () async {
      bloc.add(const AuthStarted());
      await Future<void>.delayed(Duration.zero);

      expect(bloc.state.status, AuthStatus.unknown);

      final authenticated = bloc.stream.firstWhere(
        (state) => state.status == AuthStatus.authenticated,
      );
      repository.emit(const AppUser(uid: 'uid-1', email: 'a@b.com'));
      final state = await authenticated;

      expect(state.user?.uid, 'uid-1');
      expect(state.isAuthenticated, isTrue);
    },
  );

  test('inicia sesión y refleja el usuario autenticado', () async {
    bloc.add(const AuthStarted());
    await Future<void>.delayed(Duration.zero);
    repository.emit(null);
    await bloc.stream.firstWhere(
      (state) => state.status == AuthStatus.unauthenticated,
    );

    final authenticated = bloc.stream.firstWhere(
      (state) => state.isAuthenticated,
    );
    bloc.add(
      const AuthSignInRequested(email: 'pareja@correo.com', password: '123456'),
    );
    final state = await authenticated;

    expect(repository.lastEmail, 'pareja@correo.com');
    expect(state.user?.email, 'pareja@correo.com');
  });

  test('muestra error cuando las credenciales son inválidas', () async {
    repository.signInError = const AuthException(
      'Correo o contraseña incorrectos.',
    );
    bloc.add(const AuthStarted());
    await Future<void>.delayed(Duration.zero);
    repository.emit(null);
    await bloc.stream.firstWhere(
      (state) => state.status == AuthStatus.unauthenticated,
    );

    final failure = bloc.stream.firstWhere(
      (state) => state.errorMessage != null,
    );
    bloc.add(
      const AuthSignInRequested(email: 'pareja@correo.com', password: 'mal'),
    );
    final state = await failure;

    expect(state.errorMessage, 'Correo o contraseña incorrectos.');
    expect(state.isSubmitting, isFalse);
  });

  test('registra, actualiza el nombre y envía verificación', () async {
    bloc.add(const AuthStarted());
    await Future<void>.delayed(Duration.zero);
    repository.emit(null);
    await bloc.stream.firstWhere(
      (state) => state.status == AuthStatus.unauthenticated,
    );

    final authenticated = bloc.stream.firstWhere(
      (state) => state.user?.displayName == 'Zamir',
    );
    bloc.add(
      const AuthRegisterRequested(
        name: 'Zamir',
        email: 'nuevo@correo.com',
        password: '123456',
      ),
    );
    final state = await authenticated;

    expect(repository.registeredEmail, 'nuevo@correo.com');
    expect(repository.updatedDisplayName, 'Zamir');
    expect(repository.verificationSent, isTrue);
    expect(state.user?.displayName, 'Zamir');
  });

  test('cierra sesión y envía correo de recuperación', () async {
    bloc.add(const AuthStarted());
    await Future<void>.delayed(Duration.zero);
    repository.emit(const AppUser(uid: 'uid-1', email: 'a@b.com'));
    await bloc.stream.firstWhere((state) => state.isAuthenticated);

    final signedOut = bloc.stream.firstWhere(
      (state) => state.status == AuthStatus.unauthenticated,
    );
    bloc.add(const AuthSignOutRequested());
    await signedOut;
    expect(repository.signOutCalled, isTrue);

    final reset = bloc.stream.firstWhere((state) => state.infoMessage != null);
    bloc.add(const AuthPasswordResetRequested('a@b.com'));
    final state = await reset;
    expect(repository.resetEmail, 'a@b.com');
    expect(state.infoMessage, isNotNull);
  });
}

class _FakeAuthRepository implements AuthRepository {
  final _controller = StreamController<AppUser?>.broadcast();
  AppUser? _currentUser;

  String? lastEmail;
  String? registeredEmail;
  String? updatedDisplayName;
  String? resetEmail;
  bool verificationSent = false;
  bool signOutCalled = false;
  AuthException? signInError;

  @override
  Stream<AppUser?> authStateChanges() => _controller.stream;

  @override
  AppUser? get currentUser => _currentUser;

  @override
  Future<void> signIn({required String email, required String password}) async {
    lastEmail = email;
    if (signInError != null) {
      throw signInError!;
    }
    _currentUser = AppUser(uid: 'uid-1', email: email);
    _controller.add(_currentUser);
  }

  @override
  Future<void> register({
    required String email,
    required String password,
  }) async {
    registeredEmail = email;
    _currentUser = AppUser(uid: 'uid-1', email: email);
    _controller.add(_currentUser);
  }

  @override
  Future<void> updateDisplayName(String displayName) async {
    updatedDisplayName = displayName;
    _currentUser = AppUser(
      uid: _currentUser?.uid ?? 'uid-1',
      email: _currentUser?.email,
      displayName: displayName,
      emailVerified: _currentUser?.emailVerified ?? false,
    );
    _controller.add(_currentUser);
  }

  @override
  Future<void> sendEmailVerification() async {
    verificationSent = true;
  }

  @override
  Future<void> sendPasswordResetEmail(String email) async {
    resetEmail = email;
  }

  @override
  Future<void> signOut() async {
    signOutCalled = true;
    _currentUser = null;
    _controller.add(null);
  }

  void emit(AppUser? user) {
    _currentUser = user;
    _controller.add(user);
  }

  Future<void> dispose() => _controller.close();
}
