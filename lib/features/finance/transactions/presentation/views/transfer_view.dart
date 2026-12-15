import 'package:family_budget/core/utils/amount_parser.dart';
import 'package:family_budget/core/widgets/custom_labeled_textfield.dart.dart';
import 'package:family_budget/core/widgets/date_time_picker.dart';
import 'package:family_budget/core/widgets/account_selector.dart';
import 'package:family_budget/features/finance/accounts/domain/entities/account_entity.dart';
import 'package:family_budget/features/finance/accounts/presentation/bloc/account_bloc.dart';
import 'package:family_budget/features/finance/accounts/presentation/bloc/account_event.dart';
import 'package:family_budget/features/finance/accounts/presentation/utils/account_dialogs.dart';
import 'package:family_budget/features/finance/categories/presentation/bloc/category_bloc.dart';
import 'package:family_budget/core/currency/currency.dart';
import 'package:family_budget/features/finance/categories/presentation/bloc/category_event.dart';
import 'package:family_budget/features/finance/transactions/presentation/bloc/transaction_bloc.dart';
import 'package:family_budget/features/finance/transactions/presentation/bloc/transaction_event.dart';
import 'package:family_budget/features/finance/transactions/presentation/bloc/transaction_state.dart';
import 'package:family_budget/features/finance/transactions/presentation/widgets/generic_button.dart';
import 'package:family_budget/features/finance/accounts/presentation/widgets/currency_selector.dart';
import 'package:family_budget/core/settings/app_settings.dart';
import 'package:family_budget/features/finance/currency/domain/repositories/exchange_rate_repository.dart';
import 'package:family_budget/features/finance/transactions/domain/voice/voice_parser.dart';
import 'package:family_budget/features/finance/transactions/presentation/widgets/voice_entry.dart';
import 'package:uuid/uuid.dart';
import 'package:family_budget/features/finance/transactions/presentation/widgets/private_toggle.dart';
import 'package:intl/intl.dart';
import 'package:family_budget/core/widgets/selection_title.dart';
import 'package:family_budget/features/finance/transactions/presentation/widgets/textfield_amount_input.dart';
import 'package:flutter/material.dart' hide Text;
import 'package:family_budget/core/l10n/app_text.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

class TransferView extends StatefulWidget {
  const TransferView({super.key});

  @override
  State<TransferView> createState() => _TransferViewState();
}

class _TransferViewState extends State<TransferView> {
  final TextEditingController amountController = TextEditingController();
  final TextEditingController noteController = TextEditingController();

  /// Monto que recibe la cuenta de destino (solo entre monedas distintas).
  final TextEditingController toAmountController = TextEditingController();
  double? _usdToDop;
  String? _lastSuggestedToAmount;
  DateTime dateTime = DateTime.now();
  bool isPrivate = false;

  AccountEntity? fromAccount;
  AccountEntity? toAccount;

  /// Con dos saldos por cuenta, la moneda de origen y la de destino se eligen
  /// aquí: si son distintas hay cambio de moneda y se pide el monto a recibir.
  String fromCurrency = Currencies.dop;
  String toCurrency = Currencies.dop;
  bool _saving = false;
  int _mutationAtSave = 0;

  @override
  void initState() {
    super.initState();
    // Moneda principal de Perfil como valor por defecto.
    fromCurrency = AppSettings.instance.primaryCurrency;
    toCurrency = AppSettings.instance.primaryCurrency;
    amountController.addListener(_updateSuggestedToAmount);
    context.read<ExchangeRateRepository>().usdToDop().then((rate) {
      if (!mounted) return;
      setState(() => _usdToDop = rate?.rate);
    });
  }

  bool get _isCrossCurrency => fromCurrency != toCurrency;

  double? get _suggestedToAmount {
    if (!_isCrossCurrency) return null;
    final amount = parseAmount(amountController.text);
    final rate = _usdToDop;
    if (amount <= 0 || rate == null || rate <= 0) return null;
    return fromCurrency == Currencies.usd ? amount * rate : amount / rate;
  }

