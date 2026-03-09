import 'package:dartz/dartz.dart';
import '../../../core/error/failures.dart';
import '../../../core/usecase/usecase.dart';
import '../entities/food.dart';
import '../repositories/food_repository.dart';

class GetFoods implements UseCase<List<Food>, NoParams> {
  final FoodRepository repository;

  GetFoods(this.repository);

  @override
  Future<Either<Failure, List<Food>>> call(NoParams params) {
    return repository.getFoods();
  }
}
