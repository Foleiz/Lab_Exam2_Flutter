import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../domain/usecases/add_food.dart';
import '../../domain/usecases/analyze_food.dart';
import '../../domain/usecases/delete_food.dart';
import '../../domain/usecases/get_foods.dart';
import '../../injection_container.dart';
import 'food_notifier.dart';
import 'food_state.dart';

final foodProvider = StateNotifierProvider<FoodNotifier, FoodState>((ref) {
  return FoodNotifier(
    getFoods: getIt<GetFoods>(),
    addFood: getIt<AddFood>(),
    deleteFood: getIt<DeleteFood>(),
    analyzeFood: getIt<AnalyzeFood>(),
  );
});
