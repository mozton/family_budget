import 'package:family_budget/core/utils/app_icons.dart';
import 'package:family_budget/core/widgets/color_picker.dart';
import 'package:family_budget/features/auth/presentation/bloc/auth_bloc.dart';
import 'package:family_budget/features/finance/goals/domain/entities/goal_entity.dart';
import 'package:family_budget/features/finance/goals/presentation/bloc/goal_bloc.dart';
import 'package:family_budget/features/finance/goals/presentation/bloc/goal_event.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';
import 'package:uuid/uuid.dart';

/// Crear o editar una meta.
///
/// No pide cuenta: la meta no guarda dinero. La cuenta de ahorro se crea sola
/// en el primer aporte.
class GoalFormScreen extends StatefulWidget {
  final GoalEntity? goal;

  const GoalFormScreen({super.key, this.goal});

  @override
  State<GoalFormScreen> createState() => _GoalFormScreenState();
}

class _GoalFormScreenState extends State<GoalFormScreen> {
  late final TextEditingController _name;
  late final TextEditingController _target;
  late IconData _icon;
  late Color _color;
  late bool _isPrivate;
  late bool _isArchived;
  DateTime? _targetDate;

  static const _purple = Color(0xFF7C3AED);

  bool get _isEditing => widget.goal != null;

  @override
  void initState() {
    super.initState();
    final goal = widget.goal;
    _name = TextEditingController(text: goal?.name ?? '');
    _target = TextEditingController(
      text: goal == null
          ? ''
          : goal.targetAmount == goal.targetAmount.roundToDouble()
          ? goal.targetAmount.toStringAsFixed(0)
          : goal.targetAmount.toStringAsFixed(2),
    );
    _icon = goal?.icon ?? TablerIcons.target;
    _color = goal?.color ?? _purple;
    _isPrivate = goal?.isPrivate ?? false;
    _isArchived = goal?.isArchived ?? false;
    _targetDate = goal?.targetDate;
  }

  @override
  void dispose() {
    _name.dispose();
    _target.dispose();
    super.dispose();
  }

  void _save() {
    final name = _name.text.trim();
    final target = double.tryParse(_target.text.replaceAll(',', '.')) ?? 0;

    if (name.isEmpty) {
      _error('Ponle un nombre a la meta.');
      return;
    }
    if (target <= 0) {
      _error('El objetivo debe ser mayor que cero.');
      return;
    }

    final goal = GoalEntity(
      id: widget.goal?.id ?? '',
      remoteId: widget.goal?.remoteId ?? const Uuid().v4(),
      name: name,
      targetAmount: target,
      targetDate: _targetDate,
      icon: _icon,
      color: _color,
      isArchived: _isArchived,
      isPrivate: _isPrivate,
      ownerId:
          widget.goal?.ownerId ??
          context.read<AuthBloc>().state.user?.uid ??
          '',
      vaultId: widget.goal?.vaultId,
      updatedAt: widget.goal?.updatedAt,
    );

    final bloc = context.read<GoalBloc>();
    if (_isEditing) {
      bloc.add(UpdateGoalEvent(goal));
    } else {
      bloc.add(CreateGoalEvent(goal));
    }
    Navigator.of(context).pop();
  }

