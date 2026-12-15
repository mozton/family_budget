import 'package:family_budget/features/finance/goals/domain/entities/goal_entity.dart';
import 'package:family_budget/features/finance/goals/presentation/bloc/goal_bloc.dart';
import 'package:family_budget/features/finance/goals/presentation/bloc/goal_event.dart';
import 'package:family_budget/features/finance/goals/presentation/bloc/goal_state.dart';
import 'package:family_budget/features/finance/goals/presentation/screens/goal_detail_screen.dart';
import 'package:family_budget/features/finance/goals/presentation/screens/goal_form_screen.dart';
import 'package:family_budget/features/finance/goals/presentation/widgets/goal_progress_bar.dart';
import 'package:family_budget/features/finance/transactions/presentation/bloc/transaction_bloc.dart';
import 'package:family_budget/features/finance/transactions/presentation/bloc/transaction_state.dart';
import 'package:flutter/material.dart' hide Text;
import 'package:family_budget/core/l10n/app_text.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';

final NumberFormat _money = NumberFormat('#,##0', 'en_US');

/// Pestaña "Metas": objetivos de ahorro de la bóveda.
class GoalsScreen extends StatelessWidget {
  const GoalsScreen({super.key});

  static const _background = Color(0xFFFDFBFF);
  static const _purple = Color(0xFF7C3AED);

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _background,

      body: SafeArea(
        child: BlocListener<TransactionBloc, TransactionState>(
          listenWhen: (previous, current) =>
              previous.mutationCount != current.mutationCount,
          listener: (context, _) {
            context.read<GoalBloc>().add(const LoadGoalsEvent(silent: true));
          },
          child: BlocConsumer<GoalBloc, GoalState>(
            listenWhen: (previous, current) =>
                previous.errorMessage != current.errorMessage ||
                previous.infoMessage != current.infoMessage,
            listener: (context, state) {
              final error = state.errorMessage;
              final info = state.infoMessage;
              if (error == null && info == null) {
                return;
              }
              ScaffoldMessenger.of(context)
                ..hideCurrentSnackBar()
                ..showSnackBar(
                  SnackBar(
                    content: Text(error ?? info!),
                    backgroundColor: error != null
                        ? const Color(0xFFEF4444)
                        : const Color(0xFF10B981),
                  ),
                );
              if (error != null) {
                context.read<GoalBloc>().add(const GoalErrorClearedEvent());
              }
            },
            builder: (context, state) {
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const SizedBox(height: 20),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 24),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              'Nuestros Sueños',
                              style: GoogleFonts.quicksand(
                                fontSize: 25,
                                fontWeight: FontWeight.bold,
                                color: const Color(0xFF1F2937),
                                letterSpacing: -0.5,
                              ),
                            ),
                            Container(
                              height:
                                  MediaQuery.of(context).size.height * 0.040,
                              decoration: BoxDecoration(
                                color: _purple,
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: TextButton(
                                onPressed: () => _openForm(context),
                                child: Row(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    Icon(Icons.add, color: Colors.white),
                                    Text(
                                      'Nueva meta',
                                      style: GoogleFonts.quicksand(
                                        fontWeight: FontWeight.bold,
                                        color: Colors.white,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 4),

                        const SizedBox(height: 20),
                        _TotalCard(goals: state.active),
                      ],
                    ),
                  ),
                  const SizedBox(height: 20),
                  Expanded(child: _buildBody(context, state)),
                ],
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _buildBody(BuildContext context, GoalState state) {
    if (state.isLoading && state.goals.isEmpty) {
      return const Center(
        child: CircularProgressIndicator(color: _purple, strokeWidth: 2.5),
      );
    }
    if (state.isEmpty) {
      return _EmptyGoals(onCreate: () => _openForm(context));
    }

    final active = state.active;
    final archived = state.archived;

    return ListView(
      padding: const EdgeInsets.fromLTRB(24, 0, 24, 120),
      children: [
        for (final goal in active)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: GoalCard(
              goal: goal,
              onTap: () => _openDetail(context, goal),
            ),
          ),
        if (archived.isNotEmpty) ...[
          const SizedBox(height: 12),
          Text(
            'ARCHIVADAS',
            style: GoogleFonts.quicksand(
              fontSize: 10,
              fontWeight: FontWeight.bold,
              color: Colors.grey[400],
              letterSpacing: 1.4,
            ),
          ),
          const SizedBox(height: 8),
          for (final goal in archived)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: GoalCard(
                goal: goal,
                muted: true,
                onTap: () => _openDetail(context, goal),
              ),
            ),
        ],
      ],
    );
  }

  void _openForm(BuildContext context, {GoalEntity? goal}) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => BlocProvider.value(
          value: context.read<GoalBloc>(),
          child: GoalFormScreen(goal: goal),
        ),
      ),
    );
  }

  void _openDetail(BuildContext context, GoalEntity goal) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => BlocProvider.value(
          value: context.read<GoalBloc>(),
          child: GoalDetailScreen(goalRemoteId: goal.remoteId),
        ),
      ),
    );
  }
}

class _TotalCard extends StatelessWidget {
  /// Metas activas. Se suman por moneda: pesos y dólares no se mezclan.
  final List<GoalEntity> goals;

  const _TotalCard({required this.goals});

  double _saved(String currency) => goals
      .where((goal) => goal.currency == currency)
      .fold<double>(0, (sum, goal) => sum + goal.savedAmount);

  double _target(String currency) => goals
      .where((goal) => goal.currency == currency)
      .fold<double>(0, (sum, goal) => sum + goal.targetAmount);

