import 'package:dartz/dartz.dart';
import '../../core/error/failures.dart';
import '../../core/services/analysis_cache_service.dart';
import '../../domain/entities/food.dart';
import '../../domain/repositories/food_repository.dart';
import '../datasources/local/food_local_datasource.dart';
import '../datasources/remote/food_remote_datasource.dart';
import '../models/food_model_extensions.dart';

class FoodRepositoryImpl implements FoodRepository {
  final FoodLocalDataSource localDataSource;
  final FoodRemoteDataSource remoteDataSource;
  final AnalysisCacheService cacheService;

  FoodRepositoryImpl({
    required this.localDataSource,
    required this.remoteDataSource,
    required this.cacheService,
  });

  @override
  Future<Either<Failure, void>> addFood(Food food) async {
    try {
      final foodModel = food.toModel();
      await localDataSource.addFood(foodModel);
      return const Right(null);
    } on DatabaseFailure catch (e) {
      return Left(e);
    } catch (e) {
      return Left(DatabaseFailure(message: e.toString()));
    }
  }

  @override
  Future<Either<Failure, void>> deleteFood(int id) async {
    try {
      await localDataSource.deleteFood(id);
      return const Right(null);
    } on DatabaseFailure catch (e) {
      return Left(e);
    } catch (e) {
      return Left(DatabaseFailure(message: e.toString()));
    }
  }

  @override
  Future<Either<Failure, List<Food>>> getFoods() async {
    try {
      final foodModels = await localDataSource.getFoods();
      final foods = foodModels.map((model) => model.toEntity()).toList();
      return Right(foods);
    } on DatabaseFailure catch (e) {
      return Left(e);
    } catch (e) {
      return Left(DatabaseFailure(message: e.toString()));
    }
  }

  @override
  Future<Either<Failure, Food?>> getFoodById(int id) async {
    try {
      final foodModel = await localDataSource.getFoodById(id);
      return Right(foodModel?.toEntity());
    } on DatabaseFailure catch (e) {
      return Left(e);
    } catch (e) {
      return Left(DatabaseFailure(message: e.toString()));
    }
  }

  @override
  Future<Either<Failure, Map<String, dynamic>>> analyzeFood(
    String foodName,
    List<String> ingredients,
    String? imageBase64,
    int? userAge,
    double? userWeight,
    List<String>? healthConditions,
  ) async {
    // 1. Cache ใช้ได้เฉพาะการวิเคราะห์จากข้อความ (ไม่ cache รูปภาพ)
    final cacheKey = imageBase64 == null
        ? '${foodName}_${ingredients.join(',')}'.hashCode.toString()
        : null;
    if (cacheKey != null) {
      final cached = cacheService.get(cacheKey);
      if (cached != null) return Right(cached);
    }

    // 2. เรียก remote API
    try {
      final result = await remoteDataSource.analyzeFood(
        foodName: foodName,
        ingredients: ingredients,
        imageBase64: imageBase64,
        userAge: userAge,
        userWeight: userWeight,
        healthConditions: healthConditions,
      );
      // บันทึก cache เฉพาะ text-based analysis
      if (cacheKey != null) {
        await cacheService.set(cacheKey, result);
      }
      return Right(result);
    } on ServerFailure catch (e) {
      // ServerFailure ทุกประเภท → แสดง error จริงให้ผู้ใช้เห็น
      // (401 invalid key, 403 quota, 5xx server error, ภาพไม่ใช่อาหาร ฯลฯ)
      return Left(e);
    } on NetworkFailure {
      // ไม่มีอินเทอร์เน็ตจริงๆ → offline fallback
      return Right(_localFallback(foodName, ingredients));
    } catch (e) {
      return Left(GeneralFailure(message: e.toString()));
    }
  }

  /// Offline fallback — แสดงเฉพาะข้อมูลที่ ML Kit ตรวจพบได้จริง
  /// ไม่มีการเดาหรือสร้างตัวเลขโภชนาการขึ้นมาเอง
  Map<String, dynamic> _localFallback(
    String foodName,
    List<String> ingredients,
  ) {
    final detected = [
      if (foodName.isNotEmpty) foodName,
      ...ingredients,
    ].where((s) => s.isNotEmpty).toList();

    final detectedText = detected.isEmpty
        ? 'ไม่ทราบ'
        : detected.join(', ');

    return {
      'risk_level': 'Unknown',
      'health_score': 0,
      'calorie_estimate': 0,
      'protein_g': 0,
      'fat_g': 0,
      'carbs_g': 0,
      'sodium_mg': 0,
      'daily_pct_calories': 0,
      'daily_pct_protein': 0,
      'daily_pct_fat': 0,
      'daily_pct_sodium': 0,
      'health_risks': <String>[],
      'is_offline': true,
      'food_identified': detectedText,
      'recommendation':
          '📵 โหมดออฟไลน์ — ไม่สามารถเชื่อมต่อ AI ได้\n'
          'ML Kit ตรวจพบ: $detectedText\n'
          'ข้อมูลโภชนาการไม่สามารถวิเคราะห์ได้ในขณะนี้ กรุณาเชื่อมต่ออินเทอร์เน็ตแล้วลองใหม่',
    };
  }
}
