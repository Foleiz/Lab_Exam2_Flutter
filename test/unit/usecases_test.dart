// ─── Unit Tests: Use Cases ────────────────────────────────────────────────────
// ทดสอบว่า Use Case แต่ละตัวส่งต่อ params ไปยัง Repository ได้ถูกต้อง
// และ return ผลลัพธ์กลับมาตามที่ Repository ตอบ

import 'package:dartz/dartz.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import 'package:dom_food_analyzer/core/error/failures.dart';
import 'package:dom_food_analyzer/core/usecase/usecase.dart';
import 'package:dom_food_analyzer/domain/entities/food.dart';
import 'package:dom_food_analyzer/domain/repositories/food_repository.dart';
import 'package:dom_food_analyzer/domain/usecases/add_food.dart';
import 'package:dom_food_analyzer/domain/usecases/analyze_food.dart';
import 'package:dom_food_analyzer/domain/usecases/delete_food.dart';
import 'package:dom_food_analyzer/domain/usecases/get_foods.dart';

// ─── Mock Repository ─────────────────────────────────────────────────────────
class MockFoodRepository extends Mock implements FoodRepository {}

// ─── Test Data ────────────────────────────────────────────────────────────────
final tFood = Food(
  id: 1,
  name: 'ข้าวผัด',
  ingredients: const ['ข้าว', 'ไข่'],
  riskLevel: 'Low',
  createdAt: DateTime(2024, 6, 1),
);

const tAnalysisResult = {
  'risk_level': 'Low',
  'health_score': 72,
  'calorie_estimate': 350,
  'protein_g': 12,
  'fat_g': 8,
  'carbs_g': 55,
  'sodium_mg': 480,
};

