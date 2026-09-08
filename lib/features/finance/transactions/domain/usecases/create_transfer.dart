import 'package:family_budget/features/finance/transactions/domain/entities/transfer_entity.dart';
import 'package:family_budget/features/finance/transactions/domain/repositories/transaction_repository.dart';

class CreateTransferUseCase {
  final TransactionRepository repository;

  CreateTransferUseCase(this.repository);

  Future<void> call(TransferEntity transfer) async {
    return await repository.save(transfer);
  }
}
