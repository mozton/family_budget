import 'package:family_budget/core/utils/confirm_delete_dialog.dart';
import 'package:family_budget/core/utils/delete_dialog.dart';
import 'package:family_budget/features/finance/categories/domain/entities/category_entity.dart';
import 'package:family_budget/features/finance/categories/presentation/bloc/category_bloc.dart';
import 'package:family_budget/features/finance/categories/presentation/bloc/category_event.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

/// Diálogo de opciones de una categoría (editar / eliminar).
///
/// Importante: `DeleteAccountOrCategoryDialog` **ya cierra el diálogo** antes
/// de invocar los callbacks, así que aquí no se debe volver a hacer `pop`.
/// Un segundo `pop` cerraba además la pantalla desde la que se abrió el
/// diálogo y dejaba un `context` desactivado; en release eso se veía como
/// pantalla negra bloqueada al pulsar "Editar".
void showCategoryOptionsDialog(BuildContext context, CategoryEntity category) {
  showDialog(
    context: context,
    builder: (BuildContext dialogContext) {
      return DeleteAccountOrCategoryDialog(
        title: '¿Qué deseas hacer con ${category.name}?',
        detail:
            'Estás a punto de modificar esta categoria. Elige si quieres editar sus detalles o eliminarla por completo.',
        onEdit: () {
          // El diálogo ya se cerró; comprobamos que la pantalla siga viva.
          if (!context.mounted) {
            return;
          }
          Navigator.pushNamed(context, '/edit_category', arguments: category);
        },
        onDelete: () async {
          if (!context.mounted) {
            return;
          }
          // Segundo paso: borrar una categoría no debe ser un solo toque.
          final confirmado = await showConfirmDeleteDialog(
            context,
            title: '¿Eliminar "${category.name}"?',
            message:
                'La categoría dejará de aparecer en tus listas y en las del '
                'otro dispositivo. Los movimientos que la usan se conservan, '
                'pero ya no se agruparán en ella. No se puede deshacer desde '
                'la app.',
          );
          if (!confirmado || !context.mounted) {
            return;
          }
          context.read<CategoryBloc>().add(
            DeleteCategoryEvent(category.remoteId),
          );
        },
      );
    },
  );
}
