import 'package:family_budget/features/finance/accounts/domain/entities/account_entity.dart';
import 'package:family_budget/features/finance/accounts/presentation/bloc/account_bloc.dart';
import 'package:family_budget/features/finance/accounts/presentation/bloc/account_state.dart';
import 'package:family_budget/features/finance/accounts/presentation/widgets/account_item.dart';
import 'package:family_budget/features/finance/categories/presentation/widgets/add_category_button.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

class AccountSelector extends StatelessWidget {
  final String? selectedAccountId; // null si ninguna seleccionada
  final ValueChanged<AccountEntity> onAccountSelected;

  /// Moneda cuyo saldo se muestra ('DOP' o 'USD'). Cada cuenta tiene los dos.
  final String currency;

  // 💡 CORRECCIÓN: Definimos explícitamente que onLongPress debe recibir un AccountEntity
  final ValueChanged<AccountEntity> onLongPress;

  const AccountSelector({
    super.key,
    required this.selectedAccountId,
    required this.onAccountSelected,
    required this.onLongPress,
    this.currency = 'DOP',
  });

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.of(context).size;

    return BlocBuilder<AccountBloc, AccountState>(
      builder: (context, state) {
        return SizedBox(
          height: size.height * 0.12,
          width: size.width * 0.9,
          child: GridView.builder(
            scrollDirection: Axis.horizontal,
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 1,
              childAspectRatio: 1.1,
            ),
            itemCount: state.accounts.length + 1,
            itemBuilder: (context, index) {
              if (index == state.accounts.length) {
                return AddCategoryButton(
                  name: 'Nueva',
                  onTap: () {
                    Navigator.pushNamed(context, '/new_account');
                  },
                );
              }

              final account = state.accounts[index];
              final isSelected =
                  selectedAccountId == account.id ||
                  selectedAccountId == account.remoteId;

              return AccountItem(
                name: account.name,
                amount: currency == 'USD'
                    ? account.usdBalance
                    : account.balance,
                currency: currency,
                isSelected: isSelected,
                icon: account.icon,
                color: account.color,
                onTap: () => onAccountSelected(account),
                onLongPress: () => onLongPress(account),
              );
            },
          ),
        );
      },
    );
  }
}
