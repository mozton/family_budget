import 'package:equatable/equatable.dart';
import 'package:family_budget/features/finance/goals/domain/entities/goal_entity.dart';

abstract class GoalEvent extends Equatable {
  const GoalEvent();

  @override
  List<Object?> get props => [];
}

/// Carga (o recarga) las metas de la bóveda.
class LoadGoalsEvent extends GoalEvent {
  /// Una recarga silenciosa no muestra el indicador de carga: se usa tras
  /// aportar o editar, cuando la lista ya está en pantalla.
  final bool silent;

  const LoadGoalsEvent({this.silent = false});

  @override
  List<Object?> get props => [silent];
}

class CreateGoalEvent extends GoalEvent {
  final GoalEntity goal;

  const CreateGoalEvent(this.goal);

  @override
  List<Object?> get props => [goal];
}

class UpdateGoalEvent extends GoalEvent {
  final GoalEntity goal;

  const UpdateGoalEvent(this.goal);

  @override
  List<Object?> get props => [goal];
}

class DeleteGoalEvent extends GoalEvent {
  final String remoteId;

  const DeleteGoalEvent(this.remoteId);

  @override
  List<Object?> get props => [remoteId];
}

/// Mueve dinero de una cuenta a la meta.
class ContributeToGoalEvent extends GoalEvent {
  final GoalEntity goal;
  final String fromAccountRemoteId;
  final double amount;

  const ContributeToGoalEvent({
    required this.goal,
    required this.fromAccountRemoteId,
    required this.amount,
  });

  @override
  List<Object?> get props => [goal, fromAccountRemoteId, amount];
}

/// Devuelve dinero de la meta a una cuenta.
class WithdrawFromGoalEvent extends GoalEvent {
  final GoalEntity goal;
  final String toAccountRemoteId;
  final double amount;

  const WithdrawFromGoalEvent({
    required this.goal,
    required this.toAccountRemoteId,
    required this.amount,
  });

  @override
  List<Object?> get props => [goal, toAccountRemoteId, amount];
}

class GoalErrorClearedEvent extends GoalEvent {
  const GoalErrorClearedEvent();
}
