import 'package:drift/drift.dart';
import 'package:family_budget/core/database/app_database.dart';
import 'package:family_budget/core/utils/amount_parser.dart';
import 'package:family_budget/features/finance/transactions/data/datasources/transaction_local_datasource.dart';
import 'package:family_budget/features/finance/transactions/data/models/transaction_drift_mapper.dart';
import 'package:family_budget/features/finance/transactions/domain/entities/expense_entity.dart';
import 'package:family_budget/features/finance/transactions/domain/entities/income_entity.dart';
import 'package:family_budget/features/finance/transactions/domain/entities/transaction_entity.dart';
import 'package:family_budget/features/finance/transactions/domain/entities/transfer_entity.dart';
import 'package:uuid/uuid.dart';

class TransactionLocalDataSourceImpl implements TransactionLocalDataSource {
  final AppDatabase database;

  TransactionLocalDataSourceImpl({required this.database});

  @override
  Future<void> saveTransaction(TransactionEntity transaction) async {
    // Todo ocurre dentro de una transacción de base de datos: si la validación
    // o la actualización de saldos falla, no se guarda nada a medias.
    await database.transaction(() async {
      final normalized = _withRemoteId(transaction);
      await _validateTransaction(normalized);
      await database
          .into(database.transactions)
          .insert(normalized.toCompanion(), mode: InsertMode.insertOrReplace);
      await _applyTransactionEffects(normalized, isReverting: false);
    });
  }

  @override
  Future<List<TransactionEntity>> getTransactions() async {
    final query = database.select(database.transactions)
      ..orderBy([
        (t) => OrderingTerm.desc(t.date),
        (t) => OrderingTerm.desc(t.id),
      ]);
    final rows = await query.get();
    return rows.map((e) => e.toEntity()).toList();
  }

  @override
  Stream<List<TransactionEntity>> watchTransactions() {
    final query = database.select(database.transactions)
      ..orderBy([
        (t) => OrderingTerm.desc(t.date),
        (t) => OrderingTerm.desc(t.id),
      ]);
    return query.watch().map((list) => list.map((e) => e.toEntity()).toList());
  }

  @override
  Future<void> updateTransaction(TransactionEntity transaction) async {
    await database.transaction(() async {
      // 1. Buscar la versión anterior para revertir sus efectos.
      final lookupId = transaction.id.isNotEmpty
          ? transaction.id
          : transaction.remoteId;
      final oldData = await _findTransaction(lookupId);
      if (oldData == null) {
        throw Exception('La transacción que intentas actualizar no existe.');
      }

      await _applyTransactionEffects(oldData.toEntity(), isReverting: true);

      // 2. Validar la nueva versión usando los saldos ya revertidos.
      final normalized = _withRemoteId(transaction);
      await _validateTransaction(normalized);

      // 3. Guardar los nuevos datos y aplicar sus efectos.
      await (database.update(
        database.transactions,
      )..where((t) => t.id.equals(oldData.id))).write(normalized.toCompanion());
      await _applyTransactionEffects(normalized, isReverting: false);
    });
  }

  @override
  Future<void> deleteTransaction(String id) async {
    await database.transaction(() async {
      final oldData = await _findTransaction(id);
      if (oldData == null) {
        // Borrar algo que ya no existe es idempotente.
        return;
      }

      // Revertir primero y luego borrar: si algo falla, Drift hace rollback
      // y la transacción sigue existiendo tal como estaba.
      await _applyTransactionEffects(oldData.toEntity(), isReverting: true);
      await (database.delete(
        database.transactions,
      )..where((t) => t.id.equals(oldData.id))).go();
    });
  }

  TransactionEntity _withRemoteId(TransactionEntity transaction) {
    if (transaction.remoteId.trim().isNotEmpty) {
      return transaction;
    }
    return transaction.copyWith(remoteId: const Uuid().v4());
  }

  Future<void> _validateTransaction(TransactionEntity transaction) async {
    if (transaction.amount <= 0) {
      throw ArgumentError('El monto debe ser mayor a cero.');
    }

    if (transaction is TransferEntity) {
      if (transaction.fromAccountId == transaction.toAccountId) {
        throw ArgumentError(
          'La cuenta de origen y la de destino deben ser diferentes.',
        );
      }

      final fromAccount = await _findAccount(transaction.fromAccountId);
      final toAccount = await _findAccount(transaction.toAccountId);

      if (fromAccount == null) {
        throw Exception('La cuenta de origen no existe.');
      }
      if (toAccount == null) {
        throw Exception('La cuenta de destino no existe.');
      }
      if (fromAccount.id == toAccount.id) {
        throw ArgumentError(
          'La cuenta de origen y la de destino deben ser diferentes.',
        );
      }

      final available = roundMoney(fromAccount.balance);
      final amount = roundMoney(transaction.amount);
      if (available + 0.001 < amount) {
        throw Exception(
          'Saldo insuficiente en "${fromAccount.name}". '
          'Disponible: ${available.toStringAsFixed(2)}, '
          'necesitas: ${amount.toStringAsFixed(2)}.',
        );
      }
    }
  }

