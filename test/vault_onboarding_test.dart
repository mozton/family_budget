import 'dart:async';

import 'package:family_budget/features/auth/domain/entities/app_user.dart';
import 'package:family_budget/features/vault/domain/entities/vault_entity.dart';
import 'package:family_budget/features/vault/domain/repositories/vault_repository.dart';
import 'package:family_budget/features/vault/presentation/bloc/vault_bloc.dart';
import 'package:family_budget/features/vault/presentation/screens/vault_onboarding_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';

void main() {
  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  testWidgets('Onboarding permite crear una bóveda', (tester) async {
    final repository = _FakeVaultRepository();
    const user = AppUser(uid: 'uid-1', email: 'a@b.com', displayName: 'Zamir');

    await tester.pumpWidget(
      BlocProvider(
        create: (_) => VaultBloc(repository: repository, user: user),
        child: const MaterialApp(home: VaultOnboardingScreen()),
      ),
    );
    await tester.pump();

    expect(find.text('Tu bóveda familiar'), findsOneWidget);
    expect(find.text('Crear bóveda'), findsOneWidget);
    expect(find.text('Unirme a la bóveda'), findsOneWidget);

    await tester.enterText(find.byType(TextField).at(0), 'Nuestra casa');
    await tester.tap(find.text('Crear bóveda'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));

    expect(repository.createdName, 'Nuestra casa');
  });
}

class _FakeVaultRepository implements VaultRepository {
  final _controller = StreamController<List<VaultEntity>>.broadcast();
  String? createdName;

  @override
  Stream<List<VaultEntity>> watchUserVaults(String userId) =>
      _controller.stream;

  @override
  Future<String?> getActiveVaultId(String userId) async => null;

  @override
  Future<void> forgetActiveVault(String userId) async {}

  @override
  Future<void> setActiveVaultId({
    required String userId,
    required String vaultId,
  }) async {}

  @override
  Future<VaultEntity?> getVault(String vaultId) async => null;

  @override
  Future<VaultEntity> createVault({
    required String name,
    required AppUser owner,
  }) async {
    createdName = name;
    return VaultEntity(
      id: 'new-vault',
      name: name,
      ownerId: owner.uid,
      memberIds: [owner.uid],
      inviteCode: 'ABC12345',
    );
  }

  @override
  Future<VaultEntity> joinVault({
    required String code,
    required AppUser user,
  }) async {
    return VaultEntity(
      id: 'joined-vault',
      name: 'Compartida',
      ownerId: 'other',
      memberIds: ['other', user.uid],
      inviteCode: code,
    );
  }
}
