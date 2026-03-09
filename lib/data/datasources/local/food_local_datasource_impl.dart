import 'dart:math';

import 'package:hive/hive.dart';

import '../../../core/error/failures.dart';
import '../../models/food_model.dart';
import 'food_local_datasource.dart';

class FoodLocalDataSourceImpl implements FoodLocalDataSource {
  final Box _box;

  FoodLocalDataSourceImpl({required Box box}) : _box = box;

  @override
  Future<void> addFood(FoodModel foodModel) async {
    try {
      final newId = _box.isEmpty
          ? 1
          : (_box.keys.cast<int>().reduce(max) + 1);
      final map = foodModel.toMap();
      map['id'] = newId;
      await _box.put(newId, map);
    } catch (e) {
      throw DatabaseFailure(message: e.toString());
    }
  }

  @override
  Future<void> deleteFood(int id) async {
    try {
      await _box.delete(id);
    } catch (e) {
      throw DatabaseFailure(message: e.toString());
    }
  }

  @override
  Future<List<FoodModel>> getFoods() async {
    try {
      final foods = _box.values
          .map((v) => FoodModel.fromMap(Map<String, dynamic>.from(v as Map)))
          .toList();
      return foods..sort((a, b) => b.createdAt.compareTo(a.createdAt));
    } catch (e) {
      throw DatabaseFailure(message: e.toString());
    }
  }

  @override
  Future<FoodModel?> getFoodById(int id) async {
    try {
      final v = _box.get(id);
      if (v == null) return null;
      return FoodModel.fromMap(Map<String, dynamic>.from(v as Map));
    } catch (e) {
      throw DatabaseFailure(message: e.toString());
    }
  }

  @override
  Future<void> updateFood(FoodModel foodModel) async {
    try {
      if (foodModel.id == null) return;
      final map = foodModel.toMap();
      await _box.put(foodModel.id, map);
    } catch (e) {
      throw DatabaseFailure(message: e.toString());
    }
  }
}
