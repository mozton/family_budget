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

  @override
  int get schemaVersion => 1;
}

LazyDatabase _openConnection() {
  return LazyDatabase(() async {
    final dbFolder = await getApplicationDocumentsDirectory();
    final file = File(p.join(dbFolder.path, 'family_budget.sqlite'));
    return NativeDatabase.createInBackground(file);
  });
}
