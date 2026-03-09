import 'package:equatable/equatable.dart';

class Food extends Equatable {
  final int? id;
  final String name;
  final List<String> ingredients;
  final int? calorie;
  final String riskLevel;
  final DateTime createdAt;
  final String? imageUrl;
  final Map<String, dynamic>? analysisResult;

  const Food({
    this.id,
    required this.name,
    required this.ingredients,
    this.calorie,
    required this.riskLevel,
    required this.createdAt,
    this.imageUrl,
    this.analysisResult,
  });

  Food copyWith({
    int? id,
    String? name,
    List<String>? ingredients,
    int? calorie,
    String? riskLevel,
    DateTime? createdAt,
    String? imageUrl,
    Map<String, dynamic>? analysisResult,
  }) {
    return Food(
      id: id ?? this.id,
      name: name ?? this.name,
      ingredients: ingredients ?? this.ingredients,
      calorie: calorie ?? this.calorie,
      riskLevel: riskLevel ?? this.riskLevel,
      createdAt: createdAt ?? this.createdAt,
      imageUrl: imageUrl ?? this.imageUrl,
      analysisResult: analysisResult ?? this.analysisResult,
    );
  }

  @override
  List<Object?> get props => [
    id,
    name,
    ingredients,
    calorie,
    riskLevel,
    createdAt,
    imageUrl,
    analysisResult,
  ];
}
