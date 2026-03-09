import 'dart:convert';
import 'package:drift/drift.dart';

import '../../../core/error/failures.dart';
import '../../local/app_database.dart';
import '../../models/food_model.dart';
import 'food_local_datasource.dart';

/// Drift implementation ของ FoodLocalDataSource
/// ใช้แทน FoodSqfliteDataSourceImpl บน Android/iOS/Desktop
class FoodDriftDataSourceImpl implements FoodLocalDataSource {
  final AppDatabase _db;

  const FoodDriftDataSourceImpl(this._db);

  @override
  Future<void> addFood(FoodModel foodModel) async {
    try {
      await _db.into(_db.foods).insert(
            FoodsCompanion(
              name: Value(foodModel.name),
              ingredients: Value(foodModel.ingredients.join('||')),
              calorie: Value(foodModel.calorie),
              riskLevel: Value(foodModel.riskLevel),
              createdAt: Value(foodModel.createdAt.millisecondsSinceEpoch),
              imageUrl: Value(foodModel.imageUrl),
              analysisResult: Value(
                foodModel.analysisResult != null
                    ? jsonEncode(foodModel.analysisResult)
                    : null,
              ),
            ),
          );
    } catch (e) {
      throw DatabaseFailure(message: e.toString());
    }
  }

  @override
  Future<void> deleteFood(int id) async {
    try {
      await (_db.delete(_db.foods)..where((t) => t.id.equals(id))).go();
    } catch (e) {
      throw DatabaseFailure(message: e.toString());
    }
  }

  @override
  Future<List<FoodModel>> getFoods() async {
    try {
      final rows = await (_db.select(_db.foods)
            ..orderBy([(t) => OrderingTerm.desc(t.createdAt)]))
          .get();
      return rows.map(_rowToModel).toList();
    } catch (e) {
      throw DatabaseFailure(message: e.toString());
    }
  }

  @override
  Future<FoodModel?> getFoodById(int id) async {
    try {
      final row = await (_db.select(_db.foods)
            ..where((t) => t.id.equals(id)))
          .getSingleOrNull();
      return row != null ? _rowToModel(row) : null;
    } catch (e) {
      throw DatabaseFailure(message: e.toString());
    }
  }

  @override
  Future<void> updateFood(FoodModel foodModel) async {
    try {
      if (foodModel.id == null) return;
      await (_db.update(_db.foods)
            ..where((t) => t.id.equals(foodModel.id!)))
          .write(
        FoodsCompanion(
          name: Value(foodModel.name),
          ingredients: Value(foodModel.ingredients.join('||')),
          calorie: Value(foodModel.calorie),
          riskLevel: Value(foodModel.riskLevel),
          createdAt: Value(foodModel.createdAt.millisecondsSinceEpoch),
          imageUrl: Value(foodModel.imageUrl),
          analysisResult: Value(
            foodModel.analysisResult != null
                ? jsonEncode(foodModel.analysisResult)
                : null,
          ),
        ),
      );
    } catch (e) {
      throw DatabaseFailure(message: e.toString());
    }
  }

  FoodModel _rowToModel(FoodRow row) {
    final ingredientsStr = row.ingredients;
    return FoodModel(
      id: row.id,
      name: row.name,
      ingredients: ingredientsStr.isEmpty
          ? []
          : ingredientsStr.split('||').where((s) => s.isNotEmpty).toList(),
      calorie: row.calorie,
      riskLevel: row.riskLevel,
      createdAt: DateTime.fromMillisecondsSinceEpoch(row.createdAt),
      imageUrl: row.imageUrl,
      analysisResult: row.analysisResult != null
          ? jsonDecode(row.analysisResult!) as Map<String, dynamic>
          : null,
    );
  }
}