  /// Rellena el monto de destino con la conversión de la tasa del día.
  void _updateSuggestedToAmount() {
    if (!_isCrossCurrency) return;
    final suggested = _suggestedToAmount;
    if (suggested == null) return;
    final text = NumberFormat('#,##0.00', 'en_US').format(suggested);
    if (_lastSuggestedToAmount == text) return;
    _lastSuggestedToAmount = text;
    toAmountController.text = text;
  }

  /// Al cambiar de moneda: si dejan de ser distintas, sobra el monto destino.
  void _onCurrencyChanged() {
    _lastSuggestedToAmount = null;
    if (!_isCrossCurrency) {
      toAmountController.clear();
    } else {
      _updateSuggestedToAmount();
    }
  }

  AccountEntity? _findAccountByName(String? name) {
    if (name == null) return null;
    for (final account in context.read<AccountBloc>().state.accounts) {
      if (account.name == name) return account;
    }
    return null;
  }

  Future<void> _onVoiceCommand(VoiceParsedCommand command) async {
    final origin = _findAccountByName(command.accountName);
    final destination = _findAccountByName(command.toAccountName);
    setState(() {
      if (command.amount != null) {
        amountController.text = command.amount!.toStringAsFixed(2);
      }
      if (command.currency != null) {
        fromCurrency = command.currency!;
        toCurrency = command.currency!;
      }
      if (command.note.isNotEmpty) noteController.text = command.note;
      if (origin != null) fromAccount = origin;
      if (destination != null) toAccount = destination;
    });
    if (command.kind != null && command.kind != VoiceKind.transfer) {
      _showError('Parece un gasto o un ingreso: cambia de pestaña si es así.');
    }
    if (command.doubts.isNotEmpty) _showError(command.doubts.first);
    if (!mounted) return;
    // La transferencia siempre se confirma, aunque el modo directo esté activo.
    final decision = await showVoiceDecisionSheet(
      context,
      title: '¿Registrar transferencia?',
      lines: [
        if (command.amount != null)
          '${command.currency ?? fromCurrency} ${command.amount!.toStringAsFixed(2)}',
        'De: ${origin?.name ?? command.accountName ?? '—'} → '
            'A: ${destination?.name ?? command.toAccountName ?? '—'}',
        if (noteController.text.isNotEmpty) 'Nota: ${noteController.text}',
      ],
      doubts: command.doubts,
    );
    if (!mounted) return;
    if (decision == VoiceDecision.save) _saveVoice(command);
  }

  void _saveVoice(VoiceParsedCommand command) {
    if (fromAccount == null || toAccount == null) {
      _showError('Revisa las cuentas de origen y destino: falta alguna.');
      return;
    }
    if (parseAmount(amountController.text) <= 0) {
      _showError('El monto debe ser mayor a cero');
      return;
    }
    if (VoiceDedupe.isDuplicate(command)) {
      _showError('Esa transferencia ya se registró.');
      return;
    }
    final remoteId = const Uuid().v4();
    _submit(remoteId: remoteId);
    showVoiceSavedSnack(
      context,
      label: 'Transferencia guardada',
      remoteId: remoteId,
    );
  }

