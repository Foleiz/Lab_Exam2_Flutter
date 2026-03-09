import 'package:dartz/dartz.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import 'package:dom_food_analyzer/core/error/failures.dart';
import 'package:dom_food_analyzer/core/usecase/usecase.dart';
import 'package:dom_food_analyzer/domain/entities/food.dart';
import 'package:dom_food_analyzer/domain/usecases/add_food.dart';
import 'package:dom_food_analyzer/domain/usecases/analyze_food.dart';
import 'package:dom_food_analyzer/domain/usecases/delete_food.dart';
import 'package:dom_food_analyzer/domain/usecases/get_foods.dart';
import 'package:dom_food_analyzer/presentation/providers/food_notifier.dart';
import 'package:dom_food_analyzer/presentation/providers/food_state.dart';

// ─── Mock Classes ────────────────────────────────────────────────────────────
class MockGetFoods extends Mock implements GetFoods {}
class MockAddFood extends Mock implements AddFood {}
class MockDeleteFood extends Mock implements DeleteFood {}
class MockAnalyzeFood extends Mock implements AnalyzeFood {}

// ─── Test Data ────────────────────────────────────────────────────────────────
final tFood = Food(
  id: 1,
  name: 'ข้าวผัด',
  ingredients: const ['ข้าว', 'ไข่', 'ต้นหอม'],
  riskLevel: 'Low',
  createdAt: DateTime(2024, 1, 1),
);

