import 'dart:io';

import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

/// Drift/SQLite database. The schema (and chart-of-accounts baseline)
/// lives in assets/schema.sql and is applied verbatim on first open;
/// all access uses prepared parameters via Drift custom statements.
/// No sample data is ever seeded.
class HeliumDb extends GeneratedDatabase {
  HeliumDb(super.executor);

  HeliumDb.memory() : super(NativeDatabase.memory());

  @override
  int get schemaVersion => 1;

  @override
  Iterable<TableInfo> get allTables => const [];

  @override
  MigrationStrategy get migration => MigrationStrategy(
    onCreate: (m) async {
      final sql = await rootBundle.loadString('assets/schema.sql');
      for (final stmt in splitSql(sql)) {
        await customStatement(stmt);
      }
    },
    beforeOpen: (details) async {
      await customStatement('PRAGMA foreign_keys = ON');
      await customStatement('PRAGMA journal_mode = WAL');
      await customStatement('PRAGMA synchronous = NORMAL');
      await customStatement('PRAGMA busy_timeout = 5000');
      await ensureColumns(this);
    },
  );
}

/// Additive columns introduced after schema v1. Applied idempotently on
/// every open so existing databases and restored backups gain them.
const kAddedColumns = <(String, String, String)>[
  ('contacts', 'credit_limit', 'INTEGER NOT NULL DEFAULT 0'),
  ('products', 'note', "TEXT NOT NULL DEFAULT ''"),
  ('warehouses', 'code', "TEXT NOT NULL DEFAULT ''"),
  ('warehouses', 'sellable', 'INTEGER NOT NULL DEFAULT 1'),
  ('cash_accounts', 'number', "TEXT NOT NULL DEFAULT ''"),
];

Future<void> ensureColumns(GeneratedDatabase db) async {
  for (final (table, column, type) in kAddedColumns) {
    final cols = await db.customSelect('PRAGMA table_info($table)').get();
    if (cols.isEmpty) continue;
    if (cols.any((c) => c.data['name'] == column)) continue;
    await db.customStatement('ALTER TABLE $table ADD COLUMN $column $type');
  }
}

/// Split a SQL script into statements (our schema has no semicolons
/// inside string literals).
List<String> splitSql(String sql) {
  // Strip whole-line comments first: a comment may itself contain a
  // semicolon, which must not split a statement.
  final body = sql
      .split('\n')
      .where((l) => !l.trim().startsWith('--'))
      .join('\n');
  return [
    for (final part in body.split(';'))
      if (part.trim().isNotEmpty) part.trim(),
  ];
}

Future<File> databaseFile() async {
  final dir = await getApplicationDocumentsDirectory();
  return File(p.join(dir.path, 'helium.db'));
}

Future<HeliumDb> openDatabase() async {
  final file = await databaseFile();
  return HeliumDb(NativeDatabase.createInBackground(file));
}

/// Executor for inspecting a backup copy before restore.
QueryExecutor openInspectionExecutor(File file) => NativeDatabase(file);

/// DbRow helpers: repository rows are plain maps from Drift QueryRow.data.
typedef DbRow = Map<String, Object?>;

int ri(DbRow r, String key) => (r[key] as num?)?.toInt() ?? 0;
String rs(DbRow r, String key) => (r[key] as String?) ?? '';
bool rb(DbRow r, String key) => ri(r, key) != 0;