void main() {
  late MockFoodRepository mockRepo;

  setUpAll(() {
    registerFallbackValue(tFood);
  });

  setUp(() {
    mockRepo = MockFoodRepository();
  });

  // ─── GetFoods ──────────────────────────────────────────────────────────────
  group('GetFoods Use Case', () {
    test('คืนค่า Right(List<Food>) เมื่อ Repository สำเร็จ', () async {
      when(() => mockRepo.getFoods())
          .thenAnswer((_) async => Right([tFood]));

      final result = await GetFoods(mockRepo)(const NoParams());

      expect(result.isRight(), true);
      result.fold(
        (_) => fail('ควรได้ Right'),
        (foods) {
          expect(foods.length, 1);
          expect(foods.first.name, 'ข้าวผัด');
          expect(foods.first.id, 1);
        },
      );
      verify(() => mockRepo.getFoods()).called(1);
    });

    test('คืนค่า Right([]) เมื่อยังไม่มีข้อมูล', () async {
      when(() => mockRepo.getFoods())
          .thenAnswer((_) async => const Right(<Food>[]));

      final result = await GetFoods(mockRepo)(const NoParams());

      expect(result, const Right(<Food>[]));
    });

    test('คืนค่า Left(DatabaseFailure) เมื่อ DB error', () async {
      when(() => mockRepo.getFoods()).thenAnswer(
        (_) async => const Left(DatabaseFailure(message: 'DB อ่านไม่ได้')),
      );

      final result = await GetFoods(mockRepo)(const NoParams());

      expect(result.isLeft(), true);
      result.fold(
        (f) => expect(f, isA<DatabaseFailure>()),
        (_) => fail('ควรได้ Left'),
      );
    });
  });

  // ─── AddFood ───────────────────────────────────────────────────────────────
  group('AddFood Use Case', () {
    test('บันทึกอาหารสำเร็จ คืนค่า Right(null)', () async {
      when(() => mockRepo.addFood(any()))
          .thenAnswer((_) async => const Right(null));

      final result = await AddFood(mockRepo)(AddFoodParams(food: tFood));

      expect(result, const Right(null));
      verify(() => mockRepo.addFood(tFood)).called(1);
    });

    test('บันทึกล้มเหลว คืนค่า Left(DatabaseFailure)', () async {
      when(() => mockRepo.addFood(any())).thenAnswer(
        (_) async => const Left(DatabaseFailure(message: 'insert ล้มเหลว')),
      );

      final result = await AddFood(mockRepo)(AddFoodParams(food: tFood));

      expect(result.isLeft(), true);
    });

    test('ส่ง food entity ที่ถูกต้องไปยัง repository', () async {
      when(() => mockRepo.addFood(any()))
          .thenAnswer((_) async => const Right(null));

      await AddFood(mockRepo)(AddFoodParams(food: tFood));

      final captured =
          verify(() => mockRepo.addFood(captureAny())).captured.first as Food;
      expect(captured.name, 'ข้าวผัด');
      expect(captured.riskLevel, 'Low');
    });
  });

  // ─── DeleteFood ────────────────────────────────────────────────────────────
  group('DeleteFood Use Case', () {
    test('ลบอาหารสำเร็จ คืนค่า Right(null)', () async {
      when(() => mockRepo.deleteFood(any()))
          .thenAnswer((_) async => const Right(null));

      final result =
          await DeleteFood(mockRepo)(const DeleteFoodParams(id: 1));

      expect(result, const Right(null));
      verify(() => mockRepo.deleteFood(1)).called(1);
    });

    test('ลบล้มเหลว คืนค่า Left(DatabaseFailure)', () async {
      when(() => mockRepo.deleteFood(any())).thenAnswer(
        (_) async => const Left(DatabaseFailure(message: 'ไม่พบ id')),
      );

      final result =
          await DeleteFood(mockRepo)(const DeleteFoodParams(id: 999));

      expect(result.isLeft(), true);
    });

    test('ส่ง id ที่ถูกต้องไปยัง repository', () async {
      when(() => mockRepo.deleteFood(any()))
          .thenAnswer((_) async => const Right(null));

      await DeleteFood(mockRepo)(const DeleteFoodParams(id: 42));

      verify(() => mockRepo.deleteFood(42)).called(1);
    });
  });

  // ─── AnalyzeFood ───────────────────────────────────────────────────────────
  group('AnalyzeFood Use Case', () {
    test('วิเคราะห์สำเร็จ คืนค่า Right(Map)', () async {
      when(() => mockRepo.analyzeFood(any(), any(), any(), any(), any(), any()))
          .thenAnswer((_) async => const Right(tAnalysisResult));

      final result = await AnalyzeFood(mockRepo)(
        const AnalyzeFoodParams(
          foodName: 'ข้าวผัด',
          ingredients: ['ข้าว', 'ไข่'],
          userAge: 22,
          userWeight: 60.0,
        ),
      );

      expect(result.isRight(), true);
      result.fold(
        (_) => fail('ควรได้ Right'),
        (data) {
          expect(data['risk_level'], 'Low');
          expect(data['health_score'], 72);
          expect(data['calorie_estimate'], 350);
        },
      );
    });

    test('วิเคราะห์ล้มเหลว (server error) คืนค่า Left(ServerFailure)',
        () async {
      when(() => mockRepo.analyzeFood(any(), any(), any(), any(), any(), any()))
          .thenAnswer(
        (_) async => const Left(ServerFailure(message: 'API key ไม่ถูกต้อง')),
      );

      final result = await AnalyzeFood(mockRepo)(
        const AnalyzeFoodParams(foodName: 'test', ingredients: []),
      );

      expect(result.isLeft(), true);
      result.fold(
        (f) => expect(f.message, 'API key ไม่ถูกต้อง'),
        (_) => fail('ควรได้ Left'),
      );
    });

    test('วิเคราะห์ล้มเหลว (ไม่มีอินเทอร์เน็ต) คืนค่า Left(NetworkFailure)',
        () async {
      when(() => mockRepo.analyzeFood(any(), any(), any(), any(), any(), any()))
          .thenAnswer(
        (_) async =>
            const Left(NetworkFailure(message: 'ไม่มีการเชื่อมต่ออินเทอร์เน็ต')),
      );

      final result = await AnalyzeFood(mockRepo)(
        const AnalyzeFoodParams(foodName: 'test', ingredients: []),
      );

      result.fold(
        (f) => expect(f, isA<NetworkFailure>()),
        (_) => fail('ควรได้ Left'),
      );
    });

    test('ส่ง params ทั้งหมดไปยัง repository อย่างถูกต้อง', () async {
      when(() => mockRepo.analyzeFood(any(), any(), any(), any(), any(), any()))
          .thenAnswer((_) async => const Right(tAnalysisResult));

      await AnalyzeFood(mockRepo)(
        const AnalyzeFoodParams(
          foodName: 'ส้มตำ',
          ingredients: ['มะละกอ', 'พริก'],
          userAge: 25,
          userWeight: 55.0,
          healthConditions: ['เบาหวาน'],
        ),
      );

      verify(() => mockRepo.analyzeFood(
            'ส้มตำ',
            ['มะละกอ', 'พริก'],
            null,
            25,
            55.0,
            ['เบาหวาน'],
          )).called(1);
    });
  });
}
