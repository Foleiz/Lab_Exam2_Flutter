import 'package:dartz/dartz.dart';
import 'package:equatable/equatable.dart';
import '../../../core/error/failures.dart';
import '../../../core/usecase/usecase.dart';
import '../entities/food.dart';
import '../repositories/food_repository.dart';

class AddFood implements UseCase<void, AddFoodParams> {
  final FoodRepository repository;

  AddFood(this.repository);

  @override
  Future<Either<Failure, void>> call(AddFoodParams params) {
    return repository.addFood(params.food);
  }
}

class AddFoodParams extends Equatable {
  final Food food;

  const AddFoodParams({required this.food});

  @override
  List<Object> get props => [food];
}