  void _error(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(content: Text(message), backgroundColor: const Color(0xFFEF4444)),
      );
  }

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _targetDate ?? now.add(const Duration(days: 90)),
      firstDate: now,
      lastDate: DateTime(now.year + 20),
      helpText: 'Fecha objetivo',
    );
    if (picked != null) {
      setState(() => _targetDate = picked);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFFDFBFF),
      appBar: AppBar(
        backgroundColor: const Color(0xFFFDFBFF),
        elevation: 0,
        scrolledUnderElevation: 0,
        foregroundColor: const Color(0xFF1F2937),
        title: Text(
          _isEditing ? 'Editar meta' : 'Nueva meta',
          style: GoogleFonts.quicksand(
            fontSize: 17,
            fontWeight: FontWeight.bold,
          ),
        ),
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(24, 8, 24, 32),
          children: [
            _label('NOMBRE'),
            TextField(
              controller: _name,
              textCapitalization: TextCapitalization.sentences,
              style: GoogleFonts.quicksand(fontWeight: FontWeight.w600),
              decoration: _decoration('¿Para qué estás ahorrando?'),
            ),
            const SizedBox(height: 20),
            _label('OBJETIVO (DOP)'),
            TextField(
              controller: _target,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              inputFormatters: [
                FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]')),
              ],
              style: GoogleFonts.quicksand(fontWeight: FontWeight.w600),
              decoration: _decoration('60000'),
            ),
            const SizedBox(height: 20),
            _label('FECHA OBJETIVO (OPCIONAL)'),
            GestureDetector(
              onTap: _pickDate,
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 16,
                ),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: const Color(0xFFE5E7EB)),
                ),
                child: Row(
                  children: [
                    const Icon(
                      TablerIcons.calendar,
                      size: 18,
                      color: _purple,
                    ),
                    const SizedBox(width: 10),
                    Text(
                      _targetDate == null
                          ? 'Sin fecha'
                          : DateFormat('dd/MM/yyyy').format(_targetDate!),
                      style: GoogleFonts.quicksand(
                        fontWeight: FontWeight.w600,
                        color: const Color(0xFF1F2937),
                      ),
                    ),
                    const Spacer(),
                    if (_targetDate != null)
                      GestureDetector(
                        onTap: () => setState(() => _targetDate = null),
                        child: Icon(
                          TablerIcons.x,
                          size: 16,
                          color: Colors.grey[400],
                        ),
                      ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 20),
            _label('ICONO'),
            Wrap(
              spacing: 10,
              runSpacing: 10,
              children: [
                for (final icon in AppIcons.categoryIcons)
                  GestureDetector(
                    onTap: () => setState(() => _icon = icon),
                    child: Container(
                      width: 44,
                      height: 44,
                      decoration: BoxDecoration(
                        color: icon == _icon
                            ? _color.withValues(alpha: 0.15)
                            : Colors.white,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: icon == _icon
                              ? _color
                              : const Color(0xFFF3F4F6),
                        ),
                      ),
                      child: Icon(
                        icon,
                        size: 20,
                        color: icon == _icon ? _color : Colors.grey[500],
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 20),
            ColorPicker(
              title: 'COLOR',
              initialColor: _color,
              onColorSelected: (color) => setState(() => _color = color),
            ),
            const SizedBox(height: 12),
            _switchTile(
              title: 'Meta privada',
              subtitle: 'Solo tú la verás. Los aportes también serán privados.',
              value: _isPrivate,
              onChanged: (value) => setState(() => _isPrivate = value),
            ),
            if (_isEditing)
              _switchTile(
                title: 'Archivada',
                subtitle: 'Deja de pedir aportes. El dinero no se mueve.',
                value: _isArchived,
                onChanged: (value) => setState(() => _isArchived = value),
              ),
            const SizedBox(height: 24),
            FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: _purple,
                padding: const EdgeInsets.symmetric(vertical: 16),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                ),
              ),
              onPressed: _save,
              child: Text(
                _isEditing ? 'Guardar cambios' : 'Crear meta',
                style: GoogleFonts.quicksand(
                  fontWeight: FontWeight.bold,
                  fontSize: 15,
                ),
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Los aportes salen de una de tus cuentas y se guardan en '
              '"Ahorros" (se crea sola la primera vez).',
              textAlign: TextAlign.center,
              style: GoogleFonts.quicksand(
                fontSize: 10,
                fontWeight: FontWeight.w600,
                color: Colors.grey[400],
                height: 1.35,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _label(String text) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8, left: 4),
      child: Text(
        text,
        style: GoogleFonts.quicksand(
          fontSize: 10,
          fontWeight: FontWeight.bold,
          color: Colors.grey[400],
          letterSpacing: 1.4,
        ),
      ),
    );
  }

  InputDecoration _decoration(String hint) {
    return InputDecoration(
      hintText: hint,
      filled: true,
      fillColor: Colors.white,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: Color(0xFFE5E7EB)),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: Color(0xFFE5E7EB)),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: _purple, width: 1.5),
      ),
    );
  }

  Widget _switchTile({
    required String title,
    required String subtitle,
    required bool value,
    required ValueChanged<bool> onChanged,
  }) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFF3F4F6)),
      ),
      child: SwitchListTile(
        value: value,
        onChanged: onChanged,
        contentPadding: EdgeInsets.zero,
        activeThumbColor: _purple,
        title: Text(
          title,
          style: GoogleFonts.quicksand(
            fontWeight: FontWeight.bold,
            fontSize: 13,
            color: const Color(0xFF1F2937),
          ),
        ),
        subtitle: Text(
          subtitle,
          style: GoogleFonts.quicksand(
            fontSize: 10,
            fontWeight: FontWeight.w600,
            color: Colors.grey[500],
          ),
        ),
      ),
    );
  }
}
