import 'package:drift/drift.dart';
import 'package:family_budget/core/database/app_database.dart';
import 'package:family_budget/core/database/sync_columns.dart';
import 'package:family_budget/core/database/sync_metadata.dart';
import 'package:family_budget/core/currency/currency.dart';
import 'package:family_budget/core/utils/amount_parser.dart';
import 'package:family_budget/features/finance/sync/data/datasources/outbox_local_datasource.dart';
import 'package:family_budget/features/finance/sync/data/datasources/outbox_local_datasource_impl.dart';
import 'package:family_budget/features/finance/sync/data/models/outbox_table.dart';
import 'package:family_budget/features/finance/sync/data/models/reconciliation_result.dart';
import 'package:family_budget/features/finance/sync/data/models/remote_snapshot.dart';
import 'package:family_budget/features/finance/sync/data/models/sync_payload.dart';
import 'package:family_budget/features/finance/sync/data/sync_conflict_resolver.dart';
import 'package:family_budget/features/finance/transactions/data/datasources/transaction_local_datasource.dart';
import 'package:family_budget/features/finance/transactions/data/models/transaction_drift_mapper.dart';
import 'package:family_budget/features/finance/transactions/domain/entities/expense_entity.dart';
import 'package:family_budget/features/finance/transactions/domain/entities/income_entity.dart';
import 'package:family_budget/features/finance/transactions/domain/entities/transaction_entity.dart';
import 'package:family_budget/features/finance/transactions/domain/entities/transfer_entity.dart';
import 'package:uuid/uuid.dart';

class TransactionLocalDataSourceImpl implements TransactionLocalDataSource {
  final AppDatabase database;
  final String vaultId;
  final String userId;
  final Clock clock;
  final OutboxLocalDataSource outbox;

  /// Tasa USD→DOP vigente (la última conocida). Se usa para sellar los
  /// movimientos en dólares: `null` = sin tasa conocida (se guarda 1).
  final double? Function()? usdToDop;

  TransactionLocalDataSourceImpl({
    required this.database,
    this.vaultId = '',
    this.userId = '',
    this.clock = systemClock,
    this.usdToDop,
    OutboxLocalDataSource? outbox,
  }) : outbox =
           outbox ??
           OutboxLocalDataSourceImpl(
             database: database,
             vaultId: vaultId,
             clock: clock,
           );

  static const _legacyVaultIds = ['', 'vault_12345', 'vault1234'];

  @override
  Future<void> saveTransaction(TransactionEntity transaction) async {
    // Todo ocurre dentro de una transacción de base de datos: si la validación
    // o la actualización de saldos falla, no se guarda nada a medias.
    await database.transaction(() async {
      final normalized = await _stampCurrency(_normalize(transaction));
      await _validateTransaction(normalized);

      final existing = await _findByRemoteId(normalized.remoteId);
      final stamp = nextSyncStamp(existing?.syncMeta.updatedAt, clock());

      await database
          .into(database.transactions)
          .insert(
            normalized.toCompanion(
              syncStatus: SyncStatus.pendingCreate,
              updatedAtMillis: epochMillis(stamp),
            ),
            mode: InsertMode.insertOrReplace,
          );
      await _applyTransactionEffects(normalized, isReverting: false);
      await _enqueueTransaction(normalized.remoteId, OutboxOperation.upsert);
    });
  }

