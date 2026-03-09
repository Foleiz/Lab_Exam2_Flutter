import 'package:equatable/equatable.dart';
import '../../domain/entities/food.dart';

abstract class FoodEvent extends Equatable {
  const FoodEvent();

  @override
  List<Object?> get props => [];
}

class GetFoodsEvent extends FoodEvent {
  const GetFoodsEvent();
}

class AddFoodEvent extends FoodEvent {
  final Food food;

  const AddFoodEvent({required this.food});

  @override
  List<Object> get props => [food];
}

class DeleteFoodEvent extends FoodEvent {
  final int id;

  const DeleteFoodEvent({required this.id});

  @override
  List<Object> get props => [id];
}

class AnalyzeFoodEvent extends FoodEvent {
  final String foodName;
  final List<String> ingredients;
  final String? imageBase64; // data URI: "data:image/jpeg;base64,..."
  final int? userAge;
  final double? userWeight;
  final List<String>? healthConditions;

  const AnalyzeFoodEvent({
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
