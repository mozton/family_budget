import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:family_budget/features/auth/domain/entities/app_user.dart';
import 'package:family_budget/features/vault/domain/entities/vault_entity.dart';
import 'package:family_budget/features/vault/domain/repositories/vault_repository.dart';
import 'package:family_budget/features/vault/presentation/bloc/vault_event.dart';
import 'package:family_budget/features/vault/presentation/bloc/vault_state.dart';

class VaultBloc extends Bloc<VaultEvent, VaultState> {
  final VaultRepository repository;
  final AppUser user;

  String? _selectedVaultId;

  VaultBloc({required this.repository, required this.user})
    : super(const VaultState()) {
    on<VaultStarted>(_onStarted);
    on<VaultCreateRequested>(_onCreate);
    on<VaultJoinRequested>(_onJoin);
    on<VaultSelectRequested>(_onSelect);
    on<VaultRefreshRequested>(_onRefresh);
    on<VaultErrorCleared>(_onErrorCleared);
  }

  Future<void> _onStarted(VaultStarted event, Emitter<VaultState> emit) async {
    emit(state.copyWith(isLoading: true, clearError: true));

    try {
      final storedVaultId = await repository.getActiveVaultId(user.uid);
      _selectedVaultId = storedVaultId;

      await emit.forEach<VaultsSnapshot>(
        repository.watchUserVaults(user.uid),
        onData: (snapshot) {
          final vaults = snapshot.vaults;
          // Con la caché local vacía (app recién instalada o datos borrados)
          // Firestore emite primero una lista vacía que todavía no es la
          // respuesta del servidor: eso NO es «no tienes bóveda». Se sigue
          // mostrando la carga hasta que responda el servidor; un vacío que
          // venga del servidor sí lleva al onboarding (p. ej. te sacaron).
          if (vaults.isEmpty && snapshot.fromCache) {
            return state.copyWith(isLoading: true, clearError: true);
          }
          final active = _resolveActive(vaults);
          return VaultState(
            vaults: vaults,
            activeVault: active,
            isLoading: false,
          );
        },
        onError: (Object error, StackTrace stackTrace) {
          return state.copyWith(
            isLoading: false,
            errorMessage: _message(error),
          );
        },
      );
    } catch (e) {
      emit(state.copyWith(isLoading: false, errorMessage: _message(e)));
    }
  }

  Future<void> _onCreate(
    VaultCreateRequested event,
    Emitter<VaultState> emit,
  ) async {
    final name = event.name.trim();
    if (name.isEmpty) {
      emit(state.copyWith(errorMessage: 'Escribe un nombre para la bóveda.'));
      return;
    }

    emit(state.copyWith(isSubmitting: true, clearError: true));

    try {
      final vault = await repository.createVault(name: name, owner: user);
      _selectedVaultId = vault.id;
      await _persistActiveVault(vault.id);
      emit(
        state.copyWith(
          vaults: _upsert(vault),
          activeVault: vault,
          isSubmitting: false,
          clearError: true,
        ),
      );
    } catch (e) {
      emit(state.copyWith(isSubmitting: false, errorMessage: _message(e)));
    }
  }

  Future<void> _onJoin(
    VaultJoinRequested event,
    Emitter<VaultState> emit,
  ) async {
    final code = event.code.trim().toUpperCase();
    if (code.isEmpty) {
      emit(state.copyWith(errorMessage: 'Escribe el código de invitación.'));
      return;
    }

    emit(state.copyWith(isSubmitting: true, clearError: true));

    try {
      final vault = await repository.joinVault(code: code, user: user);
      _selectedVaultId = vault.id;
      await _persistActiveVault(vault.id);
      emit(
        state.copyWith(
          vaults: _upsert(vault),
          activeVault: vault,
          isSubmitting: false,
          clearError: true,
        ),
      );
    } catch (e) {
      emit(state.copyWith(isSubmitting: false, errorMessage: _message(e)));
    }
  }

  Future<void> _onSelect(
    VaultSelectRequested event,
    Emitter<VaultState> emit,
  ) async {
    _selectedVaultId = event.vault.id;
    emit(state.copyWith(activeVault: event.vault, clearError: true));
    try {
      await _persistActiveVault(event.vault.id);
    } catch (_) {
      // La selección local ya quedó aplicada; el error de red no debe
      // impedir que la UI cambie de bóveda.
    }
  }

  Future<void> _onRefresh(
    VaultRefreshRequested event,
    Emitter<VaultState> emit,
  ) async {
    final active = state.activeVault;
    if (active == null) {
      return;
    }
    try {
      final fresh = await repository.getVault(active.id);
      if (fresh == null) {
        return;
      }
      emit(
        state.copyWith(
          vaults: _upsert(fresh),
          activeVault: fresh,
          clearError: true,
        ),
      );
    } catch (_) {
      // Sin conexión: se queda lo que ya había en pantalla.
    }
  }

  void _onErrorCleared(VaultErrorCleared event, Emitter<VaultState> emit) {
    emit(state.copyWith(clearError: true));
  }

  VaultEntity? _resolveActive(List<VaultEntity> vaults) {
    if (vaults.isEmpty) {
      return null;
    }

    if (_selectedVaultId != null) {
      for (final vault in vaults) {
        if (vault.id == _selectedVaultId) {
          return vault;
        }
      }
    }

    final first = vaults.first;
    _selectedVaultId = first.id;
    return first;
  }

  List<VaultEntity> _upsert(VaultEntity vault) {
    final result = List<VaultEntity>.from(state.vaults);
    final index = result.indexWhere((item) => item.id == vault.id);
    if (index >= 0) {
      result[index] = vault;
    } else {
      result.insert(0, vault);
    }
    return result;
  }

  Future<void> _persistActiveVault(String vaultId) async {
    try {
      await repository.setActiveVaultId(userId: user.uid, vaultId: vaultId);
    } catch (_) {
      // La selección local ya quedó aplicada; el error de red no debe
      // impedir que la UI cambie de bóveda.
    }
  }

  String _message(Object error) {
    if (error is VaultException) {
      return error.message;
    }
    return 'No se pudo cargar la bóveda. Inténtalo de nuevo.';
  }
}
