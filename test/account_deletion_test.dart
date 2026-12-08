import 'dart:async';

import 'package:family_budget/features/profile/domain/repositories/account_deletion_repository.dart';
import 'package:family_budget/features/profile/domain/usecases/delete_account.dart';
import 'package:family_budget/features/profile/presentation/bloc/delete_account_bloc.dart';
import 'package:family_budget/features/profile/presentation/bloc/delete_account_event.dart';
import 'package:family_budget/features/profile/presentation/bloc/delete_account_state.dart';
import 'package:family_budget/features/profile/presentation/widgets/delete_account_dialog.dart';
import 'package:family_budget/features/vault/domain/services/vault_exit_policy.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';

void main() {
  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  group('Política de salida de la bóveda', () {
    test('el único miembro borra la bóveda completa', () {
      final decision = decideVaultExit(
        userId: 'u1',
        ownerId: 'u1',
        memberIds: ['u1'],
      );

      expect(decision.action, VaultExitAction.deleteVault);
      expect(decision.newOwnerId, isNull);
    });

    test('una bóveda sin miembros se considera vacía', () {
      final decision = decideVaultExit(
        userId: 'u1',
        ownerId: 'u1',
        memberIds: const [],
      );

      expect(decision.action, VaultExitAction.deleteVault);
    });

    test('el dueño traspasa la propiedad al miembro más antiguo', () {
      final decision = decideVaultExit(
        userId: 'u1',
        ownerId: 'u1',
        memberIds: ['u1', 'u2', 'u3'],
      );

      expect(decision.action, VaultExitAction.transferOwnership);
      expect(decision.newOwnerId, 'u2');
    });

    test('un miembro normal solo se va de la bóveda', () {
      final decision = decideVaultExit(
        userId: 'u2',
        ownerId: 'u1',
        memberIds: ['u1', 'u2'],
      );

      expect(decision.action, VaultExitAction.leaveVault);
      expect(decision.newOwnerId, isNull);
    });

    test('la decisión no depende del orden de los demás miembros', () {
      final decision = decideVaultExit(
        userId: 'u2',
        ownerId: 'u2',
        memberIds: ['u1', 'u2'],
      );

      expect(decision.action, VaultExitAction.transferOwnership);
      expect(decision.newOwnerId, 'u1');
    });
  });

  group('DeleteAccountBloc', () {
    test('no llama al repositorio si la contraseña está vacía', () async {
      final repository = _FakeAccountDeletionRepository();
      final bloc = DeleteAccountBloc(DeleteAccount(repository));
      addTearDown(bloc.close);

      bloc.add(const DeleteAccountRequested(password: ''));
      await expectLater(bloc.stream, emits(isA<DeleteAccountState>()));

      expect(repository.passwords, isEmpty);
      expect(bloc.state.errorMessage, 'Escribe tu contraseña para confirmar.');
      expect(bloc.state.completed, isFalse);
    });

    test('marca isSubmitting mientras espera y completed al terminar', () async {
      final repository = _FakeAccountDeletionRepository()..gate = Completer();
      final bloc = DeleteAccountBloc(DeleteAccount(repository));
      addTearDown(bloc.close);

      bloc.add(const DeleteAccountRequested(password: 'clave-secreta'));
      await Future<void>.delayed(Duration.zero);
      expect(bloc.state.isSubmitting, isTrue);

      repository.gate!.complete();
      await Future<void>.delayed(Duration.zero);

      expect(bloc.state.isSubmitting, isFalse);
      expect(bloc.state.completed, isTrue);
      expect(bloc.state.errorMessage, isNull);
      expect(repository.passwords, ['clave-secreta']);
    });

    test('propaga el mensaje de negocio del repositorio', () async {
      final repository = _FakeAccountDeletionRepository()
        ..error = const AccountDeletionException('La contraseña no es correcta.');
      final bloc = DeleteAccountBloc(DeleteAccount(repository));
      addTearDown(bloc.close);

      bloc.add(const DeleteAccountRequested(password: 'mala'));
      await Future<void>.delayed(Duration.zero);

      expect(bloc.state.errorMessage, 'La contraseña no es correcta.');
      expect(bloc.state.completed, isFalse);
      expect(bloc.state.isSubmitting, isFalse);
    });

    test('un fallo inesperado no deja la UI bloqueada', () async {
      final repository = _FakeAccountDeletionRepository()
        ..error = StateError('sin conexión');
      final bloc = DeleteAccountBloc(DeleteAccount(repository));
      addTearDown(bloc.close);

      bloc.add(const DeleteAccountRequested(password: 'clave'));
      await Future<void>.delayed(Duration.zero);

      expect(bloc.state.isSubmitting, isFalse);
      expect(bloc.state.completed, isFalse);
      expect(bloc.state.errorMessage, isNotNull);
    });

    test('la contraseña se envía sin recortar espacios', () async {
      final repository = _FakeAccountDeletionRepository();
      final bloc = DeleteAccountBloc(DeleteAccount(repository));
      addTearDown(bloc.close);

      bloc.add(const DeleteAccountRequested(password: '  con espacios  '));
      await Future<void>.delayed(Duration.zero);

      expect(repository.passwords, ['  con espacios  ']);
    });
  });

  group('DeleteAccountDialog', () {
    testWidgets('exige la contraseña antes de habilitar el borrado', (
      tester,
    ) async {
      final repository = _FakeAccountDeletionRepository();
      final bloc = DeleteAccountBloc(DeleteAccount(repository));
      addTearDown(bloc.close);

      await _abrirDialogo(tester, bloc);

      final boton = find.widgetWithText(FilledButton, 'Eliminar cuenta');
      expect(tester.widget<FilledButton>(boton).onPressed, isNull);
      expect(find.textContaining('Esta acción es permanente'), findsOneWidget);

      await tester.enterText(find.byType(TextField), 'clave-secreta');
      await tester.pump();

      expect(tester.widget<FilledButton>(boton).onPressed, isNotNull);
    });

    testWidgets('envía la contraseña y cierra al completar', (tester) async {
      final repository = _FakeAccountDeletionRepository();
      final bloc = DeleteAccountBloc(DeleteAccount(repository));
      addTearDown(bloc.close);

      await _abrirDialogo(tester, bloc);
      await tester.enterText(find.byType(TextField), 'clave-secreta');
      await tester.pump();

      await tester.tap(find.widgetWithText(FilledButton, 'Eliminar cuenta'));
      await tester.pumpAndSettle();

      expect(repository.passwords, ['clave-secreta']);
      expect(find.byType(DeleteAccountDialog), findsNothing);
    });

    testWidgets('si falla, muestra el error y no cierra el diálogo', (
      tester,
    ) async {
      final repository = _FakeAccountDeletionRepository()
        ..error = const AccountDeletionException('La contraseña no es correcta.');
      final bloc = DeleteAccountBloc(DeleteAccount(repository));
      addTearDown(bloc.close);

      await _abrirDialogo(tester, bloc);
      await tester.enterText(find.byType(TextField), 'mala');
      await tester.pump();

      await tester.tap(find.widgetWithText(FilledButton, 'Eliminar cuenta'));
      await tester.pumpAndSettle();

      expect(find.byType(DeleteAccountDialog), findsOneWidget);
      expect(find.text('La contraseña no es correcta.'), findsOneWidget);

      // El diálogo sigue usable: se puede corregir la contraseña y reintentar.
      final boton = find.widgetWithText(FilledButton, 'Eliminar cuenta');
      expect(tester.widget<FilledButton>(boton).onPressed, isNotNull);
    });
  });
}

Future<void> _abrirDialogo(WidgetTester tester, DeleteAccountBloc bloc) async {
  await tester.pumpWidget(
    MaterialApp(
      home: Scaffold(
        body: Builder(
          builder: (context) => Center(
            child: ElevatedButton(
              onPressed: () => showDialog<void>(
                context: context,
                barrierDismissible: false,
                builder: (_) =>
                    BlocProvider<DeleteAccountBloc>.value(
                      value: bloc,
                      child: const DeleteAccountDialog(),
                    ),
              ),
              child: const Text('Abrir'),
            ),
          ),
        ),
      ),
    ),
  );

  await tester.tap(find.text('Abrir'));
  await tester.pumpAndSettle();
}

class _FakeAccountDeletionRepository implements AccountDeletionRepository {
  final List<String> passwords = [];
  Object? error;
  Completer<void>? gate;

  @override
  Future<void> deleteAccount({required String password}) async {
    passwords.add(password);
    final pending = gate;
    if (pending != null) {
      await pending.future;
    }
    if (error != null) {
      throw error!;
    }
  }
}