  @override
  Future<ReconciliationResult> applyRemoteTransactions(
    RemoteSnapshot<TransactionEntity> snapshot,
  ) async {
    return database.transaction<ReconciliationResult>(() async {
      var applied = 0;
      var keptLocal = 0;
      var removed = 0;
      final seen = <String>{};

      for (final remote in snapshot.items) {
        if (remote.remoteId.isEmpty) {
          continue;
        }
        seen.add(remote.remoteId);

        final existing = await _findByRemoteId(remote.remoteId);
        final remoteUpdatedAt =
            remote.updatedAt ??
            (existing == null ? clock() : existing.syncMeta.updatedAt);

        final decision = decideRemoteApply(
          local: existing?.syncMeta,
          remoteUpdatedAt: remoteUpdatedAt,
        );
        if (decision == RemoteApplyDecision.keepLocal) {
          keptLocal++;
          continue;
        }

        if (remote.deletedAt != null && existing == null) {
          continue;
        }

        // Ya está aplicado tal cual: no se reescribe la fila (evita avisar a
        // los watchers de Drift en cada snapshot que repite el mismo estado).
        if (existing != null &&
            !existing.syncMeta.hasPendingChanges &&
            existing.deletedAt == null &&
            remote.deletedAt == null &&
            existing.updatedAt == epochMillis(remoteUpdatedAt)) {
          continue;
        }

        final normalized = vaultId.isNotEmpty
            ? remote.copyWith(vaultId: vaultId)
            : remote;
        final companion = normalized.toCompanion(
          syncStatus: SyncStatus.synced,
          updatedAtMillis: epochMillis(remoteUpdatedAt),
        );

        if (existing != null) {
          await (database.update(
            database.transactions,
          )..where((t) => t.id.equals(existing.id))).write(companion);
        } else {
          await database.into(database.transactions).insert(companion);
        }
        applied++;
      }

      if (!snapshot.allowsDeletionReconciliation) {
        return ReconciliationResult(applied: applied, keptLocal: keptLocal);
      }

      final localRows = await (database.select(
        database.transactions,
      )..where((t) => t.vaultId.equals(vaultId) & t.deletedAt.isNull())).get();

      for (final row in localRows) {
        final remoteId = row.remoteId;
        if (remoteId == null || seen.contains(remoteId)) {
          continue;
        }
        // Un cambio local pendiente manda: se publicará y el remoto lo verá.
        if (row.syncMeta.hasPendingChanges) {
          continue;
        }
        // El saldo ya viene ajustado en el snapshot de cuentas del dispositivo
        // que originó el movimiento, así que aquí no se revierten efectos.
        final stamp = nextSyncStamp(row.syncMeta.updatedAt, clock());
        await (database.update(
          database.transactions,
        )..where((t) => t.id.equals(row.id))).write(
          TransactionsCompanion(
            deletedAt: Value(epochMillis(stamp)),
            updatedAt: Value(epochMillis(stamp)),
            syncStatus: const Value(SyncStatus.synced),
          ),
        );
        removed++;
      }

      return ReconciliationResult(
        applied: applied,
        keptLocal: keptLocal,
        removed: removed,
      );
    });
  }

