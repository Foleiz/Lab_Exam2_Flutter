abstract class FoodRemoteDataSource {
  Future<Map<String, dynamic>> analyzeFood({
    required String foodName,
    required List<String> ingredients,
    String? imageBase64,
    int? userAge,
    double? userWeight,
    List<String>? healthConditions,
  });
}
