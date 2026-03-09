import 'package:dartz/dartz.dart';
import '../../core/error/failures.dart';
import '../entities/food.dart';

abstract class FoodRepository {
  Future<Either<Failure, void>> addFood(Food food);
  Future<Either<Failure, void>> deleteFood(int id);
  Future<Either<Failure, List<Food>>> getFoods();
  Future<Either<Failure, Food?>> getFoodById(int id);
  Future<Either<Failure, Map<String, dynamic>>> analyzeFood(
    String foodName,
    List<String> ingredients,
    String? imageBase64,
    int? userAge,
    double? userWeight,
    List<String>? healthConditions,
  );
}
