import 'dart:io';
import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

part 'app_database.g.dart';

/// Drift table — ตรงกับ schema ของ sqflite เดิม
@DataClassName('FoodRow')
class Foods extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get name => text()();
  TextColumn get ingredients =>
      text().withDefault(const Constant(''))();
  IntColumn get calorie => integer().nullable()();
  TextColumn get riskLevel =>
      text().withDefault(const Constant('Low'))();
  IntColumn get createdAt => integer()(); // milliseconds since epoch
  TextColumn get imageUrl => text().nullable()();
  TextColumn get analysisResult => text().nullable()();
}

@DriftDatabase(tables: [Foods])
class AppDatabase extends _$AppDatabase {
  AppDatabase() : super(_openConnection());

  @override
  int get schemaVersion => 1;
}

LazyDatabase _openConnection() {
  return LazyDatabase(() async {
    if (kIsWeb) {
      // Drift บน Web ต้องใช้ WebDatabase — ใช้ Hive แทนในไฟล์ injection_container
      throw UnsupportedError('Drift ไม่รองรับ Web โดยตรง — ใช้ Hive แทน');
    }
    final dbFolder = await getApplicationDocumentsDirectory();
    final file = File(p.join(dbFolder.path, 'dom_food_analyzer.db'));
    return NativeDatabase.createInBackground(file);
  });
}
