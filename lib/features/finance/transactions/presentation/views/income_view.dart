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

class IncomeView extends StatefulWidget {
  const IncomeView({super.key});

  @override
  State<IncomeView> createState() => _IncomeViewState();
}

class _IncomeViewState extends State<IncomeView> {
  final TextEditingController amountController = TextEditingController();
  final TextEditingController noteController = TextEditingController();
  DateTime dateTime = DateTime.now();
  bool isPrivate = false;
  String currency = Currencies.dop;

  // Variables locales para almacenar las entidades seleccionadas
  CategoryEntity? selectedCategory;
  AccountEntity? selectedAccount;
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
                  TextfieldAmountInput(
                    color: const Color(0xFF10B981),
                    controller: amountController,
                    currency: currency,
                  ),
                  const SizedBox(height: 15),
                  CurrencySelector(
                    selected: currency,
                    onChanged: (code) => setState(() => currency = code),
                  ),
                  const SizedBox(height: 15),

                  const SelectionTitle(title: 'CATEGORÍA'),
                  const SizedBox(height: 10),

                  // ── Category Selector ─────────────────────────────────────────
                  CategorySelector(
                    type: CategoryType.income,
                    selectedCategoryId: selectedCategory?.id,
                    onCategorySelected: (category) {
                      setState(() => selectedCategory = category);
                    },
                    onLongPress: (CategoryEntity category) {
                      setState(() {
                        selectedCategory = category;
                      });
                      showCategoryOptionsDialog(context, category);
                    },
                  ),
                  const SizedBox(height: 10),

                  const SelectionTitle(title: 'CUENTA (donde ingreso)'),

                  // ── Account Selector ─────────────────────────────────────────
                  AccountSelector(
                    currency: currency,
                    selectedAccountId: selectedAccount?.id,
                    onAccountSelected: (account) {
                      setState(() => selectedAccount = account);
                    },
                    onLongPress: (account) {
                      setState(() {
                        selectedAccount = account;
                      });
                      showAccountOptionsDialog(context, account);
                    },
                  ),
                  const SizedBox(height: 25),

                  CustomLabeledTextField(
                    label: "Nota / Descripción",
                    hint: "¿En qué lo usaste?",
                    controller: noteController,
                  ),
                  const SizedBox(height: 15),

                  DateTimePicker(
                    selectedDate: dateTime,
                    onDateSelected: (date) => setState(() => dateTime = date),
                  ),
                  const SizedBox(height: 15),

                  PrivateToggle(
                    isPrivate: isPrivate,
                    onPrivateChanged: (v) => setState(() => isPrivate = v),
                  ),
                  const SizedBox(height: 15),

                  AnimatedGenericButton(
                    label: 'Registrar Ingreso',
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
                        AddIncomeEvent(
                          amount: amount,
                          currency: currency,
                          note: noteController.text,
                          date: dateTime,
                          isPrivate: isPrivate,
                          icon: selectedCategory!.icon,
                          color: selectedCategory!.color ?? Colors.green,
                          category: selectedCategory!,
                          account: selectedAccount!,
                          vaultId: 0,
                        ),
                      );
                    },
                    colors: const [Color(0xFFA18CD1), Color(0xFFFBC2EB)],
                    isLoading: _saving,
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}
