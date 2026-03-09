import 'package:dartz/dartz.dart';
import 'package:equatable/equatable.dart';
import '../../../core/error/failures.dart';
import '../../../core/usecase/usecase.dart';
import '../repositories/food_repository.dart';

class AnalyzeFood implements UseCase<Map<String, dynamic>, AnalyzeFoodParams> {
  final FoodRepository repository;

  AnalyzeFood(this.repository);

  @override
  Future<Either<Failure, Map<String, dynamic>>> call(AnalyzeFoodParams params) {
    return repository.analyzeFood(
      params.foodName,
      params.ingredients,
      params.imageBase64,
      params.userAge,
      params.userWeight,
      params.healthConditions,
    );
  }
}

class AnalyzeFoodParams extends Equatable {
  final String foodName;
  final List<String> ingredients;
  final String? imageBase64;
  final int? userAge;
  final double? userWeight;
  final List<String>? healthConditions;

  const AnalyzeFoodParams({
    required this.foodName,
    required this.ingredients,
    this.imageBase64,
    this.userAge,
    this.userWeight,
    this.healthConditions,
  });

  @override
  List<Object?> get props => [
    foodName,
    ingredients,
    imageBase64,
    userAge,
    userWeight,
    healthConditions,
  ];
}
