import 'package:family_budget/core/utils/amount_parser.dart';
import 'package:family_budget/core/widgets/account_selector.dart';
import 'package:family_budget/core/widgets/custom_labeled_textfield.dart.dart';
import 'package:family_budget/core/widgets/date_time_picker.dart';
import 'package:family_budget/core/widgets/selection_title.dart';
import 'package:family_budget/features/finance/accounts/domain/entities/account_entity.dart';
import 'package:family_budget/features/finance/accounts/presentation/bloc/account_bloc.dart';
import 'package:family_budget/features/finance/accounts/presentation/bloc/account_event.dart';
import 'package:family_budget/features/finance/accounts/presentation/utils/account_dialogs.dart';
import 'package:family_budget/features/finance/categories/domain/entities/category_entity.dart';
import 'package:family_budget/features/finance/categories/presentation/bloc/category_bloc.dart';
import 'package:family_budget/features/finance/categories/presentation/bloc/category_event.dart';
import 'package:family_budget/features/finance/categories/presentation/utils/categories_dialogs.dart';
import 'package:family_budget/features/finance/categories/presentation/widgets/category_selector.dart';
import 'package:family_budget/features/finance/transactions/domain/entities/expense_entity.dart';
import 'package:family_budget/features/finance/transactions/domain/entities/income_entity.dart';
import 'package:family_budget/features/finance/transactions/domain/entities/transaction_entity.dart';
import 'package:family_budget/features/finance/transactions/domain/entities/transfer_entity.dart';
import 'package:family_budget/features/finance/transactions/presentation/bloc/transaction_bloc.dart';
import 'package:family_budget/features/finance/transactions/presentation/bloc/transaction_event.dart';
import 'package:family_budget/features/finance/transactions/presentation/bloc/transaction_state.dart';
import 'package:family_budget/features/finance/transactions/presentation/widgets/generic_button.dart';
import 'package:family_budget/features/finance/transactions/presentation/widgets/private_toggle.dart';
import 'package:family_budget/features/finance/transactions/presentation/widgets/textfield_amount_input.dart';
import 'package:flutter/material.dart' hide Text;
import 'package:family_budget/core/l10n/app_text.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:google_fonts/google_fonts.dart';

class EditTransactionScreen extends StatefulWidget {
  final TransactionEntity transaction;

  const EditTransactionScreen({super.key, required this.transaction});

  @override
  State<EditTransactionScreen> createState() => _EditTransactionScreenState();
}

class _EditTransactionScreenState extends State<EditTransactionScreen> {
  late final TextEditingController _amountController;
  late final TextEditingController _noteController;
  late final TextEditingController _toAmountController;
  late DateTime _date;
  late bool _isPrivate;

  String? _accountId;
  String? _categoryId;
  String? _fromAccountId;
  String? _toAccountId;

  bool _saving = false;
  int _mutationAtSave = 0;

  @override
  void initState() {
    super.initState();
    final transaction = widget.transaction;
    _amountController = TextEditingController(
      text: transaction.amount.toStringAsFixed(2),
    );
    _noteController = TextEditingController(text: transaction.note);
    _toAmountController = TextEditingController(
      text: transaction is TransferEntity && transaction.toAmount != null
          ? transaction.toAmount!.toStringAsFixed(2)
          : '',
    );
    _date = transaction.date;
    _isPrivate = transaction.isPrivate;

    if (transaction is ExpenseEntity) {
      _accountId = transaction.accountId;
      _categoryId = transaction.categoryId;
    } else if (transaction is IncomeEntity) {
      _accountId = transaction.accountId;
      _categoryId = transaction.categoryId;
    } else if (transaction is TransferEntity) {
      _fromAccountId = transaction.fromAccountId;
      _toAccountId = transaction.toAccountId;
    }
  }

  @override
  void dispose() {
    _amountController.dispose();
    _noteController.dispose();
    _toAmountController.dispose();
    super.dispose();
  }

