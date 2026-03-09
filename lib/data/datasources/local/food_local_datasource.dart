import '../../models/food_model.dart';

abstract class FoodLocalDataSource {
  Future<void> addFood(FoodModel foodModel);
  Future<void> deleteFood(int id);
  Future<List<FoodModel>> getFoods();
  Future<FoodModel?> getFoodById(int id);
  Future<void> updateFood(FoodModel foodModel);
}
