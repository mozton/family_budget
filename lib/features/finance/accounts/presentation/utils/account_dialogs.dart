import 'package:family_budget/core/utils/confirm_delete_dialog.dart';
import 'package:family_budget/core/utils/delete_dialog.dart';
import 'package:family_budget/features/finance/accounts/domain/entities/account_entity.dart';
import 'package:family_budget/features/finance/accounts/presentation/bloc/account_bloc.dart';
import 'package:family_budget/features/finance/accounts/presentation/bloc/account_event.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

/// Diálogo de opciones de una cuenta (editar / eliminar).
///
/// Mismo criterio que en categorías: el diálogo se cierra solo antes de
/// invocar los callbacks, así que aquí no se hace `pop` (un segundo `pop`
/// cerraba la pantalla de origen y navegaba con un contexto desactivado).
void showAccountOptionsDialog(BuildContext context, AccountEntity account) {
  showDialog(
    context: context,
    builder: (BuildContext dialogContext) {
      return DeleteAccountOrCategoryDialog(
        title: '¿Qué deseas hacer con ${account.name}?',
        detail:
            'Estás a punto de modificar esta cuenta. Elige si quieres editar sus detalles o eliminarla por completo.',
        onEdit: () {
          if (!context.mounted) {
            return;
          }
          Navigator.pushNamed(context, '/edit_account', arguments: account);
        },
        onDelete: () async {
          if (!context.mounted) {
            return;
          }
          // Igual que en categorías: confirmación explícita antes de borrar.
          final confirmado = await showConfirmDeleteDialog(
            context,
            title: '¿Eliminar "${account.name}"?',
            message:
                'La cuenta dejará de aparecer en tus listas y en las del otro '
                'dispositivo. Los movimientos que la usan se conservan. No se '
                'puede deshacer desde la app.',
          );
          if (!confirmado || !context.mounted) {
            return;
          }
          context.read<AccountBloc>().add(DeleteAccountEvent(account.id));
        },
      );
    },
  );
}
