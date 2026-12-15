import 'package:family_budget/core/utils/amount_parser.dart';
import 'package:family_budget/core/widgets/color_picker.dart';
import 'package:family_budget/core/widgets/custom_labeled_textfield.dart.dart';
import 'package:family_budget/features/finance/accounts/presentation/bloc/account_bloc.dart';
import 'package:family_budget/features/finance/accounts/presentation/bloc/account_event.dart';
import 'package:family_budget/features/finance/accounts/presentation/widgets/currency_selector.dart';
import 'package:family_budget/features/finance/transactions/presentation/widgets/private_toggle.dart';
import 'package:family_budget/features/finance/accounts/presentation/widgets/widget_type_option.dart';
import 'package:flutter/material.dart';
import 'package:family_budget/features/finance/accounts/domain/entities/account_entity.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:google_fonts/google_fonts.dart';

class EditAccountScreen extends StatefulWidget {
  final AccountEntity account;

  const EditAccountScreen({super.key, required this.account});

  @override
  State<EditAccountScreen> createState() => _EditAccountScreenState();
}

class _EditAccountScreenState extends State<EditAccountScreen> {
  final _formKey = GlobalKey<FormState>();
  late TextEditingController _nameController;
  late TextEditingController _balanceController;
  Color? _color;
  late AccountType _currentSelectedType;
  late String _currency;
  late bool _isPrivate;

  @override
  void initState() {
    super.initState();
    _currentSelectedType = widget.account.type;
    _currency = widget.account.currency;
    _isPrivate = widget.account.isPrivate;
    _nameController = TextEditingController(text: widget.account.name);
    _balanceController = TextEditingController(
      text: widget.account.balance.toString(),
    );
  }

  @override
  void dispose() {
    _nameController.dispose();
    _balanceController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () => FocusScope.of(context).unfocus(),
      child: Scaffold(
        backgroundColor: Colors.white,
        appBar: AppBar(
          backgroundColor: Colors.white,
          title: Text(
            'Editar Cuenta',
            style: GoogleFonts.quicksand(
              fontSize: 24,
              fontWeight: FontWeight.w500,
              color: Colors.black,
            ),
          ),
          centerTitle: true,
          leading: IconButton(
            onPressed: () {
              Navigator.pop(context);
            },
            icon: Icon(TablerIcons.arrow_back),
          ),
        ),
        body: SingleChildScrollView(
          child: Padding(
            padding: const EdgeInsets.all(16.0),
            child: Form(
              key: _formKey,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    "TIPO DE CUENTA",
                    style: GoogleFonts.quicksand(
                      fontSize: 10,
                      fontWeight: FontWeight.bold,
                      color: Colors.grey[500],
                      letterSpacing: 1.5,
                    ),
                  ),
                  const SizedBox(height: 10),
                  WidgetTypeOption(
                    onTypeChange: (AccountType newType) {
                      setState(() {
                        _currentSelectedType = newType;
                      });
                    },
                    initialType: _currentSelectedType,
                  ),
                  const SizedBox(height: 20),
                  CurrencySelector(
                    selected: _currency,
                    onChanged: (code) => setState(() => _currency = code),
                  ),

                  SizedBox(height: 15),

                  ColorPicker(
                    title: 'Color de la cuenta',
                    initialColor: widget.account.color,
                    onColorSelected: (Color newColor) {
                      setState(() {
                        _color = newColor;
                      });
                    },
                  ),
                  const SizedBox(height: 15),

                  CustomLabeledTextField(
                    label: 'Nombre de la Cuenta',
                    hint: 'Ej: Tarjeta Visa, Cuenta Nómina...',
                    controller: _nameController,
                  ),
                  const SizedBox(height: 15),

                  // Saldo Inicial
                  CustomLabeledTextField(
                    // El saldo vive en la moneda de la cuenta: si es USD, este
                    // campo está en dólares (no hay un segundo campo en pesos).
                    label: 'Saldo / Balance ($_currency)',
                    hint: '$_currency 0.00',
                    controller: _balanceController,
                    keyboardType: const TextInputType.numberWithOptions(
                      signed: true,
                      decimal: true,
                    ),
                  ),
                  const SizedBox(height: 15),
                  PrivateToggle(
                    isPrivate: _isPrivate,
                    onPrivateChanged: (value) =>
                        setState(() => _isPrivate = value),
                  ),
                  const SizedBox(height: 15),
                  SizedBox(
                    width: double.infinity,
                    height: 60,
                    child: ElevatedButton(
                      onPressed: () {
                        final name = _nameController.text.trim();
                        if (name.isEmpty) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: Text('Escribe un nombre para la cuenta'),
                              backgroundColor: Colors.red,
                            ),
                          );
                          return;
                        }

                        final updateAccount = AccountEntity(
                          id: widget.account.id,
                          remoteId: widget.account.remoteId,
                          name: name,
                          icon: widget.account.icon,
                          color: _color ?? widget.account.color,
                          type: _currentSelectedType,
                          balance: parseAmount(_balanceController.text),
                          currency: _currency,
                          // Se conservan las marcas de la cuenta: sin esto,
                          // editar «Ahorros» la dejaría de serlo.
                          isSavings: widget.account.isSavings,
                          isPrivate: _isPrivate,
                          ownerId: widget.account.ownerId,
                          vaultId: widget.account.vaultId,
                        );

                        context.read<AccountBloc>().add(
                          UpdateAccountEvent(updateAccount),
                        );
                        Navigator.pop(context);
                      },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.purple,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(20),
                        ),
                        elevation: 5,
                        shadowColor: Colors.purple.withValues(alpha: 0.4),
                      ),
                      child: Text(
                        "Actualizar Cuenta",
                        style: GoogleFonts.quicksand(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
