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
import 'package:family_budget/features/finance/accounts/presentation/widgets/currency_selector.dart';
import 'package:family_budget/features/finance/transactions/presentation/bloc/transaction_bloc.dart';
import 'package:family_budget/features/finance/transactions/presentation/bloc/transaction_event.dart';
import 'package:family_budget/features/finance/transactions/presentation/bloc/transaction_state.dart';
import 'package:family_budget/features/finance/transactions/presentation/widgets/generic_button.dart';
import 'package:family_budget/features/finance/transactions/presentation/widgets/private_toggle.dart';
import 'package:family_budget/core/widgets/selection_title.dart';
import 'package:family_budget/features/finance/transactions/presentation/widgets/textfield_amount_input.dart';
import 'package:flutter/material.dart';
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

  AccountEntity? selectedAccount;
  CategoryEntity? selectedCategory;
  bool _saving = false;
  int _mutationAtSave = 0;

  void _resetData(BuildContext context) {
    setState(() {
      amountController.clear();
      noteController.clear();
      isPrivate = false;
      currency = Currencies.dop;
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
                    onPressed: () {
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

                      _mutationAtSave = context
                          .read<TransactionBloc>()
                          .state
                          .mutationCount;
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
                        ),
                      );
                    },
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
