// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'food_model.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

FoodModel _$FoodModelFromJson(Map<String, dynamic> json) => FoodModel(
  id: (json['id'] as num?)?.toInt(),
  name: json['name'] as String,
  ingredients: (json['ingredients'] as List<dynamic>)
      .map((e) => e as String)
      .toList(),
  calorie: (json['calorie'] as num?)?.toInt(),
  riskLevel: json['riskLevel'] as String,
  createdAt: DateTime.parse(json['createdAt'] as String),
  imageUrl: json['imageUrl'] as String?,
  analysisResult: json['analysisResult'] as Map<String, dynamic>?,
);

Map<String, dynamic> _$FoodModelToJson(FoodModel instance) => <String, dynamic>{
  'id': instance.id,
  'name': instance.name,
  'ingredients': instance.ingredients,
  'calorie': instance.calorie,
  'riskLevel': instance.riskLevel,
  'createdAt': instance.createdAt.toIso8601String(),
  'imageUrl': instance.imageUrl,
  'analysisResult': instance.analysisResult,
};
