// ─── Widget Tests: AddFoodPage Form Validation ────────────────────────────────
// ทดสอบ UI ของหน้าวิเคราะห์อาหาร: ตรวจสอบ validation, ปุ่ม, และพฤติกรรม widget

import 'package:dartz/dartz.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:dom_food_analyzer/core/error/failures.dart';
import 'package:dom_food_analyzer/domain/entities/food.dart';
import 'package:dom_food_analyzer/core/usecase/usecase.dart';
import 'package:dom_food_analyzer/domain/usecases/add_food.dart';
import 'package:dom_food_analyzer/domain/usecases/analyze_food.dart';
import 'package:dom_food_analyzer/domain/usecases/delete_food.dart';
import 'package:dom_food_analyzer/domain/usecases/get_foods.dart';
import 'package:dom_food_analyzer/presentation/providers/food_notifier.dart';
import 'package:dom_food_analyzer/presentation/providers/providers.dart';
import 'package:dom_food_analyzer/presentation/pages/add_food_page.dart';

// ─── Fake Use Cases ─────────────────────────────────────────────────────────
class FakeGetFoods extends Fake implements GetFoods {
  @override
  Future<Either<Failure, List<Food>>> call(NoParams params) async =>
      const Right(<Food>[]);
}

class FakeAddFood extends Fake implements AddFood {}
class FakeDeleteFood extends Fake implements DeleteFood {}
class FakeAnalyzeFood extends Fake implements AnalyzeFood {}

/// Helper: สร้าง Widget ที่ใช้ในการทดสอบด้วย Riverpod ProviderScope
Widget buildTestWidget() {
  return ProviderScope(
    overrides: [
      foodProvider.overrideWith(
        (ref) => FoodNotifier(
          getFoods: FakeGetFoods(),
          addFood: FakeAddFood(),
          deleteFood: FakeDeleteFood(),
          analyzeFood: FakeAnalyzeFood(),
        ),
      ),
    ],
    child: const MaterialApp(home: AddFoodPage()),
  );
}

/// ขยาย viewport เพื่อให้ทุก widget อยู่บน screen เสมอ
Future<void> setLargeScreen(WidgetTester tester) async {
  await tester.binding.setSurfaceSize(const Size(800, 1400));
  tester.view.physicalSize = const Size(800, 1400);
  tester.view.devicePixelRatio = 1.0;
}

