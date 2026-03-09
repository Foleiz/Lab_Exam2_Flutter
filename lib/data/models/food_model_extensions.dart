import '../../domain/entities/food.dart';
import 'food_model.dart';

extension FoodModelX on FoodModel {
  Food toEntity() {
    return Food(
      id: id,
      name: name,
      ingredients: ingredients,
      calorie: calorie,
      riskLevel: riskLevel,
      createdAt: createdAt,
      imageUrl: imageUrl,
      analysisResult: analysisResult,
    );
  }
}

extension FoodX on Food {
  FoodModel toModel() {
    return FoodModel(
      id: id,
      name: name,
      ingredients: ingredients,
      calorie: calorie,
      riskLevel: riskLevel,
      createdAt: createdAt,
      imageUrl: imageUrl,
      analysisResult: analysisResult,
    );
  }
}
