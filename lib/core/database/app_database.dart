import 'dart:io';

import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:path_provider/path_provider.dart';
import 'package:path/path.dart' as p;
import 'package:family_budget/features/finance/accounts/data/models/account_table.dart';
import 'package:family_budget/features/finance/categories/data/models/category_table.dart';
import 'package:family_budget/features/finance/transactions/data/models/transaction_table.dart';

part 'app_database.g.dart';

@DriftDatabase(tables: [Accounts, Categories, Transactions])
class AppDatabase extends _$AppDatabase {
  AppDatabase() : super(_openConnection());

  /// Constructor para pruebas: permite inyectar una base en memoria.
  AppDatabase.forTesting(super.executor);

  @override
  int get schemaVersion => 2;

  @override
  MigrationStrategy get migration => MigrationStrategy(
    onCreate: (migrator) async {
      await migrator.createAll();
    },
    onUpgrade: (migrator, from, to) async {
      // v1 solo tenía Accounts y Categories. La tabla Transactions se agregó
      // después, así que en instalaciones existentes hay que crearla aquí.
      if (from < 2) {
        await migrator.createTable(transactions);
      }
    },
  );
}

LazyDatabase _openConnection() {
  return LazyDatabase(() async {
    final dbFolder = await getApplicationDocumentsDirectory();
    final file = File(p.join(dbFolder.path, 'family_budget.sqlite'));
    return NativeDatabase.createInBackground(file);
  });
}
