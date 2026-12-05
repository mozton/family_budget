import 'package:equatable/equatable.dart';
import 'package:family_budget/features/vault/domain/entities/vault_entity.dart';

abstract class VaultEvent extends Equatable {
  const VaultEvent();

  @override
  List<Object?> get props => [];
}

class VaultStarted extends VaultEvent {
  const VaultStarted();
}

class VaultCreateRequested extends VaultEvent {
  final String name;

  const VaultCreateRequested(this.name);

  @override
  List<Object?> get props => [name];
}

class VaultJoinRequested extends VaultEvent {
  final String code;

  const VaultJoinRequested(this.code);

  @override
  List<Object?> get props => [code];
}

class VaultSelectRequested extends VaultEvent {
  final VaultEntity vault;

  const VaultSelectRequested(this.vault);

  @override
  List<Object?> get props => [vault.id];
}

class VaultErrorCleared extends VaultEvent {
  const VaultErrorCleared();
}