  void _submit({String? remoteId}) {
    if (fromAccount == null) {
      _showError('Selecciona la cuenta de origen');
      return;
    }
    if (toAccount == null) {
      _showError('Selecciona la cuenta de destino');
      return;
    }
    // Misma cuenta solo tiene sentido para cambiar de moneda
    // (comprar dólares o venderlos dentro de la misma cuenta).
    if (fromAccount!.id == toAccount!.id && !_isCrossCurrency) {
      _showError('Origen y destino no pueden ser la misma cuenta');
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
    double? toAmount;
    if (_isCrossCurrency) {
      toAmount = parseAmount(toAmountController.text);
      if (toAmount <= 0) {
        _showError('Indica cuánto recibirá ${toAccount!.name}');
        return;
      }
    }

    _mutationAtSave = context.read<TransactionBloc>().state.mutationCount;
    setState(() => _saving = true);
    context.read<TransactionBloc>().add(
      AddTransferEvent(
        amount: amount,
        currency: fromCurrency,
        toAmount: toAmount,
        note: noteController.text,
        date: dateTime,
        isPrivate: isPrivate,
        icon: Icons.swap_horiz,
        color: Colors.blue,
        sourceAccount: fromAccount!,
        destinationAccount: toAccount!,
        vaultId: 0,
        remoteId: remoteId,
      ),
    );
  }

  void _resetData(BuildContext context) {
    setState(() {
      amountController.clear();
      toAmountController.clear();
      noteController.clear();
      isPrivate = false;
      fromAccount = null;
      toAccount = null;
      fromCurrency = AppSettings.instance.primaryCurrency;
      toCurrency = AppSettings.instance.primaryCurrency;
      _lastSuggestedToAmount = null;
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
    amountController.removeListener(_updateSuggestedToAmount);
    amountController.dispose();
    toAmountController.dispose();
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
                VoiceEntryButton(
                  expectedKind: VoiceKind.transfer,
                  onParsed: _onVoiceCommand,
                ),
                TextfieldAmountInput(
                  color: const Color(0xFF3B82F6),
                  controller: amountController,
                  currency: fromCurrency,
                ),

                const SizedBox(height: 15),
                const SelectionTitle(title: 'Transferir desde'),
                const SizedBox(height: 10),
                AccountSelector(
                  currency: fromCurrency,
                  selectedAccountId: fromAccount?.id,
                  onAccountSelected: (account) {
                    setState(() {
                      fromAccount = account;
                      _lastSuggestedToAmount = null;
                      toAmountController.clear();
                      _updateSuggestedToAmount();
                    });
                  },
                  onLongPress: (account) {
                    setState(() => fromAccount = account);
                    showAccountOptionsDialog(context, account);
                  },
                ),

                const SizedBox(height: 15),
                CurrencySelector(
                  title: 'MONEDA DE ORIGEN',
                  selected: fromCurrency,
                  onChanged: (code) => setState(() {
                    fromCurrency = code;
                    _onCurrencyChanged();
                  }),
                ),

                const SizedBox(height: 15),
                const SelectionTitle(title: 'Transferir a'),
                const SizedBox(height: 10),
                AccountSelector(
                  currency: toCurrency,
                  selectedAccountId: toAccount?.id,
                  onAccountSelected: (account) {
                    setState(() {
                      toAccount = account;
                      _lastSuggestedToAmount = null;
                      toAmountController.clear();
                      _updateSuggestedToAmount();
                    });
                  },
                  onLongPress: (account) {
                    setState(() => toAccount = account);
                    showAccountOptionsDialog(context, account);
                  },
                ),

                const SizedBox(height: 15),
                CurrencySelector(
                  title: 'MONEDA DE DESTINO',
                  selected: toCurrency,
                  onChanged: (code) => setState(() {
                    toCurrency = code;
                    _onCurrencyChanged();
                  }),
                ),

                if (_isCrossCurrency) ...[
                  const SizedBox(height: 15),
                  CustomLabeledTextField(
                    label:
                        'Monto a recibir ($toCurrency)',
                    hint: 'Se calcula con la tasa del día',
                    controller: toAmountController,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    _usdToDop == null
                        ? 'Tasa no disponible: escribe el monto a recibir a mano.'
                        : 'Tasa: 1 USD = DOP ${_usdToDop!.toStringAsFixed(2)}. '
                              'Puedes ajustar el monto.',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: Colors.grey[500],
                    ),
                  ),
                ],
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
                  onPressed: _submit,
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
