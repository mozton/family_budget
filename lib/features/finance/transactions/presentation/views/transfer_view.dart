import 'package:family_budget/core/utils/amount_parser.dart';
import 'package:family_budget/core/widgets/custom_labeled_textfield.dart.dart';
import 'package:family_budget/core/widgets/date_time_picker.dart';
import 'package:family_budget/core/widgets/account_selector.dart';
import 'package:family_budget/features/finance/accounts/domain/entities/account_entity.dart';
import 'package:family_budget/features/finance/accounts/presentation/bloc/account_bloc.dart';
import 'package:family_budget/features/finance/accounts/presentation/bloc/account_event.dart';
import 'package:family_budget/features/finance/accounts/presentation/utils/account_dialogs.dart';
import 'package:family_budget/features/finance/categories/presentation/bloc/category_bloc.dart';
import 'package:family_budget/features/finance/categories/presentation/bloc/category_event.dart';
import 'package:family_budget/features/finance/transactions/presentation/bloc/transaction_bloc.dart';
import 'package:family_budget/features/finance/transactions/presentation/bloc/transaction_event.dart';
import 'package:family_budget/features/finance/transactions/presentation/bloc/transaction_state.dart';
import 'package:family_budget/features/finance/transactions/presentation/widgets/generic_button.dart';
import 'package:family_budget/features/finance/transactions/presentation/widgets/private_toggle.dart';
import 'package:family_budget/core/widgets/selection_title.dart';
import 'package:family_budget/features/finance/transactions/presentation/widgets/textfield_amount_input.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

class TransferView extends StatefulWidget {
  const TransferView({super.key});

  @override
  State<TransferView> createState() => _TransferViewState();
}

class _TransferViewState extends State<TransferView> {
  final TextEditingController amountController = TextEditingController();
  final TextEditingController noteController = TextEditingController();
  DateTime dateTime = DateTime.now();
  bool isPrivate = false;

  AccountEntity? fromAccount;
  AccountEntity? toAccount;
  bool _saving = false;
  int _mutationAtSave = 0;

  void _resetData(BuildContext context) {
    setState(() {
      amountController.clear();
      noteController.clear();
      isPrivate = false;
      fromAccount = null;
      toAccount = null;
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
      child: GestureDetector(
        onTap: () => FocusScope.of(context).unfocus(),
        child: SingleChildScrollView(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 20),
            child: Column(
              children: [
                TextfieldAmountInput(
                  color: const Color(0xFF3B82F6),
                  controller: amountController,
                ),

                const SizedBox(height: 15),
                const SelectionTitle(title: 'Transferir desde'),
                const SizedBox(height: 10),
                AccountSelector(
                  selectedAccountId: fromAccount?.id,
                  onAccountSelected: (account) {
                    setState(() => fromAccount = account);
                  },
                  onLongPress: (account) {
                    setState(() => fromAccount = account);
                    showAccountOptionsDialog(context, account);
                  },
                ),

                const SizedBox(height: 15),
                const SelectionTitle(title: 'Transferir a'),
                const SizedBox(height: 10),
                AccountSelector(
                  selectedAccountId: toAccount?.id,
                  onAccountSelected: (account) {
                    setState(() => toAccount = account);
                  },
                  onLongPress: (account) {
                    setState(() => toAccount = account);
                    showAccountOptionsDialog(context, account);
                  },
                ),

                const SizedBox(height: 20),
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
                  label: 'Registrar Transferencia',
                  onPressed: () {
                    if (fromAccount == null) {
                      _showError('Selecciona la cuenta de origen');
                      return;
                    }
                    if (toAccount == null) {
                      _showError('Selecciona la cuenta de destino');
                      return;
                    }
                    if (fromAccount!.id == toAccount!.id) {
                      _showError(
                        'Origen y destino no pueden ser la misma cuenta',
                      );
                      return;
                    }
                    if (amountController.text.isEmpty) {
                      _showError('Ingresa un monto');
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
                      AddTransferEvent(
                        amount: amount,
                        note: noteController.text,
                        date: dateTime,
                        isPrivate: isPrivate,
                        icon: Icons.swap_horiz,
                        color: Colors.blue,
                        sourceAccount: fromAccount!,
                        destinationAccount: toAccount!,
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
        ),
      ),
    );
  }
}