  @override
  Widget build(BuildContext context) {
    final saved = _saved('DOP');
    final target = _target('DOP');
    final savedUsd = _saved('USD');
    final targetUsd = _target('USD');
    final hasUsd = goals.any((goal) => goal.currency == 'USD');
    final progress = target <= 0 ? 0.0 : (saved / target).clamp(0.0, 1.0);

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFF7C3AED), Color(0xFFA18CD1)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(24),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF9333EA).withValues(alpha: 0.25),
            blurRadius: 20,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'AHORRADO PARA METAS',
            style: GoogleFonts.quicksand(
              fontSize: 10,
              fontWeight: FontWeight.bold,
              color: Colors.white.withValues(alpha: 0.8),
              letterSpacing: 1.5,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            'DOP ${_money.format(saved)}',
            style: GoogleFonts.quicksand(
              fontSize: 30,
              fontWeight: FontWeight.bold,
              color: Colors.white,
              letterSpacing: -0.5,
            ),
          ),
          if (hasUsd) ...[
            const SizedBox(height: 2),
            Text(
              'USD ${_money.format(savedUsd)} · objetivo '
              'USD ${_money.format(targetUsd)}',
              style: GoogleFonts.quicksand(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                color: Colors.white.withValues(alpha: 0.9),
              ),
            ),
          ],
          const SizedBox(height: 10),
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: LinearProgressIndicator(
              value: progress.toDouble(),
              minHeight: 8,
              backgroundColor: Colors.white.withValues(alpha: 0.25),
              valueColor: const AlwaysStoppedAnimation<Color>(Colors.white),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            goals.isEmpty
                ? 'Aún no tienes metas: crea la primera y empieza a guardar.'
                : '${goals.length} ${goals.length == 1 ? "meta activa" : "metas activas"}'
                      '${goals.any((goal) => goal.currency == "DOP") ? " · objetivo DOP ${_money.format(target)}" : ""}',
            style: GoogleFonts.quicksand(
              fontSize: 11,
              fontWeight: FontWeight.w600,
              color: Colors.white.withValues(alpha: 0.9),
            ),
          ),
        ],
      ),
    );
  }
}

class GoalCard extends StatelessWidget {
  final GoalEntity goal;
  final VoidCallback onTap;

  /// Las archivadas se muestran apagadas.
  final bool muted;

  const GoalCard({
    super.key,
    required this.goal,
    required this.onTap,
    this.muted = false,
  });

  @override
  Widget build(BuildContext context) {
    // Cada meta lleva su color (el que se elige en el formulario).
    final accent = goal.color ?? const Color(0xFF7C3AED);
    final achieved = goal.isAchieved;

    return Opacity(
      opacity: muted ? 0.6 : 1,
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(22),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.03),
                blurRadius: 10,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: Row(
            children: [
              GoalIconBadge(icon: goal.icon, color: accent, size: 62),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            goal.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: GoogleFonts.quicksand(
                              fontSize: 16,
                              fontWeight: FontWeight.bold,
                              color: const Color(0xFF111827),
                            ),
                          ),
                        ),
                        if (goal.isPrivate)
                          const Padding(
                            padding: EdgeInsets.only(left: 6),
                            child: Icon(
                              TablerIcons.lock,
                              size: 12,
                              color: Colors.grey,
                            ),
                          ),
                        if (achieved)
                          const Padding(
                            padding: EdgeInsets.only(left: 6),
                            child: Icon(
                              TablerIcons.circle_check,
                              size: 14,
                              color: Color(0xFF10B981),
                            ),
                          ),
                        const Spacer(),
                        Text(
                          '${(goal.progress * 100).round()}%',
                          style: GoogleFonts.quicksand(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            color: Colors.grey[400],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    GoalProgressBar(progress: goal.progress, color: accent),
                    const SizedBox(height: 7),
                    Text(
                      '${goal.currency} ${_money.format(goal.savedAmount)} '
                      'DE ${_money.format(goal.targetAmount)}'
                      '${goal.targetDate == null ? '' : ' · ${DateFormat('dd/MM/yyyy').format(goal.targetDate!)}'}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: GoogleFonts.quicksand(
                        fontSize: 9.5,
                        fontWeight: FontWeight.w600,
                        color: Colors.grey[400],
                        letterSpacing: 0.4,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _EmptyGoals extends StatelessWidget {
  final VoidCallback onCreate;

  const _EmptyGoals({required this.onCreate});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 72,
              height: 72,
              decoration: BoxDecoration(
                color: const Color(0xFF7C3AED).withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(24),
              ),
              child: const Icon(
                TablerIcons.target,
                size: 34,
                color: Color(0xFF7C3AED),
              ),
            ),
            const SizedBox(height: 20),
            Text(
              'Todavía no hay metas',
              style: GoogleFonts.quicksand(
                fontSize: 18,
                fontWeight: FontWeight.bold,
                color: const Color(0xFF1F2937),
              ),
            ),
            const SizedBox(height: 6),
            Text(
              'Un viaje, cambiar la nevera, un colchón para imprevistos… '
              'Ponle un objetivo y aparta un poco cada mes.',
              textAlign: TextAlign.center,
              style: GoogleFonts.quicksand(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: Colors.grey[500],
                height: 1.4,
              ),
            ),
            const SizedBox(height: 24),
            FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: const Color(0xFF7C3AED),
              ),
              onPressed: onCreate,
              child: Text(
                'Crear mi primera meta',
                style: GoogleFonts.quicksand(fontWeight: FontWeight.bold),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
