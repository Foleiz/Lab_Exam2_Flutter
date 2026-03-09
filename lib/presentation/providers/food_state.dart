import 'package:equatable/equatable.dart';
import '../../domain/entities/food.dart';

abstract class FoodState extends Equatable {
  const FoodState();

  @override
  List<Object?> get props => [];
}

class FoodInitial extends FoodState {
  const FoodInitial();
}

class FoodLoading extends FoodState {
  const FoodLoading();
}

class FoodLoaded extends FoodState {
  final List<Food> foods;

  const FoodLoaded({required this.foods});

  @override
  List<Object> get props => [foods];
}

class FoodAnalysisLoaded extends FoodState {
  final Map<String, dynamic> analysisResult;

  const FoodAnalysisLoaded({required this.analysisResult});

  @override
  List<Object> get props => [analysisResult];
}

class FoodOperationSuccess extends FoodState {
  final String message;

  const FoodOperationSuccess({required this.message});

  @override
  List<Object> get props => [message];
}

class FoodError extends FoodState {
  final String message;

  const FoodError({required this.message});

  @override
  List<Object> get props => [message];
}

class FoodEmptyState extends FoodState {
  const FoodEmptyState();
}

/// วิเคราะห์สำเร็จแต่ไม่มีอินเทอร์เน็ต — ผลเป็น offline fallback จาก ML Kit
class FoodOffline extends FoodState {
  final Map<String, dynamic> analysisResult;
  const FoodOffline({required this.analysisResult});

  @override
  List<Object> get props => [analysisResult];
}
