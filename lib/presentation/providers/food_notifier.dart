import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/usecase/usecase.dart';
import '../../domain/entities/food.dart';
import '../../domain/usecases/add_food.dart';
import '../../domain/usecases/analyze_food.dart';
import '../../domain/usecases/delete_food.dart';
import '../../domain/usecases/get_foods.dart';
import 'food_state.dart';

class FoodNotifier extends StateNotifier<FoodState> {
  final GetFoods _getFoods;
  final AddFood _addFood;
  final DeleteFood _deleteFood;
  final AnalyzeFood _analyzeFood;

  FoodNotifier({
    required GetFoods getFoods,
    required AddFood addFood,
    required DeleteFood deleteFood,
    required AnalyzeFood analyzeFood,
  })  : _getFoods = getFoods,
        _addFood = addFood,
        _deleteFood = deleteFood,
        _analyzeFood = analyzeFood,
        super(const FoodInitial()) {
    loadFoods();
  }

  Future<void> loadFoods() async {
    state = const FoodLoading();
    final result = await _getFoods(const NoParams());
    result.fold(
      (failure) => state = FoodError(message: failure.message),
      (foods) => state =
          foods.isEmpty ? const FoodEmptyState() : FoodLoaded(foods: foods),
    );
  }

  Future<void> addFood(Food food) async {
    state = const FoodLoading();
    final result = await _addFood(AddFoodParams(food: food));
    result.fold(
      (failure) => state = FoodError(message: failure.message),
      (_) =>
          state = const FoodOperationSuccess(message: 'อาหารถูกบันทึกแล้ว'),
    );
  }

  Future<void> deleteFood(int id) async {
    state = const FoodLoading();
    final result = await _deleteFood(DeleteFoodParams(id: id));
    result.fold(
      (failure) => state = FoodError(message: failure.message),
      (_) => state = const FoodOperationSuccess(message: 'ลบอาหารแล้ว'),
    );
  }

  Future<void> analyzeFood({
    required String foodName,
    List<String> ingredients = const [],
    String? imageBase64,
    int? userAge,
    double? userWeight,
    List<String>? healthConditions,
  }) async {
    state = const FoodLoading();
    try {
      final result = await _analyzeFood(
        AnalyzeFoodParams(
          foodName: foodName,
          ingredients: ingredients,
          imageBase64: imageBase64,
          userAge: userAge,
          userWeight: userWeight,
          healthConditions: healthConditions,
        ),
      );
      result.fold(
        (failure) => state = FoodError(message: failure.message),
        (analysisResult) {
          if (analysisResult['is_offline'] == true) {
            state = FoodOffline(analysisResult: analysisResult);
          } else {
            state = FoodAnalysisLoaded(analysisResult: analysisResult);
          }
        },
      );
    } catch (e) {
      state = FoodError(message: 'Unexpected error: $e');
    }
  }
}
