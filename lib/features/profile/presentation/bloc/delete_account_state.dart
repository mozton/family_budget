import 'package:equatable/equatable.dart';

class DeleteAccountState extends Equatable {
  /// Hay una eliminación en curso: los botones se bloquean.
  final bool isSubmitting;

  /// La cuenta se eliminó; la UI debe cerrar el diálogo.
  final bool completed;

  final String? errorMessage;

  const DeleteAccountState({
    this.isSubmitting = false,
    this.completed = false,
    this.errorMessage,
  });

  DeleteAccountState copyWith({
    bool? isSubmitting,
    bool? completed,
    String? errorMessage,
    bool clearError = false,
  }) {
    return DeleteAccountState(
      isSubmitting: isSubmitting ?? this.isSubmitting,
      completed: completed ?? this.completed,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
    );
  }

  @override
  List<Object?> get props => [isSubmitting, completed, errorMessage];
}
