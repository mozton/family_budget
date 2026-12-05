import 'package:equatable/equatable.dart';
import 'package:family_budget/features/vault/domain/entities/vault_entity.dart';

class VaultState extends Equatable {
  final List<VaultEntity> vaults;
  final VaultEntity? activeVault;
  final bool isLoading;
  final bool isSubmitting;
  final String? errorMessage;

  const VaultState({
    this.vaults = const [],
    this.activeVault,
    this.isLoading = false,
    this.isSubmitting = false,
    this.errorMessage,
  });

  bool get hasVault => activeVault != null;

  VaultState copyWith({
    List<VaultEntity>? vaults,
    VaultEntity? activeVault,
    bool clearActiveVault = false,
    bool? isLoading,
    bool? isSubmitting,
    String? errorMessage,
    bool clearError = false,
  }) {
    return VaultState(
      vaults: vaults ?? this.vaults,
      activeVault: clearActiveVault ? null : (activeVault ?? this.activeVault),
      isLoading: isLoading ?? this.isLoading,
      isSubmitting: isSubmitting ?? this.isSubmitting,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
    );
  }

  @override
  List<Object?> get props => [
    vaults,
    activeVault,
    isLoading,
    isSubmitting,
    errorMessage,
  ];
}
