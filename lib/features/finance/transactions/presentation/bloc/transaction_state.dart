import 'package:equatable/equatable.dart';
import 'package:family_budget/features/finance/transactions/domain/entities/transaction_entity.dart';

/// Última operación completada con éxito. La UI la usa para saber cuándo
/// refrescar cuentas/categorías y para mostrar mensajes.
enum TransactionMutation { none, created, updated, deleted }

class TransactionState extends Equatable {
  final List<TransactionEntity> transactions;
  final bool isLoading;
  final String? errorMessage;
  final int mutationCount;
  final TransactionMutation lastMutation;

  const TransactionState({
    this.transactions = const [],
    this.isLoading = false,
    this.errorMessage,
    this.mutationCount = 0,
    this.lastMutation = TransactionMutation.none,
  });

  TransactionState copyWith({
    List<TransactionEntity>? transactions,
    bool? isLoading,
    String? errorMessage,
    bool clearError = false,
    int? mutationCount,
    TransactionMutation? lastMutation,
  }) {
    return TransactionState(
      transactions: transactions ?? this.transactions,
      isLoading: isLoading ?? this.isLoading,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
      mutationCount: mutationCount ?? this.mutationCount,
      lastMutation: lastMutation ?? this.lastMutation,
    );
  }

  @override
  List<Object?> get props => [
    transactions,
    isLoading,
    errorMessage,
    mutationCount,
    lastMutation,
  ];
}