  Future<void> _applyTransactionEffects(
    TransactionEntity transaction, {
    required bool isReverting,
  }) async {
    // Al revertir, todos los cambios se aplican con el signo contrario.
    final factor = isReverting ? -1.0 : 1.0;
    final mustExist = !isReverting;

    if (transaction is ExpenseEntity) {
      // Gasto: baja el saldo de la cuenta y suma al gastado de la categoría.
      await _updateAccountBalance(
        transaction.accountId,
        -transaction.amount * factor,
        mustExist: mustExist,
      );
      await _updateCategoryAmount(
        transaction.categoryId,
        transaction.amount * factor,
      );
    } else if (transaction is IncomeEntity) {
      // Ingreso: sube el saldo de la cuenta y suma al acumulado de la
      // categoría de ingreso.
      await _updateAccountBalance(
        transaction.accountId,
        transaction.amount * factor,
        mustExist: mustExist,
      );
      await _updateCategoryAmount(
        transaction.categoryId,
        transaction.amount * factor,
      );
    } else if (transaction is TransferEntity) {
      // Transferencia: mueve el dinero entre cuentas. No toca categorías.
      await _updateAccountBalance(
        transaction.fromAccountId,
        -transaction.amount * factor,
        mustExist: mustExist,
      );
      await _updateAccountBalance(
        transaction.toAccountId,
        transaction.amount * factor,
        mustExist: mustExist,
      );
    }
  }

  Future<void> _updateAccountBalance(
    String accountId,
    double amountChange, {
    required bool mustExist,
  }) async {
    final account = await _findAccount(accountId);
    if (account == null) {
      if (mustExist) {
        throw Exception('La cuenta asociada a la transacción no existe.');
      }
      // Al revertir, si la cuenta fue eliminada, no hay saldo que restaurar.
      return;
    }

    await (database.update(
      database.accounts,
    )..where((a) => a.id.equals(account.id))).write(
      account.copyWith(balance: roundMoney(account.balance + amountChange)),
    );
  }

  Future<void> _updateCategoryAmount(
    String categoryId,
    double amountChange,
  ) async {
    if (categoryId.trim().isEmpty) {
      return;
    }

    final category = await _findCategory(categoryId);
    if (category == null) {
      // La categoría pudo eliminarse; no bloqueamos la operación por eso.
      return;
    }

    await (database.update(
      database.categories,
    )..where((c) => c.id.equals(category.id))).write(
      category.copyWith(
        currentAmount: roundMoney(category.currentAmount + amountChange),
      ),
    );
  }

  Future<TransactionData?> _findTransaction(String id) async {
    final parsedId = int.tryParse(id);
    if (parsedId != null) {
      final byId = await (database.select(
        database.transactions,
      )..where((t) => t.id.equals(parsedId))).getSingleOrNull();
      if (byId != null) {
        return byId;
      }
    }
    return (database.select(
      database.transactions,
    )..where((t) => t.remoteId.equals(id))).getSingleOrNull();
  }

  Future<AccountData?> _findAccount(String id) async {
    final parsedId = int.tryParse(id);
    if (parsedId != null) {
      final byId = await (database.select(
        database.accounts,
      )..where((a) => a.id.equals(parsedId))).getSingleOrNull();
      if (byId != null) {
        return byId;
      }
    }
    return (database.select(
      database.accounts,
    )..where((a) => a.remoteId.equals(id))).getSingleOrNull();
  }

  Future<CategoryData?> _findCategory(String id) async {
    final parsedId = int.tryParse(id);
    if (parsedId != null) {
      final byId = await (database.select(
        database.categories,
      )..where((c) => c.id.equals(parsedId))).getSingleOrNull();
      if (byId != null) {
        return byId;
      }
    }
    return (database.select(
      database.categories,
    )..where((c) => c.remoteId.equals(id))).getSingleOrNull();
  }
}
