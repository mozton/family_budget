import 'dart:async';

import 'package:family_budget/features/auth/domain/entities/app_user.dart';
import 'package:family_budget/features/vault/domain/entities/vault_entity.dart';
import 'package:family_budget/features/vault/domain/repositories/vault_repository.dart';
import 'package:family_budget/features/vault/presentation/bloc/vault_bloc.dart';
import 'package:family_budget/features/vault/presentation/bloc/vault_event.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late _FakeVaultRepository repository;
  late VaultBloc bloc;

  const user = AppUser(
    uid: 'uid-1',
    email: 'pareja@correo.com',
    displayName: 'Zamir',
  );

  setUp(() {
    repository = _FakeVaultRepository();
    bloc = VaultBloc(repository: repository, user: user);
  });

  tearDown(() async {
    await bloc.close();
    await repository.dispose();
  });

  test('carga la bóveda activa guardada', () async {
    repository.activeVaultId = 'vault-1';
    bloc.add(const VaultStarted());
    await Future<void>.delayed(Duration.zero);

    final loaded = bloc.stream.firstWhere(
      (state) => state.activeVault?.id == 'vault-1',
    );
    repository.emit([
      _vault(id: 'vault-1', name: 'Casa'),
      _vault(id: 'vault-2', name: 'Viajes'),
    ]);

    final state = await loaded;
    expect(state.activeVault?.name, 'Casa');
    expect(state.vaults, hasLength(2));
    expect(state.isLoading, isFalse);
  });

  test('refrescar la bóveda actualiza el número de miembros', () async {
    repository.activeVaultId = 'vault-1';
    bloc.add(const VaultStarted());
    await Future<void>.delayed(Duration.zero);
    repository.emit([_vault(id: 'vault-1', name: 'Casa')]);
    await Future<void>.delayed(Duration.zero);

    expect(bloc.state.activeVault?.memberCount, 1);

    // La pareja se unió en el otro móvil: el servidor ya tiene dos miembros.
    repository.freshVault = _vault(
      id: 'vault-1',
      name: 'Casa',
      memberIds: ['uid-1', 'uid-2'],
    );
    bloc.add(const VaultRefreshRequested());
    await Future<void>.delayed(const Duration(milliseconds: 10));

    expect(bloc.state.activeVault?.memberCount, 2);
    expect(bloc.state.vaults.single.memberCount, 2);
  });

  test('crea una bóveda y la deja como activa', () async {
    bloc.add(const VaultStarted());
    await Future<void>.delayed(Duration.zero);
    repository.emit([]);
    await bloc.stream.firstWhere((state) => !state.isLoading);

    final created = bloc.stream.firstWhere(
      (state) => state.activeVault?.id == 'new-vault',
    );
    bloc.add(const VaultCreateRequested('Nuestra casa'));

    final state = await created;
    expect(repository.createdName, 'Nuestra casa');
    expect(state.activeVault?.name, 'Nuestra casa');
    expect(repository.activeVaultId, 'new-vault');
  });

  test('se une con código y deja esa bóveda activa', () async {
    bloc.add(const VaultStarted());
    await Future<void>.delayed(Duration.zero);
    repository.emit([]);
    await bloc.stream.firstWhere((state) => !state.isLoading);

    final joined = bloc.stream.firstWhere(
      (state) => state.activeVault?.id == 'joined-vault',
    );
    bloc.add(const VaultJoinRequested('abc12345'));

    final state = await joined;
    expect(repository.joinedCode, 'ABC12345');
    expect(state.activeVault?.name, 'Bóveda compartida');
    expect(repository.activeVaultId, 'joined-vault');
  });

  test('muestra error cuando el código no existe', () async {
    repository.joinError = const VaultException(
      'El código de invitación no es válido.',
    );
    bloc.add(const VaultStarted());
    await Future<void>.delayed(Duration.zero);
    repository.emit([]);
    await bloc.stream.firstWhere((state) => !state.isLoading);

    final error = bloc.stream.firstWhere((state) => state.errorMessage != null);
    bloc.add(const VaultJoinRequested('NOEXISTE'));

    final state = await error;
    expect(state.errorMessage, 'El código de invitación no es válido.');
    expect(state.isSubmitting, isFalse);
  });
  test('una caché vacía no lleva al onboarding: sigue cargando', () async {
    bloc.add(const VaultStarted());
    await Future<void>.delayed(Duration.zero);

    // Primera emisión de Firestore con la caché local vacía (app recién
    // instalada): todavía no sabemos si el usuario tiene bóveda.
    repository.emit(const [], fromCache: true);
    await Future<void>.delayed(const Duration(milliseconds: 10));
    expect(bloc.state.isLoading, isTrue);
    expect(bloc.state.activeVault, isNull);

    // Llega la respuesta del servidor con la bóveda real.
    repository.emit([_vault(id: 'vault-1', name: 'Casa')]);
    await Future<void>.delayed(const Duration(milliseconds: 10));
    expect(bloc.state.isLoading, isFalse);
    expect(bloc.state.activeVault?.id, 'vault-1');
  });

  test('un vacío del servidor sí deja al usuario sin bóveda', () async {
    bloc.add(const VaultStarted());
    await Future<void>.delayed(Duration.zero);
    repository.emit([_vault(id: 'vault-1', name: 'Casa')]);
    await Future<void>.delayed(const Duration(milliseconds: 10));
    expect(bloc.state.activeVault, isNotNull);

    // El servidor confirma que ya no pertenece a ninguna bóveda.
    repository.emit(const []);
    await Future<void>.delayed(const Duration(milliseconds: 10));
    expect(bloc.state.isLoading, isFalse);
    expect(bloc.state.activeVault, isNull);
  });

  test('un error de lectura queda como error y no como "sin bóveda"', () async {
    bloc.add(const VaultStarted());
    await Future<void>.delayed(Duration.zero);
    repository.emitError(Exception('sin conexión'));
    await Future<void>.delayed(const Duration(milliseconds: 10));
    expect(bloc.state.errorMessage, isNotNull);
    expect(bloc.state.isLoading, isFalse);
    expect(bloc.state.activeVault, isNull);
  });
}