void main() {
  late MockGetFoods mockGetFoods;
  late MockAddFood mockAddFood;
  late MockDeleteFood mockDeleteFood;
  late MockAnalyzeFood mockAnalyzeFood;

  setUpAll(() {
    registerFallbackValue(const NoParams());
    registerFallbackValue(AddFoodParams(food: tFood));
    registerFallbackValue(const DeleteFoodParams(id: 0));
    registerFallbackValue(
      const AnalyzeFoodParams(foodName: '', ingredients: []),
    );
  });

  setUp(() {
    mockGetFoods = MockGetFoods();
    mockAddFood = MockAddFood();
    mockDeleteFood = MockDeleteFood();
    mockAnalyzeFood = MockAnalyzeFood();
    // Default: loadFoods() ใน constructor จะได้ empty list
    when(() => mockGetFoods(any()))
        .thenAnswer((_) async => const Right(<Food>[]));
  });

  FoodNotifier buildNotifier() => FoodNotifier(
        getFoods: mockGetFoods,
        addFood: mockAddFood,
        deleteFood: mockDeleteFood,
        analyzeFood: mockAnalyzeFood,
      );

  // ─── loadFoods ──────────────────────────────────────────────────────────────
  group('loadFoods', () {
    test('emits FoodLoaded เมื่อมีข้อมูล', () async {
      when(() => mockGetFoods(any()))
          .thenAnswer((_) async => Right([tFood]));

      final notifier = buildNotifier();
      await Future.microtask(() {}); // รอให้ constructor async เสร็จ

      expect(notifier.state, isA<FoodLoaded>());
      expect((notifier.state as FoodLoaded).foods.first.name, 'ข้าวผัด');
    });

    test('emits FoodEmptyState เมื่อไม่มีข้อมูล', () async {
      when(() => mockGetFoods(any()))
          .thenAnswer((_) async => const Right(<Food>[]));

      final notifier = buildNotifier();
      await Future.microtask(() {});

      expect(notifier.state, isA<FoodEmptyState>());
    });

    test('emits FoodError เมื่อเกิดข้อผิดพลาด', () async {
      when(() => mockGetFoods(any())).thenAnswer(
        (_) async => const Left(DatabaseFailure(message: 'DB error')),
      );

      final notifier = buildNotifier();
      await Future.microtask(() {});

      expect(notifier.state, isA<FoodError>());
      expect((notifier.state as FoodError).message, 'DB error');
    });
  });

  // ─── addFood ────────────────────────────────────────────────────────────────
  group('addFood', () {
    test('emits FoodOperationSuccess เมื่อบันทึกสำเร็จ', () async {
      when(() => mockAddFood(any()))
          .thenAnswer((_) async => const Right(null));

      final notifier = buildNotifier();
      await notifier.addFood(tFood);

      expect(notifier.state, isA<FoodOperationSuccess>());
      expect(
        (notifier.state as FoodOperationSuccess).message,
        'อาหารถูกบันทึกแล้ว',
      );
    });

    test('emits FoodError เมื่อบันทึกล้มเหลว', () async {
      when(() => mockAddFood(any())).thenAnswer(
        (_) async => const Left(DatabaseFailure(message: 'บันทึกล้มเหลว')),
      );

      final notifier = buildNotifier();
      await notifier.addFood(tFood);

      expect(notifier.state, isA<FoodError>());
    });
  });

  // ─── analyzeFood ────────────────────────────────────────────────────────────
  group('analyzeFood', () {
    test('emits FoodAnalysisLoaded เมื่อวิเคราะห์สำเร็จ (ออนไลน์)', () async {
      final analysisData = {'risk_level': 'Low', 'calorie_estimate': 123};
      when(() => mockAnalyzeFood(any()))
          .thenAnswer((_) async => Right(analysisData));

      final notifier = buildNotifier();
      await notifier.analyzeFood(
        foodName: 'test',
        ingredients: const ['a'],
        userAge: 20,
        userWeight: 60.0,
      );

      expect(notifier.state, isA<FoodAnalysisLoaded>());
      expect(
        (notifier.state as FoodAnalysisLoaded).analysisResult['risk_level'],
        'Low',
      );
    });

    test('emits FoodOffline เมื่อผลมี is_offline: true', () async {
      final offlineData = {
        'is_offline': true,
        'risk_level': 'Unknown',
        'calorie_estimate': 0,
      };
      when(() => mockAnalyzeFood(any()))
          .thenAnswer((_) async => Right(offlineData));

      final notifier = buildNotifier();
      await notifier.analyzeFood(
        foodName: 'ข้าวผัด',
        ingredients: const ['ข้าว'],
      );

      expect(notifier.state, isA<FoodOffline>());
      expect(
        (notifier.state as FoodOffline).analysisResult['is_offline'],
        true,
      );
    });

    test('emits FoodAnalysisLoaded เมื่อผล is_offline: false', () async {
      final onlineData = {
        'is_offline': false,
        'risk_level': 'Low',
        'calorie_estimate': 300,
      };
      when(() => mockAnalyzeFood(any()))
          .thenAnswer((_) async => Right(onlineData));

      final notifier = buildNotifier();
      await notifier.analyzeFood(foodName: 'ส้มตำ', ingredients: const []);

      expect(notifier.state, isA<FoodAnalysisLoaded>());
    });

    test('emits FoodError เมื่อการวิเคราะห์ล้มเหลว (ServerFailure)', () async {
      when(() => mockAnalyzeFood(any())).thenAnswer(
        (_) async =>
            const Left(ServerFailure(message: 'เซิร์ฟเวอร์ล้มเหลว')),
      );

      final notifier = buildNotifier();
      await notifier.analyzeFood(foodName: 'test', ingredients: const ['a']);

      expect(notifier.state, isA<FoodError>());
      expect((notifier.state as FoodError).message, 'เซิร์ฟเวอร์ล้มเหลว');
    });

    test('emits FoodError เมื่อการวิเคราะห์ล้มเหลว (NetworkFailure)', () async {
      when(() => mockAnalyzeFood(any())).thenAnswer(
        (_) async =>
            const Left(NetworkFailure(message: 'ไม่มีการเชื่อมต่ออินเทอร์เน็ต')),
      );

      final notifier = buildNotifier();
      await notifier.analyzeFood(foodName: 'test', ingredients: const []);

      expect(notifier.state, isA<FoodError>());
    });

    test('emits FoodError เมื่อ analyzeFood throws', () async {
      when(() => mockAnalyzeFood(any())).thenThrow(Exception('boom'));

      final notifier = buildNotifier();
      await Future.delayed(Duration.zero);
      await notifier.analyzeFood(foodName: 'x', ingredients: const ['b']);

      expect(notifier.state, isA<FoodError>());
      expect((notifier.state as FoodError).message, contains('Unexpected error'));
    });
  });

  // ─── deleteFood ─────────────────────────────────────────────────────────────
  group('deleteFood', () {
    test('emits FoodOperationSuccess เมื่อลบสำเร็จ', () async {
      when(() => mockDeleteFood(any()))
          .thenAnswer((_) async => const Right(null));

      final notifier = buildNotifier();
      await notifier.deleteFood(1);

      expect(notifier.state, isA<FoodOperationSuccess>());
      expect(
        (notifier.state as FoodOperationSuccess).message,
        'ลบอาหารแล้ว',
      );
    });

    test('emits FoodError เมื่อลบล้มเหลว', () async {
      when(() => mockDeleteFood(any())).thenAnswer(
        (_) async => const Left(DatabaseFailure(message: 'ลบล้มเหลว')),
      );

      final notifier = buildNotifier();
      await notifier.deleteFood(1);

      expect(notifier.state, isA<FoodError>());
    });
  });
}
