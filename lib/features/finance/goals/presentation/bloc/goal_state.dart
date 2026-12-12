import 'package:equatable/equatable.dart';
import 'package:family_budget/features/finance/goals/domain/entities/goal_entity.dart';

class GoalState extends Equatable {
  final List<GoalEntity> goals;

  /// Carga inicial: se muestra el esqueleto.
  final bool isLoading;

  /// Operación en curso (crear, abonar, retirar…): se bloquean los botones.
  final bool isSubmitting;

  final String? errorMessage;
  final String? infoMessage;

  const GoalState({
    this.goals = const [],
    this.isLoading = false,
    this.isSubmitting = false,
    this.errorMessage,
    this.infoMessage,
  });

  List<GoalEntity> get active =>
      goals.where((goal) => !goal.isArchived).toList(growable: false);

  List<GoalEntity> get archived =>
      goals.where((goal) => goal.isArchived).toList(growable: false);

  bool get isEmpty => !isLoading && goals.isEmpty;

  /// Ahorrado en todas las metas vivas.
  double get totalSaved => active.fold(0, (sum, goal) => sum + goal.savedAmount);

  /// Objetivo sumado de las metas vivas.
  double get totalTarget =>
      active.fold(0, (sum, goal) => sum + goal.targetAmount);

  GoalEntity? byRemoteId(String remoteId) {
    for (final goal in goals) {
      if (goal.remoteId == remoteId) {
        return goal;
      }
    }
    return null;
  }

  GoalState copyWith({
    List<GoalEntity>? goals,
    bool? isLoading,
    bool? isSubmitting,
    String? errorMessage,
    bool clearError = false,
    String? infoMessage,
    bool clearInfo = false,
  }) {
    return GoalState(
      goals: goals ?? this.goals,
      isLoading: isLoading ?? this.isLoading,
      isSubmitting: isSubmitting ?? this.isSubmitting,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
      infoMessage: clearInfo ? null : (infoMessage ?? this.infoMessage),
    );
  }

  @override
  List<Object?> get props => [
    goals,
    isLoading,
    isSubmitting,
    errorMessage,
    infoMessage,
  ];
}