class _FakeVaultRepository implements VaultRepository {
  final _controller = StreamController<VaultsSnapshot>.broadcast();
  String? activeVaultId;
  String? createdName;
  String? joinedCode;
  VaultException? joinError;

  @override
  Stream<VaultsSnapshot> watchUserVaults(String userId) =>
      _controller.stream;

  @override
  Future<String?> getActiveVaultId(String userId) async => activeVaultId;

  @override
  Future<void> forgetActiveVault(String userId) async => activeVaultId = null;

  @override
  Future<void> setActiveVaultId({
    required String userId,
    required String vaultId,
  }) async {
    activeVaultId = vaultId;
  }

  /// Bóveda que devolvería el servidor en una relectura fresca.
  VaultEntity? freshVault;

  @override
  Future<VaultEntity?> getVault(String vaultId) async => freshVault;

  @override
  Future<VaultEntity> createVault({
    required String name,
    required AppUser owner,
  }) async {
    createdName = name;
    return _vault(id: 'new-vault', name: name, ownerId: owner.uid);
  }

  @override
  Future<VaultEntity> joinVault({
    required String code,
    required AppUser user,
  }) async {
    joinedCode = code;
    if (joinError != null) {
      throw joinError!;
    }
    return _vault(
      id: 'joined-vault',
      name: 'Bóveda compartida',
      ownerId: 'other-uid',
      memberIds: const ['other-uid', 'uid-1'],
    );
  }

  void emit(List<VaultEntity> vaults, {bool fromCache = false}) =>
      _controller.add(VaultsSnapshot(vaults: vaults, fromCache: fromCache));

  void emitError(Object error) => _controller.addError(error);

  Future<void> dispose() => _controller.close();
}

VaultEntity _vault({
  required String id,
  required String name,
  String ownerId = 'uid-1',
  List<String>? memberIds,
}) {
  return VaultEntity(
    id: id,
    name: name,
    ownerId: ownerId,
    memberIds: memberIds ?? [ownerId],
    inviteCode: 'ABC12345',
  );
}
