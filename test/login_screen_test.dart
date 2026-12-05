import 'dart:async';

import 'package:family_budget/features/auth/domain/entities/app_user.dart';
import 'package:family_budget/features/auth/domain/repositories/auth_repository.dart';
import 'package:family_budget/features/auth/presentation/bloc/auth_bloc.dart';
import 'package:family_budget/features/auth/presentation/screens/login_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';

void main() {
  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  testWidgets('Login valida campos y muestra errores de autenticación', (
    tester,
  ) async {
    final repository = _FakeAuthRepository();
    final bloc = AuthBloc(repository);

    await tester.pumpWidget(
      BlocProvider(
        create: (_) => bloc,
        child: const MaterialApp(home: LoginScreen()),
      ),
    );
    await tester.pump();

    expect(find.text('Bienvenido de nuevo'), findsOneWidget);
    expect(find.text('Entrar'), findsOneWidget);

    await tester.tap(find.text('Entrar'));
    await tester.pump();
    expect(find.text('Escribe un correo electrónico válido.'), findsOneWidget);

    repository.signInError = const AuthException('Credenciales inválidas.');
    await tester.enterText(find.byType(TextField).at(0), 'pareja@correo.com');
    await tester.enterText(find.byType(TextField).at(1), '123456');
    await tester.tap(find.text('Entrar'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    expect(find.text('Credenciales inválidas.'), findsOneWidget);
    expect(repository.lastEmail, 'pareja@correo.com');
  });
}

class _FakeAuthRepository implements AuthRepository {
  final _controller = StreamController<AppUser?>.broadcast();
  AppUser? _currentUser;
  String? lastEmail;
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
  }) async {}

  @override
  Future<void> updateDisplayName(String displayName) async {}

  @override
  Future<void> sendEmailVerification() async {}

  @override
  Future<void> sendPasswordResetEmail(String email) async {}

  @override
  Future<void> signOut() async {
    _currentUser = null;
    _controller.add(null);
  }
}