  @override
  Future<List<TransactionEntity>> getTransactions() async {
    await _ensureRemoteIds();
    await _claimLegacyTransactions();
    final query = database.select(database.transactions)
      ..where(
        (t) => userId.isEmpty
            ? t.vaultId.equals(vaultId) & t.deletedAt.isNull()
            : t.vaultId.equals(vaultId) &
                  t.deletedAt.isNull() &
                  (t.isPrivate.equals(false) | t.ownerId.equals(userId)),
      )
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
      ..where(
        (t) => userId.isEmpty
            ? t.vaultId.equals(vaultId) & t.deletedAt.isNull()
            : t.vaultId.equals(vaultId) &
                  t.deletedAt.isNull() &
                  (t.isPrivate.equals(false) | t.ownerId.equals(userId)),
      )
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
      final normalized = await _stampCurrency(_normalize(transaction));
      await _validateTransaction(normalized);

      // 3. Guardar los nuevos datos y aplicar sus efectos.
      final stamp = nextSyncStamp(oldData.syncMeta.updatedAt, clock());
      await (database.update(
        database.transactions,
      )..where((t) => t.id.equals(oldData.id))).write(
        normalized
            .copyWith(remoteId: oldData.remoteId ?? normalized.remoteId)
            .toCompanion(
              syncStatus: SyncStatus.pendingUpdate,
              updatedAtMillis: epochMillis(stamp),
            ),
      );
      await _applyTransactionEffects(normalized, isReverting: false);
      await _enqueueTransaction(
        oldData.remoteId ?? normalized.remoteId,
        OutboxOperation.upsert,
      );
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

      // Revertir primero y luego marcar el tombstone: si algo falla, Drift
      // hace rollback y la transacción sigue existiendo tal como estaba.
      await _applyTransactionEffects(oldData.toEntity(), isReverting: true);

      final stamp = nextSyncStamp(oldData.syncMeta.updatedAt, clock());
      await (database.update(
        database.transactions,
      )..where((t) => t.id.equals(oldData.id))).write(
        TransactionsCompanion(
          deletedAt: Value(epochMillis(stamp)),
          updatedAt: Value(epochMillis(stamp)),
          syncStatus: const Value(SyncStatus.pendingDelete),
        ),
      );

      await _enqueueTransaction(oldData.remoteId ?? '', OutboxOperation.delete);
    });
  }

  @override
  Future<SyncPayload?> readForSync(String remoteId) async {
    final row = await _findByRemoteId(remoteId);
    if (row == null) {
      return null;
    }
    return SyncPayload(
      entityType: OutboxEntityType.transaction,
      remoteId: remoteId,
      stampMillis: row.updatedAt,
      isDeleted: row.deletedAt != null,
      entity: row.toEntity(),
    );
  }

  @override
  Future<bool> markSynced(String remoteId, int stampMillis) async {
    final updated =
        await (database.update(database.transactions)..where(
              (t) =>
                  t.remoteId.equals(remoteId) & t.updatedAt.equals(stampMillis),
            ))
            .write(
              const TransactionsCompanion(syncStatus: Value(SyncStatus.synced)),
            );
    return updated > 0;
  }

  Future<void> _enqueueTransaction(String remoteId, OutboxOperation operation) {
    return outbox.enqueue(
      entityType: OutboxEntityType.transaction,
      entityRemoteId: remoteId,
      operation: operation,
    );
  }

  /// Sella la moneda y la tasa del movimiento.
  ///
  /// La moneda la elige quien registra el movimiento (el saldo de esa moneda
  /// es el que se mueve). La tasa queda congelada: si el movimiento ya traía
  /// una (edición) se conserva; si no, se usa la vigente `usdToDop`.
  Future<TransactionEntity> _stampCurrency(TransactionEntity transaction) async {
    final currency = transaction.currency == Currencies.usd
        ? Currencies.usd
        : Currencies.dop;

    if (transaction is TransferEntity && transaction.toAmount != null) {
      // Cambio de moneda: el destino recibe `toAmount` en la otra moneda.
      final toAmount = transaction.toAmount!;
      final fxRate =
          (transaction.fxRate > 1 || toAmount <= 0 || transaction.amount <= 0)
          ? (transaction.fxRate > 1 ? transaction.fxRate : 1.0)
          : (currency == Currencies.usd
                ? toAmount / transaction.amount
                : transaction.amount / toAmount);
      return transaction.copyWith(
        currency: currency,
        fxRate: fxRate,
        fxDate: transaction.fxDate ?? clock(),
      );
    }

    if (currency != Currencies.usd) {
      return transaction.copyWith(currency: currency, fxRate: 1.0);
    }

    final keptRate = transaction.fxRate > 1 ? transaction.fxRate : null;
    final rate = keptRate ?? usdToDop?.call() ?? 1.0;
    return transaction.copyWith(
      currency: currency,
      fxRate: rate,
      fxDate: transaction.fxDate ?? clock(),
    );
  }

  TransactionEntity _normalize(TransactionEntity transaction) {
    var normalized = transaction;
    if (normalized.remoteId.trim().isEmpty) {
      normalized = normalized.copyWith(remoteId: const Uuid().v4());
    }
    if (vaultId.isNotEmpty && normalized.vaultId != vaultId) {
      normalized = normalized.copyWith(vaultId: vaultId);
    }
    return normalized;
  }

  Future<void> _claimLegacyTransactions() async {
    if (vaultId.isEmpty) {
      return;
    }
    final existing =
        await (database.select(database.transactions)
              ..where((t) => t.vaultId.equals(vaultId))
              ..limit(1))
            .getSingleOrNull();
    if (existing != null) {
      return;
    }
    await (database.update(database.transactions)
          ..where((t) => t.vaultId.isIn(_legacyVaultIds)))
        .write(TransactionsCompanion(vaultId: Value(vaultId)));
  }

  Future<void> _validateTransaction(TransactionEntity transaction) async {
    if (transaction.amount <= 0) {
      throw ArgumentError('El monto debe ser mayor a cero.');
    }
    if (transaction.currency != Currencies.dop &&
        transaction.currency != Currencies.usd) {
      throw ArgumentError('Moneda no soportada: ${transaction.currency}.');
    }

    if (transaction is TransferEntity) {
      final converting = transaction.toAmount != null;
      if (converting && transaction.toAmount! <= 0) {
        throw ArgumentError('El monto a recibir debe ser mayor a cero.');
      }
      if (transaction.fromAccountId == transaction.toAccountId && !converting) {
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
      if (fromAccount.id == toAccount.id && !converting) {
        throw ArgumentError(
          'La cuenta de origen y la de destino deben ser diferentes.',
        );
      }

      // El saldo disponible es el de la moneda del movimiento.
      final isUsd = transaction.currency == Currencies.usd;
      final available = roundMoney(
        isUsd ? fromAccount.usdBalance : fromAccount.balance,
      );
      final amount = roundMoney(transaction.amount);
      if (available + 0.001 < amount) {
        throw Exception(
          'Saldo insuficiente en "${fromAccount.name}" '
          '(${transaction.currency}). '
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

    // El presupuesto de la categoría está en DOP: un movimiento en dólares
    // suma a la categoría su equivalente en pesos (con la tasa congelada).
    final categoryAmount = transaction.currency == Currencies.usd
        ? transaction.amount *
              (transaction.fxRate > 1 ? transaction.fxRate : 1.0)
        : transaction.amount;

    if (transaction is ExpenseEntity) {
      // Gasto: baja el saldo de la cuenta (en su moneda) y suma al gastado de
      // la categoría.
      await _updateAccountBalance(
        transaction.accountId,
        -transaction.amount * factor,
        currency: transaction.currency,
        mustExist: mustExist,
      );
      await _updateCategoryAmount(
        transaction.categoryId,
        categoryAmount * factor,
      );
    } else if (transaction is IncomeEntity) {
      // Ingreso: sube el saldo de la cuenta y suma al acumulado de la
      // categoría de ingreso.
      await _updateAccountBalance(
        transaction.accountId,
        transaction.amount * factor,
        currency: transaction.currency,
        mustExist: mustExist,
      );
      await _updateCategoryAmount(
        transaction.categoryId,
        categoryAmount * factor,
      );
    } else if (transaction is TransferEntity) {
      // Transferencia: mueve el dinero entre cuentas. Si hay `toAmount`, el
      // destino recibe en la otra moneda (cambio de moneda).
      final fromCurrency = transaction.currency;
      final toCurrency = transaction.toAmount != null
          ? (fromCurrency == Currencies.usd
                ? Currencies.dop
                : Currencies.usd)
          : fromCurrency;
      final receives = transaction.toAmount ?? transaction.amount;
      await _updateAccountBalance(
        transaction.fromAccountId,
        -transaction.amount * factor,
        currency: fromCurrency,
        mustExist: mustExist,
      );
      await _updateAccountBalance(
        transaction.toAccountId,
        receives * factor,
        currency: toCurrency,
        mustExist: mustExist,
      );
    }
  }

  /// Aplica el cambio de saldo (en la moneda indicada) y deja la cuenta
  /// marcada para publicarse.
  Future<void> _updateAccountBalance(
    String accountId,
    double amountChange, {
    required String currency,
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

    final isUsd = currency == Currencies.usd;
    final current = isUsd ? account.usdBalance : account.balance;
    final updated = roundMoney(current + amountChange);
    final stamp = nextSyncStamp(account.syncMeta.updatedAt, clock());
    await (database.update(
      database.accounts,
    )..where((a) => a.id.equals(account.id))).write(
      AccountsCompanion(
        balance: Value(isUsd ? account.balance : updated),
        usdBalance: Value(isUsd ? updated : account.usdBalance),
        updatedAt: Value(epochMillis(stamp)),
        syncStatus: const Value(SyncStatus.pendingUpdate),
      ),
    );
    await outbox.enqueue(
      entityType: OutboxEntityType.account,
      entityRemoteId: account.remoteId ?? '',
      operation: OutboxOperation.upsert,
    );
  }

  /// Aplica el cambio de acumulado y deja la categoría marcada para publicarse.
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

    final stamp = nextSyncStamp(category.syncMeta.updatedAt, clock());
    await (database.update(
      database.categories,
    )..where((c) => c.id.equals(category.id))).write(
      CategoriesCompanion(
        currentAmount: Value(roundMoney(category.currentAmount + amountChange)),
        updatedAt: Value(epochMillis(stamp)),
        syncStatus: const Value(SyncStatus.pendingUpdate),
      ),
    );
    await outbox.enqueue(
      entityType: OutboxEntityType.category,
      entityRemoteId: category.remoteId ?? '',
      operation: OutboxOperation.upsert,
    );
  }

  Future<TransactionData?> _findByRemoteId(String remoteId) {
    return (database.select(database.transactions)..where(
          (t) => t.remoteId.equals(remoteId) & t.vaultId.equals(vaultId),
        ))
        .getSingleOrNull();
  }

  /// Busca un movimiento vivo por id local o remoto.
  Future<TransactionData?> _findTransaction(String id) async {
    final parsedId = int.tryParse(id);
    if (parsedId != null) {
      final byId =
          await (database.select(database.transactions)..where(
                (t) =>
                    t.id.equals(parsedId) &
                    t.vaultId.equals(vaultId) &
                    t.deletedAt.isNull(),
              ))
              .getSingleOrNull();
      if (byId != null) {
        return byId;
      }
    }
    final byRemote = await _findByRemoteId(id);
    if (byRemote == null || byRemote.deletedAt != null) {
      return null;
    }
    return byRemote;
  }

  Future<AccountData?> _findAccount(String id) async {
    final parsedId = int.tryParse(id);
    if (parsedId != null) {
      final byId =
          await (database.select(database.accounts)..where(
                (a) =>
                    a.id.equals(parsedId) &
                    a.vaultId.equals(vaultId) &
                    a.deletedAt.isNull(),
              ))
              .getSingleOrNull();
      if (byId != null) {
        return byId;
      }
    }
    return (database.select(database.accounts)..where(
          (a) =>
              a.remoteId.equals(id) &
              a.vaultId.equals(vaultId) &
              a.deletedAt.isNull(),
        ))
        .getSingleOrNull();
  }

  Future<CategoryData?> _findCategory(String id) async {
    final parsedId = int.tryParse(id);
    if (parsedId != null) {
      final byId =
          await (database.select(database.categories)..where(
                (c) =>
                    c.id.equals(parsedId) &
                    c.vaultId.equals(vaultId) &
                    c.deletedAt.isNull(),
              ))
              .getSingleOrNull();
      if (byId != null) {
        return byId;
      }
    }
    return (database.select(database.categories)..where(
          (c) =>
              c.remoteId.equals(id) &
              c.vaultId.equals(vaultId) &
              c.deletedAt.isNull(),
        ))
        .getSingleOrNull();
  }

  /// Asigna un `remoteId` a las filas que no lo tienen (datos de versiones
  /// anteriores). Sin id remoto, la fila no puede publicarse ni marcarse como
  /// sincronizada: quedaba pendiente para siempre y la reconciliación la
  /// conservaba en cada ciclo ("keptLocal" sin fin).
  Future<void> _ensureRemoteIds() async {
    final sinId =
        await (database.select(database.transactions)
              ..where((t) => t.vaultId.equals(vaultId) & t.remoteId.isNull()))
            .get();
    for (final row in sinId) {
      await (database.update(database.transactions)
            ..where((t) => t.id.equals(row.id)))
          .write(
            TransactionsCompanion(
              remoteId: Value(const Uuid().v4()),
              syncStatus: const Value(SyncStatus.pendingCreate),
            ),
          );
    }
  }

}
