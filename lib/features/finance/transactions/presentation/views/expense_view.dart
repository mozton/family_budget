import 'package:family_budget/core/utils/amount_parser.dart';
import 'package:family_budget/core/widgets/custom_labeled_textfield.dart.dart';
import 'package:family_budget/core/widgets/date_time_picker.dart';
import 'package:family_budget/core/widgets/account_selector.dart';
import 'package:family_budget/features/finance/accounts/domain/entities/account_entity.dart';
import 'package:family_budget/features/finance/accounts/presentation/bloc/account_bloc.dart';
import 'package:family_budget/features/finance/accounts/presentation/bloc/account_event.dart';
import 'package:family_budget/features/finance/accounts/presentation/utils/account_dialogs.dart';
import 'package:family_budget/features/finance/categories/domain/entities/category_entity.dart';
import 'package:family_budget/features/finance/categories/presentation/bloc/category_bloc.dart';
import 'package:family_budget/features/finance/categories/presentation/bloc/category_event.dart';
import 'package:family_budget/features/finance/categories/presentation/bloc/category_state.dart';
import 'package:family_budget/features/finance/categories/presentation/utils/categories_dialogs.dart';
import 'package:family_budget/features/finance/categories/presentation/widgets/category_selector.dart';
import 'package:family_budget/core/currency/currency.dart';
import 'package:family_budget/core/settings/app_settings.dart';
import 'package:family_budget/core/settings/voice_settings.dart';
import 'package:family_budget/features/finance/transactions/domain/voice/voice_parser.dart';
import 'package:family_budget/features/finance/transactions/presentation/widgets/voice_entry.dart';
import 'package:uuid/uuid.dart';
import 'package:family_budget/features/finance/accounts/presentation/widgets/currency_selector.dart';
import 'package:family_budget/features/finance/transactions/presentation/bloc/transaction_bloc.dart';
import 'package:family_budget/features/finance/transactions/presentation/bloc/transaction_event.dart';
import 'package:family_budget/features/finance/transactions/presentation/bloc/transaction_state.dart';
import 'package:family_budget/features/finance/transactions/presentation/widgets/generic_button.dart';
import 'package:family_budget/features/finance/transactions/presentation/widgets/private_toggle.dart';
import 'package:family_budget/core/widgets/selection_title.dart';
import 'package:family_budget/features/finance/transactions/presentation/widgets/textfield_amount_input.dart';
import 'package:flutter/material.dart' hide Text;
import 'package:family_budget/core/l10n/app_text.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

class ExpenseView extends StatefulWidget {
  const ExpenseView({super.key});

  @override
  State<ExpenseView> createState() => _ExpenseViewState();
}

class _ExpenseViewState extends State<ExpenseView> {
  final TextEditingController amountController = TextEditingController();
  final TextEditingController noteController = TextEditingController();
  DateTime dateTime = DateTime.now();
  bool isPrivate = false;
  String currency = Currencies.dop;

  @override
  void initState() {
    super.initState();
    // Moneda principal de Perfil como valor por defecto del formulario.
    currency = AppSettings.instance.primaryCurrency;
  }

  AccountEntity? selectedAccount;
  CategoryEntity? selectedCategory;
  bool _saving = false;
  int _mutationAtSave = 0;

  AccountEntity? _findAccountByName(String? name) {
    if (name == null) return null;
    for (final account in context.read<AccountBloc>().state.accounts) {
      if (account.name == name) return account;
    }
    return null;
  }

  CategoryEntity? _findCategoryByName(String? name) {
    if (name == null) return null;
    for (final category in context.read<CategoryBloc>().state.categories) {
      if (category.type == CategoryType.expense && category.name == name) {
        return category;
      }
    }
    return null;
  }

  Future<void> _onVoiceCommand(VoiceParsedCommand command) async {
    final category = _findCategoryByName(command.categoryName);
    final account = _findAccountByName(command.accountName);
    setState(() {
      if (command.amount != null) {
        amountController.text = command.amount!.toStringAsFixed(2);
      }
      if (command.currency != null) currency = command.currency!;
      if (command.note.isNotEmpty) noteController.text = command.note;
      if (category != null) selectedCategory = category;
      if (account != null) selectedAccount = account;
    });
    if (command.kind != null && command.kind != VoiceKind.expense) {
      _showError(command.kind == VoiceKind.income
            ? 'Parece un ingreso: cambia a la pestaña Ingreso si es así.'
            : 'Parece una transferencia: cambia a la pestaña Transferir si es así.',);
    }
    if (command.doubts.isNotEmpty) _showError(command.doubts.first);
    final autoSave = await VoiceSettings.autoSaveEnabled();
    if (!mounted) return;
    var decision = VoiceDecision.save;
    if (!(autoSave && command.confident)) {
      decision = await showVoiceDecisionSheet(
        context,
        title: command.kind == VoiceKind.income
            ? '¿Registrar ingreso?'
            : '¿Registrar gasto?',
        lines: [
          if (command.amount != null)
            '${command.currency ?? currency} ${command.amount!.toStringAsFixed(2)}',
          if (category != null) 'Categoría: ${category.name}',
          if (account != null) 'Cuenta: ${account.name}',
          if (noteController.text.isNotEmpty) 'Nota: ${noteController.text}',
        ],
        doubts: command.doubts,
      );
    }
    if (!mounted) return;
    if (decision == VoiceDecision.save) _saveVoice(command);
  }

