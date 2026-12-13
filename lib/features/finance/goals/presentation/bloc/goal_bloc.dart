import 'package:family_budget/features/finance/goals/domain/entities/goal_entity.dart';
import 'package:family_budget/features/finance/goals/domain/usecases/contribute_to_goal.dart';
import 'package:family_budget/features/finance/goals/domain/usecases/create_goal.dart';
import 'package:family_budget/features/finance/goals/domain/usecases/delete_goal.dart';
import 'package:family_budget/features/finance/goals/domain/usecases/get_goals.dart';
import 'package:family_budget/features/finance/goals/domain/usecases/update_goal.dart';
import 'package:family_budget/features/finance/goals/domain/usecases/withdraw_from_goal.dart';
import 'package:family_budget/features/finance/goals/presentation/bloc/goal_event.dart';
import 'package:family_budget/features/finance/goals/presentation/bloc/goal_state.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

class GoalBloc extends Bloc<GoalEvent, GoalState> {
  final GetGoals _getGoals;
  final CreateGoal _createGoal;
  final UpdateGoal _updateGoal;
  final DeleteGoal _deleteGoal;
  final ContributeToGoal _contribute;
  final WithdrawFromGoal _withdraw;

  /// Bóveda y dueño activos. Se estampan en la meta al guardarla: sin esto la
  /// fila quedaba con `vaultId` vacío y la lista, que filtra por bóveda, no la
  /// mostraba nunca (se creaba "en el limbo").
  final String vaultId;
  final String ownerId;

  GoalBloc({
    required GetGoals getGoals,
    required CreateGoal createGoal,
    required UpdateGoal updateGoal,
    required DeleteGoal deleteGoal,
    required ContributeToGoal contribute,
    required WithdrawFromGoal withdraw,
    this.vaultId = '',
    this.ownerId = '',
  }) : _getGoals = getGoals,
       _createGoal = createGoal,
       _updateGoal = updateGoal,
       _deleteGoal = deleteGoal,
       _contribute = contribute,
       _withdraw = withdraw,
       super(const GoalState()) {
    on<LoadGoalsEvent>(_onLoad);
    on<CreateGoalEvent>(_onCreate);
    on<UpdateGoalEvent>(_onUpdate);
    on<DeleteGoalEvent>(_onDelete);
    on<ContributeToGoalEvent>(_onContribute);
    on<WithdrawFromGoalEvent>(_onWithdraw);
    on<GoalErrorClearedEvent>(_onErrorCleared);
  }

  Future<void> _onLoad(LoadGoalsEvent event, Emitter<GoalState> emit) async {
    emit(
      state.copyWith(
        isLoading: !event.silent,
        clearError: true,
        isSubmitting: false,
      ),
    );
    try {
      final goals = await _getGoals();
      emit(state.copyWith(goals: goals, isLoading: false));
    } catch (error) {
      debugPrint('No se pudieron cargar las metas: $error');
      emit(
        state.copyWith(
          isLoading: false,
          errorMessage: 'No se pudieron cargar tus metas. Inténtalo de nuevo.',
        ),
      );
    }
  }

  Future<void> _onCreate(CreateGoalEvent event, Emitter<GoalState> emit) async {
    await _run(
      emit,
      () => _createGoal(_stamp(event.goal)),
      successMessage: 'Meta creada.',
    );
  }

  Future<void> _onUpdate(UpdateGoalEvent event, Emitter<GoalState> emit) async {
    await _run(
      emit,
      () => _updateGoal(_stamp(event.goal)),
      successMessage: 'Meta actualizada.',
    );
  }

  Future<void> _onDelete(DeleteGoalEvent event, Emitter<GoalState> emit) async {
    await _run(
      emit,
      () => _deleteGoal(event.remoteId),
      successMessage:
          'Meta eliminada. El dinero sigue en tu cuenta de ahorro.',
    );
  }

  Future<void> _onContribute(
    ContributeToGoalEvent event,
    Emitter<GoalState> emit,
  ) async {
    await _run(
      emit,
      () => _contribute(
        goal: event.goal,
        fromAccountRemoteId: event.fromAccountRemoteId,
        amount: event.amount,
      ),
      successMessage: 'Aporte guardado.',
    );
  }

  Future<void> _onWithdraw(
    WithdrawFromGoalEvent event,
    Emitter<GoalState> emit,
  ) async {
    await _run(
      emit,
      () => _withdraw(
        goal: event.goal,
        toAccountRemoteId: event.toAccountRemoteId,
        amount: event.amount,
      ),
      successMessage: 'Retiro guardado.',
    );
  }

  /// Rellena la bóveda y el dueño que falten en la entidad.
  GoalEntity _stamp(GoalEntity goal) {
    return goal.copyWith(
      vaultId: goal.vaultId?.isNotEmpty == true
          ? goal.vaultId
          : (vaultId.isNotEmpty ? vaultId : null),
      ownerId: goal.ownerId.isNotEmpty ? goal.ownerId : ownerId,
    );
  }

  void _onErrorCleared(GoalErrorClearedEvent event, Emitter<GoalState> emit) {
    emit(state.copyWith(clearError: true));
  }

  /// Ejecuta una operación y recarga la lista con los progresos actualizados.
  ///
  /// Las validaciones de negocio (saldo insuficiente, retiro mayor que lo
  /// ahorrado…) llegan como excepción desde los casos de uso, así que su mensaje
  /// se muestra tal cual: está escrito para el usuario.
  Future<void> _run(
    Emitter<GoalState> emit,
    Future<Object?> Function() action, {
    required String successMessage,
  }) async {
    emit(state.copyWith(isSubmitting: true, clearError: true, clearInfo: true));
    try {
      await action();
      final goals = await _getGoals();
      emit(
        state.copyWith(
          goals: goals,
          isSubmitting: false,
          infoMessage: successMessage,
        ),
      );
    } catch (error) {
      debugPrint('Operación de metas fallida: $error');
      emit(
        state.copyWith(
          isSubmitting: false,
          errorMessage: _message(error),
        ),
      );
    }
  }

  String _message(Object error) {
    if (error is ArgumentError) {
      return error.message?.toString() ??
          'Revisa los datos e inténtalo de nuevo.';
    }
    final text = error.toString();
    // Las excepciones de negocio ya vienen redactadas para el usuario; solo se
    // limpia el prefijo "Exception: " que añade Dart.
    if (text.startsWith('Exception: ')) {
      return text.substring('Exception: '.length);
    }
    if (text.startsWith('Bad state: ')) {
      return text.substring('Bad state: '.length);
    }
    return 'No se pudo completar la operación. Inténtalo de nuevo.';
  }
}