  bool get _isTransfer => widget.transaction is TransferEntity;

  String get _title {
    if (widget.transaction is ExpenseEntity) {
      return 'Editar Gasto';
    }
    if (widget.transaction is IncomeEntity) {
      return 'Editar Ingreso';
    }
    return 'Editar Transferencia';
  }

  void _showError(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: const Color(0xFFEF4444),
      ),
    );
  }

  void _save() {
    final amount = parseAmount(_amountController.text);
    if (amount <= 0) {
      _showError('El monto debe ser mayor a cero');
      return;
    }

    final transaction = widget.transaction;
    TransactionEntity updated;

    if (transaction is ExpenseEntity) {
      if (_accountId == null || _accountId!.isEmpty) {
        _showError('Selecciona la cuenta');
        return;
      }
      if (_categoryId == null || _categoryId!.isEmpty) {
        _showError('Selecciona la categoría');
        return;
      }
      updated = ExpenseEntity(
        id: transaction.id,
        remoteId: transaction.remoteId,
        amount: amount,
        note: _noteController.text.trim(),
        date: _date,
        isPrivate: _isPrivate,
        ownerId: transaction.ownerId,
        vaultId: transaction.vaultId,
        // Editar un aporte no debe desligarlo de su meta: si se pierde la
        // etiqueta, el progreso de la meta baja de golpe aunque el dinero
        // siga en la cuenta de ahorro.
        goalRemoteId: transaction.goalRemoteId,
        currency: transaction.currency,
        fxRate: transaction.fxRate,
        fxDate: transaction.fxDate,
        accountId: _accountId!,
        categoryId: _categoryId!,
      );
    } else if (transaction is IncomeEntity) {
      if (_accountId == null || _accountId!.isEmpty) {
        _showError('Selecciona la cuenta');
        return;
      }
      if (_categoryId == null || _categoryId!.isEmpty) {
        _showError('Selecciona la categoría');
        return;
      }
      updated = IncomeEntity(
        id: transaction.id,
        remoteId: transaction.remoteId,
        amount: amount,
        note: _noteController.text.trim(),
        date: _date,
        isPrivate: _isPrivate,
        ownerId: transaction.ownerId,
        vaultId: transaction.vaultId,
        // Editar un aporte no debe desligarlo de su meta: si se pierde la
        // etiqueta, el progreso de la meta baja de golpe aunque el dinero
        // siga en la cuenta de ahorro.
        goalRemoteId: transaction.goalRemoteId,
        currency: transaction.currency,
        fxRate: transaction.fxRate,
        fxDate: transaction.fxDate,
        accountId: _accountId!,
        categoryId: _categoryId!,
      );
    } else if (transaction is TransferEntity) {
      if (_fromAccountId == null || _fromAccountId!.isEmpty) {
        _showError('Selecciona la cuenta de origen');
        return;
      }
      if (_toAccountId == null || _toAccountId!.isEmpty) {
        _showError('Selecciona la cuenta de destino');
        return;
      }
      if (_fromAccountId == _toAccountId) {
        _showError('Origen y destino no pueden ser la misma cuenta');
        return;
      }
      final accounts = context.read<AccountBloc>().state.accounts;
      double? toAmount;
      if (_isCrossCurrency(accounts)) {
        toAmount = parseAmount(_toAmountController.text);
        if (toAmount <= 0) {
          final to = _accountRef(accounts, _toAccountId);
          _showError(
            to == null
                ? 'Indica cuánto recibirá la cuenta destino'
                : 'Indica cuánto recibirá ${to.name}',
          );
          return;
        }
      }
      updated = TransferEntity(
        id: transaction.id,
        remoteId: transaction.remoteId,
        amount: amount,
        note: _noteController.text.trim(),
        date: _date,
        isPrivate: _isPrivate,
        ownerId: transaction.ownerId,
        vaultId: transaction.vaultId,
        // Editar un aporte no debe desligarlo de su meta: si se pierde la
        // etiqueta, el progreso de la meta baja de golpe aunque el dinero
        // siga en la cuenta de ahorro.
        goalRemoteId: transaction.goalRemoteId,
        currency: transaction.currency,
        fxRate: transaction.fxRate,
        fxDate: transaction.fxDate,
        fromAccountId: _fromAccountId!,
        toAccountId: _toAccountId!,
        // En una transferencia entre monedas, el monto de destino es parte del
        // movimiento. En la misma moneda la capa de datos lo anula.
        toAmount: toAmount ?? transaction.toAmount,
      );
    } else {
      _showError('Tipo de movimiento no soportado');
      return;
    }

    _mutationAtSave = context.read<TransactionBloc>().state.mutationCount;
    setState(() => _saving = true);
    context.read<TransactionBloc>().add(UpdateTransactionEvent(updated));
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

        if (_saving && state.mutationCount > _mutationAtSave) {
          context.read<AccountBloc>().add(LoadAccountsEvent());
          context.read<CategoryBloc>().add(LoadCategoriesEvent());
          setState(() => _saving = false);
          Navigator.pop(context);
        }
      },
      child: Scaffold(
        backgroundColor: const Color(0xFFFDFBFF),
        appBar: AppBar(
          backgroundColor: Colors.transparent,
          elevation: 0,
          leading: IconButton(
            icon: const Icon(TablerIcons.arrow_back, color: Colors.grey),
            onPressed: () => Navigator.pop(context),
          ),
          title: Text(
            _title,
            style: GoogleFonts.quicksand(
              color: const Color(0xFF1F2937),
              fontWeight: FontWeight.bold,
            ),
          ),
          centerTitle: true,
        ),
        body: GestureDetector(
          onTap: () => FocusScope.of(context).unfocus(),
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 20),
            child: Column(
              children: [
                TextfieldAmountInput(
                  color: _isTransfer
                      ? const Color(0xFF3B82F6)
                      : widget.transaction is IncomeEntity
                      ? const Color(0xFF10B981)
                      : const Color(0xFFF87171),
                  controller: _amountController,
                  currency: widget.transaction.currency,
                ),
                const SizedBox(height: 20),
                ..._buildSelectionFields(context),
                CustomLabeledTextField(
                  label: 'Nota / Descripción',
                  hint: '¿En qué lo usaste?',
                  controller: _noteController,
                ),
                const SizedBox(height: 15),
                DateTimePicker(
                  selectedDate: _date,
                  onDateSelected: (date) => setState(() => _date = date),
                ),
                const SizedBox(height: 15),
                PrivateToggle(
                  isPrivate: _isPrivate,
                  onPrivateChanged: (value) =>
                      setState(() => _isPrivate = value),
                ),
                const SizedBox(height: 20),
                AnimatedGenericButton(
                  label: 'Guardar Cambios',
                  onPressed: _save,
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

  AccountEntity? _accountRef(List<AccountEntity> accounts, String? ref) {
    if (ref == null || ref.isEmpty) return null;
    for (final account in accounts) {
      if (account.id == ref || account.remoteId == ref) return account;
    }
    return null;
  }

  /// La transferencia guardada es un cambio de moneda (lleva monto destino).
  bool _isCrossCurrency(List<AccountEntity> accounts) {
    final transaction = widget.transaction;
    return transaction is TransferEntity && transaction.toAmount != null;
  }

  /// Moneda que recibe el destino en un cambio de moneda.
  String _toCurrency() {
    final transaction = widget.transaction;
    final from = transaction is TransferEntity ? transaction.currency : 'DOP';
    return from == 'USD' ? 'DOP' : 'USD';
  }

  List<Widget> _buildCrossCurrencyField(BuildContext context) {
    final accounts = context.watch<AccountBloc>().state.accounts;
    if (!_isCrossCurrency(accounts)) return const [];

    final to = _accountRef(accounts, _toAccountId);
    final text = _toAmountController.text;
    final toCurrency = _toCurrency();
    return [
      const SizedBox(height: 16),
      CustomLabeledTextField(
        label: 'Monto a recibir ($toCurrency)',
        hint: to == null ? 'Cuánto entra en la cuenta destino' : 'Cuánto entra en ${to.name}',
        controller: _toAmountController,
        keyboardType: const TextInputType.numberWithOptions(decimal: true),
      ),
      if (text.trim().isEmpty)
        Padding(
          padding: const EdgeInsets.only(top: 6),
          child: Text(
            'Escríbelo según la tasa que vayas a usar (por ejemplo, la de tu banco).',
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w600,
              color: Colors.grey[500],
            ),
          ),
        ),
    ];
  }

  List<Widget> _buildSelectionFields(BuildContext context) {
    final transaction = widget.transaction;

    if (transaction is TransferEntity) {
      return [
        const SelectionTitle(title: 'Transferir desde'),
        const SizedBox(height: 10),
        AccountSelector(
          currency: transaction.currency,
          selectedAccountId: _fromAccountId,
          onAccountSelected: (account) {
            setState(() => _fromAccountId = account.remoteId);
          },
          onLongPress: (account) {
            setState(() => _fromAccountId = account.remoteId);
            showAccountOptionsDialog(context, account);
          },
        ),
        const SizedBox(height: 16),
        const SelectionTitle(title: 'Transferir a'),
        const SizedBox(height: 10),
        AccountSelector(
          currency: _toCurrency(),
          selectedAccountId: _toAccountId,
          onAccountSelected: (account) {
            setState(() => _toAccountId = account.remoteId);
          },
          onLongPress: (account) {
            setState(() => _toAccountId = account.remoteId);
            showAccountOptionsDialog(context, account);
          },
        ),
        ..._buildCrossCurrencyField(context),
        const SizedBox(height: 20),
      ];
    }

    if (transaction is ExpenseEntity) {
      return [
        const SelectionTitle(title: 'Cuenta (con la que pagaste)'),
        const SizedBox(height: 10),
        AccountSelector(
          currency: transaction.currency,
          selectedAccountId: _accountId,
          onAccountSelected: (account) {
            setState(() => _accountId = account.remoteId);
          },
          onLongPress: (account) {
            setState(() => _accountId = account.remoteId);
            showAccountOptionsDialog(context, account);
          },
        ),
        const SizedBox(height: 20),
        const SelectionTitle(title: 'Categoría'),
        const SizedBox(height: 10),
        CategorySelector(
          type: CategoryType.expense,
          selectedCategoryId: _categoryId,
          onCategorySelected: (category) {
            setState(() => _categoryId = category.remoteId);
          },
          onLongPress: (category) {
            setState(() => _categoryId = category.remoteId);
            showCategoryOptionsDialog(context, category);
          },
        ),
        const SizedBox(height: 20),
      ];
    }

    return [
      const SelectionTitle(title: 'Categoría'),
      const SizedBox(height: 10),
      CategorySelector(
        type: CategoryType.income,
        selectedCategoryId: _categoryId,
        onCategorySelected: (category) {
          setState(() => _categoryId = category.remoteId);
        },
        onLongPress: (category) {
          setState(() => _categoryId = category.remoteId);
          showCategoryOptionsDialog(context, category);
        },
      ),
      const SizedBox(height: 20),
      const SelectionTitle(title: 'Cuenta (donde ingresó)'),
      const SizedBox(height: 10),
      AccountSelector(
        currency: transaction.currency,
        selectedAccountId: _accountId,
        onAccountSelected: (account) {
          setState(() => _accountId = account.remoteId);
        },
        onLongPress: (account) {
          setState(() => _accountId = account.remoteId);
          showAccountOptionsDialog(context, account);
        },
      ),
      const SizedBox(height: 20),
    ];
  }
}