  void _saveVoice(VoiceParsedCommand command) {
    if (selectedCategory == null || selectedAccount == null) {
      _showError('Revisa la categoría y la cuenta: falta alguna.');
      return;
    }
    if (parseAmount(amountController.text) <= 0) {
      _showError('El monto debe ser mayor a cero');
      return;
    }
    if (VoiceDedupe.isDuplicate(command)) {
      _showError('Ese movimiento ya se registró.');
      return;
    }
    final remoteId = const Uuid().v4();
    _submit(remoteId: remoteId);
    showVoiceSavedSnack(context, label: 'Gasto guardado', remoteId: remoteId);
  }

  void _submit({String? remoteId}) {
    if (selectedCategory == null) {
      _showError('Por favor selecciona una categoría');
      return;
    }
    if (selectedAccount == null) {
      _showError('Por favor selecciona la cuenta');
      return;
    }
    final amount = parseAmount(amountController.text);
    if (amount <= 0) {
      _showError('El monto debe ser mayor a cero');
      return;
    }

    _mutationAtSave = context.read<TransactionBloc>().state.mutationCount;
    setState(() => _saving = true);
    context.read<TransactionBloc>().add(
      AddExpenseEvent(
        amount: amount,
        currency: currency,
        note: noteController.text,
        date: dateTime,
        isPrivate: isPrivate,
        icon: selectedCategory!.icon,
        color: selectedCategory!.color ?? Colors.orange,
        category: selectedCategory!,
        account: selectedAccount!,
        vaultId: 0,
        remoteId: remoteId,
      ),
    );
  }

  void _resetData(BuildContext context) {
    setState(() {
      amountController.clear();
      noteController.clear();
      isPrivate = false;
      currency = AppSettings.instance.primaryCurrency;
      selectedAccount = null;
      selectedCategory = null;
      FocusScope.of(context).unfocus();
    });
  }

  void _showError(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message), backgroundColor: Colors.red),
    );
  }

  @override
  void dispose() {
    amountController.dispose();
    noteController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return BlocListener<TransactionBloc, TransactionState>(
      listenWhen: (previous, current) =>
          previous.mutationCount != current.mutationCount ||
          previous.errorMessage != current.errorMessage,
      listener: (context, state) {
        if (state.errorMessage != null) {
          if (_saving) {
            setState(() => _saving = false);
          }
          _showError(state.errorMessage!);
          return;
        }

        if (state.isLoading) {
          return;
        }

        if (state.mutationCount > 0) {
          context.read<AccountBloc>().add(LoadAccountsEvent());
          context.read<CategoryBloc>().add(LoadCategoriesEvent());
          if (_saving && state.mutationCount > _mutationAtSave) {
            setState(() => _saving = false);
            _resetData(context);
            Navigator.pop(context);
          }
        }
      },
      child: BlocBuilder<CategoryBloc, CategoryState>(
        builder: (context, state) {
          return GestureDetector(
            onTap: () => FocusScope.of(context).unfocus(),
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 20),
              child: Column(
                children: [
                  // ── Monto ──────────────────────────────────────────
                  VoiceEntryButton(
                    expectedKind: VoiceKind.expense,
                    onParsed: _onVoiceCommand,
                  ),
                  TextfieldAmountInput(
                    color: const Color(0xFFF87171),
                    controller: amountController,
                    currency: currency,
                  ),
                  const SizedBox(height: 15),
                  CurrencySelector(
                    selected: currency,
                    onChanged: (code) => setState(() => currency = code),
                  ),
                  const SizedBox(height: 20),

                  // ── Cuenta ─────────────────────────────────────────
                  const SelectionTitle(title: 'CUENTA (con que pagaste)'),
                  const SizedBox(height: 10),
                  AccountSelector(
                    currency: currency,
                    selectedAccountId: selectedAccount?.id,
                    onAccountSelected: (account) {
                      setState(() => selectedAccount = account);
                    },
                    onLongPress: (account) {
                      setState(() => selectedAccount = account);
                      showAccountOptionsDialog(context, account);
                    },
                  ),
                  const SizedBox(height: 20),

                  // ── Categoría ──────────────────────────────────────
                  const SelectionTitle(title: 'CATEGORÍA'),
                  const SizedBox(height: 10),
                  CategorySelector(
                    type: CategoryType.expense,
                    selectedCategoryId: selectedCategory?.id,
                    onCategorySelected: (category) {
                      setState(() => selectedCategory = category);
                    },
                    onLongPress: (CategoryEntity category) {
                      setState(() => selectedCategory = category);
                      showCategoryOptionsDialog(context, category);
                    },
                  ),
                  const SizedBox(height: 15),

                  // ── Nota ───────────────────────────────────────────
                  CustomLabeledTextField(
                    label: 'Nota / Descripción',
                    hint: '¿En qué lo usaste?',
                    controller: noteController,
                  ),
                  const SizedBox(height: 15),

                  // ── Fecha ──────────────────────────────────────────
                  DateTimePicker(
                    selectedDate: dateTime,
                    onDateSelected: (date) => setState(() => dateTime = date),
                  ),
                  const SizedBox(height: 10),

                  // ── Privado ────────────────────────────────────────
                  PrivateToggle(
                    isPrivate: isPrivate,
                    onPrivateChanged: (v) => setState(() => isPrivate = v),
                  ),
                  const SizedBox(height: 20),

                  // ── Botón Guardar ──────────────────────────────────
                  AnimatedGenericButton(
                    label: 'Registrar Gasto',
                    onPressed: _submit,
                    colors: const [Color(0xFFA18CD1), Color(0xFFFBC2EB)],
                    isLoading: _saving,
                  ),
                  const SizedBox(height: 40),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}