void main() {
  // ─── 1. โครงสร้าง Form ────────────────────────────────────────────────────
  group('AddFoodPage — โครงสร้าง Form', () {
    testWidgets('แสดง AppBar title "วิเคราะห์อาหาร"',
        (WidgetTester tester) async {
      await setLargeScreen(tester);
      await tester.pumpWidget(buildTestWidget());
      await tester.pump(const Duration(milliseconds: 500));

      expect(find.text('วิเคราะห์อาหาร'), findsWidgets);
    });

    testWidgets('แสดงปุ่มวิเคราะห์ด้วย AI แม้ยังไม่มีรูป',
        (WidgetTester tester) async {
      await setLargeScreen(tester);
      await tester.pumpWidget(buildTestWidget());
      await tester.pump(const Duration(milliseconds: 500));

      expect(find.text('วิเคราะห์ด้วย AI'), findsOneWidget);
    });

    testWidgets('แสดง Form และ TextFormField สำหรับกรอกชื่ออาหาร',
        (WidgetTester tester) async {
      await setLargeScreen(tester);
      await tester.pumpWidget(buildTestWidget());
      await tester.pump(const Duration(milliseconds: 500));

      expect(find.byType(Form), findsOneWidget);
      expect(find.byType(TextFormField), findsOneWidget);
    });

    testWidgets('label ช่องกรอกข้อมูลแสดงคำว่า "ชื่ออาหาร"',
        (WidgetTester tester) async {
      await setLargeScreen(tester);
      await tester.pumpWidget(buildTestWidget());
      await tester.pump(const Duration(milliseconds: 500));

      expect(find.text('ชื่ออาหาร'), findsWidgets);
    });
  });

  // ─── 2. Form Validation ───────────────────────────────────────────────────
  group('AddFoodPage — Form Validation', () {
    testWidgets('กดวิเคราะห์โดยไม่อัปโหลดรูป → แสดง snackbar เตือน',
        (WidgetTester tester) async {
      await setLargeScreen(tester);
      await tester.pumpWidget(buildTestWidget());
      await tester.pump(const Duration(milliseconds: 500));

      await tester.tap(find.text('วิเคราะห์ด้วย AI'));
      await tester.pump();

      expect(find.text('กรุณาอัปโหลดรูปก่อนวิเคราะห์'), findsOneWidget);
    });

    testWidgets('ชื่ออาหาร 1 ตัวอักษร → แสดง error "ต้องมีอย่างน้อย 2 ตัวอักษร"',
        (WidgetTester tester) async {
      await setLargeScreen(tester);
      await tester.pumpWidget(buildTestWidget());
      await tester.pump(const Duration(milliseconds: 500));

      await tester.enterText(find.byType(TextFormField), 'ก');
      await tester.pump();

      expect(
        find.text('ชื่ออาหารต้องมีอย่างน้อย 2 ตัวอักษร'),
        findsOneWidget,
      );
    });

    testWidgets('ชื่ออาหารเกิน 100 ตัวอักษร → แสดง error "ต้องไม่เกิน 100 ตัวอักษร"',
        (WidgetTester tester) async {
      await setLargeScreen(tester);
      await tester.pumpWidget(buildTestWidget());
      await tester.pump(const Duration(milliseconds: 500));

      // สร้างชื่อที่ยาว 101 ตัวอักษร
      final longName = 'ก' * 101;
      await tester.enterText(find.byType(TextFormField), longName);
      await tester.pump();

      expect(
        find.text('ชื่ออาหารต้องไม่เกิน 100 ตัวอักษร'),
        findsOneWidget,
      );
    });

    testWidgets('ชื่ออาหารว่างเปล่า → ผ่าน validation (ฟิลด์ optional)',
        (WidgetTester tester) async {
      await setLargeScreen(tester);
      await tester.pumpWidget(buildTestWidget());
      await tester.pump(const Duration(milliseconds: 500));

      // ไม่กรอกชื่อ กดวิเคราะห์ → ควร block ที่ "ไม่มีรูป" ไม่ใช่ validation
      await tester.tap(find.text('วิเคราะห์ด้วย AI'));
      await tester.pump();

      expect(find.text('กรุณาอัปโหลดรูปก่อนวิเคราะห์'), findsOneWidget);
      expect(find.text('ชื่ออาหารต้องมีอย่างน้อย 2 ตัวอักษร'), findsNothing);
    });

    testWidgets('ชื่ออาหาร whitespace ล้วน → ผ่าน validation (ถือว่าว่าง)',
        (WidgetTester tester) async {
      await setLargeScreen(tester);
      await tester.pumpWidget(buildTestWidget());
      await tester.pump(const Duration(milliseconds: 500));

      await tester.enterText(find.byType(TextFormField), '   ');
      await tester.pump();

      // whitespace ถือเป็น optional ว่าง ไม่ควรมี error
      expect(find.text('ชื่ออาหารต้องมีอย่างน้อย 2 ตัวอักษร'), findsNothing);
    });

    testWidgets('ชื่ออาหาร 2 ตัวอักษรขึ้นไป → ไม่มี validation error',
        (WidgetTester tester) async {
      await setLargeScreen(tester);
      await tester.pumpWidget(buildTestWidget());
      await tester.pump(const Duration(milliseconds: 500));

      await tester.enterText(find.byType(TextFormField), 'ข้าว');
      await tester.pump();

      expect(find.text('ชื่ออาหารต้องมีอย่างน้อย 2 ตัวอักษร'), findsNothing);
      expect(find.text('ชื่ออาหารต้องไม่เกิน 100 ตัวอักษร'), findsNothing);
    });
  });

  // ─── 3. Interaction ───────────────────────────────────────────────────────
  group('AddFoodPage — Interaction', () {
    testWidgets('พิมพ์ชื่ออาหารเข้า TextFormField ได้',
        (WidgetTester tester) async {
      await setLargeScreen(tester);
      await tester.pumpWidget(buildTestWidget());
      await tester.pump(const Duration(milliseconds: 500));

      await tester.enterText(find.byType(TextFormField), 'ส้มตำ');
      expect(find.text('ส้มตำ'), findsWidgets);
    });

    testWidgets('ล้างชื่ออาหารแล้วพิมพ์ใหม่ได้',
        (WidgetTester tester) async {
      await setLargeScreen(tester);
      await tester.pumpWidget(buildTestWidget());
      await tester.pump(const Duration(milliseconds: 500));

      await tester.enterText(find.byType(TextFormField), 'ก');
      await tester.pump();
      expect(find.text('ชื่ออาหารต้องมีอย่างน้อย 2 ตัวอักษร'), findsOneWidget);

      // พิมพ์เพิ่มให้ครบ → error หายไป
      await tester.enterText(find.byType(TextFormField), 'กะเพรา');
      await tester.pump();
      expect(find.text('ชื่ออาหารต้องมีอย่างน้อย 2 ตัวอักษร'), findsNothing);
    });

    testWidgets('ปุ่มวิเคราะห์ด้วย AI กด tap ได้ไม่ throw exception',
        (WidgetTester tester) async {
      await setLargeScreen(tester);
      await tester.pumpWidget(buildTestWidget());
      await tester.pump(const Duration(milliseconds: 500));

      await tester.tap(find.text('วิเคราะห์ด้วย AI'));
      await tester.pump();

      // แอปยังอยู่ (ไม่ crash)
      expect(find.byType(AddFoodPage), findsOneWidget);
    });
  });
}
