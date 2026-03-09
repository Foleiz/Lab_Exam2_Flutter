// ─── Integration Tests: End-to-End App Flow ───────────────────────────────────
// ทดสอบ E2E ตั้งแต่เปิดแอป → นำทาง → กรอกข้อมูล → validation → บันทึก → หน้ารวม
// รันด้วย: flutter test integration_test/ --device-id <device_id>

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';

import 'package:dom_food_analyzer/main.dart' as app;
import 'package:dom_food_analyzer/presentation/pages/add_food_page.dart';

/// pump หลาย frame โดยไม่รอ animation หยุด
/// ใช้แทน pumpAndSettle เมื่อมี repeating animation (pulse controller ใน AddFoodPage)
Future<void> pumpFrames(WidgetTester tester,
    [Duration duration = const Duration(seconds: 2)]) async {
  final end = DateTime.now().add(duration);
  while (DateTime.now().isBefore(end)) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  // ─── E2E flow ทั้งหมดรันในครั้งเดียว ────────────────────────────────────────
  // app.main() เรียกครั้งเดียว — ไม่สร้าง AppDatabase ซ้ำ / ไม่ reset GetIt
  testWidgets(
      'Integration E2E — เปิดแอป → กรอกข้อมูล → validation → บันทึก → ข้อมูลแสดงในหน้ารวม',
      (WidgetTester tester) async {
    app.main();
    await pumpFrames(tester, const Duration(seconds: 4));

    // ════════════════════════════════════════════════════════
    // 1. หน้าหลัก (Home Page)
    // ════════════════════════════════════════════════════════
    expect(find.text('Dorm Food Analyzer'), findsOneWidget,
        reason: 'หน้าหลักต้องแสดง title ของแอป');
    expect(find.byType(FloatingActionButton), findsOneWidget,
        reason: 'ต้องมีปุ่ม FAB สำหรับเพิ่มอาหาร');

    // ════════════════════════════════════════════════════════
    // 2. นำทางไปหน้า AddFood
    // ════════════════════════════════════════════════════════
    await tester.tap(find.byType(FloatingActionButton));
    await pumpFrames(tester, const Duration(seconds: 2));

    expect(find.text('วิเคราะห์อาหาร'), findsWidgets,
        reason: 'ต้องเข้าหน้า AddFood ได้');
    expect(find.byType(TextFormField), findsOneWidget,
        reason: 'ต้องมีช่องกรอกชื่ออาหาร');

    // ════════════════════════════════════════════════════════
    // 3. Form Validation — กดวิเคราะห์โดยไม่อัปโหลดรูป
    // ════════════════════════════════════════════════════════
    // scroll ไปหาปุ่มก่อน tap (ปุ่มอาจอยู่ต่ำกว่า viewport)
    await tester.ensureVisible(find.text('วิเคราะห์ด้วย AI'));
    await tester.pump(const Duration(milliseconds: 200));
    await tester.tap(find.text('วิเคราะห์ด้วย AI'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.text('กรุณาอัปโหลดรูปก่อนวิเคราะห์'), findsOneWidget,
        reason: 'ต้องแสดง SnackBar เตือนเมื่อไม่มีรูป');

    // ════════════════════════════════════════════════════════
    // 4. Form Validation — ชื่ออาหาร 1 ตัวอักษร → error
    // ════════════════════════════════════════════════════════
    await tester.enterText(find.byType(TextFormField).first, 'ก');
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));

    expect(find.text('ชื่ออาหารต้องมีอย่างน้อย 2 ตัวอักษร'), findsOneWidget,
        reason: 'ชื่อ 1 ตัวต้องมี validation error');

    // ════════════════════════════════════════════════════════
    // 5. Form Validation — ชื่ออาหารถูกต้อง → ไม่มี error
    // ════════════════════════════════════════════════════════
    await tester.enterText(find.byType(TextFormField).first, 'ข้าวผัด');
    await tester.pump(const Duration(milliseconds: 200));

    expect(find.text('ชื่ออาหารต้องมีอย่างน้อย 2 ตัวอักษร'), findsNothing,
        reason: 'ชื่อที่ถูกต้องต้องไม่มี error');
    expect(find.text('ชื่ออาหารต้องไม่เกิน 100 ตัวอักษร'), findsNothing);

    // ════════════════════════════════════════════════════════
    // 6. กดวิเคราะห์ → block เพราะไม่มีรูป (E2E step ก่อนบันทึก)
    // ════════════════════════════════════════════════════════
    await tester.ensureVisible(find.text('วิเคราะห์ด้วย AI'));
    await tester.pump(const Duration(milliseconds: 200));
    await tester.tap(find.text('วิเคราะห์ด้วย AI'));
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.text('กรุณาอัปโหลดรูปก่อนวิเคราะห์'), findsOneWidget,
        reason: 'ต้อง block ที่ validation รูปก่อนวิเคราะห์');

    // ════════════════════════════════════════════════════════
    // 7. Inject ผลวิเคราะห์ → กดบันทึก → ข้อมูลแสดงในหน้ารวม
    // ════════════════════════════════════════════════════════
    // เข้าถึง state โดยตรงเพื่อ inject ผลวิเคราะห์ (ข้ามขั้นตอน AI จริง)
    final addFoodState =
        tester.state<AddFoodPageState>(find.byType(AddFoodPage));
    addFoodState.injectAnalysisForTest({
      'risk_level': 'Low',
      'calorie_estimate': 350,
      'health_score': 75,
      'protein_g': 12,
      'fat_g': 8,
      'carbs_g': 55,
      'sodium_mg': 480,
      'daily_pct_calories': 18,
      'daily_pct_protein': 24,
      'daily_pct_fat': 12,
      'daily_pct_sodium': 32,
      'health_risks': <String>[],
      'recommendation': 'อาหารสุขภาพดี เหมาะสำหรับมื้อกลางวัน',
      'is_offline': false,
    });
    await pumpFrames(tester, const Duration(seconds: 1));

    // ปุ่มบันทึกต้องปรากฏหลัง inject ผล
    expect(find.text('บันทึกลงประวัติ'), findsOneWidget,
        reason: 'หลัง inject ผลวิเคราะห์ต้องแสดงปุ่มบันทึก');

    // กดบันทึก
    await tester.ensureVisible(find.text('บันทึกลงประวัติ'));
    await tester.pump(const Duration(milliseconds: 200));
    await tester.tap(find.text('บันทึกลงประวัติ'));
    await pumpFrames(tester, const Duration(seconds: 3));

    // กลับมาหน้า Home โดยอัตโนมัติ (FoodOperationSuccess → router.pop())
    expect(find.text('Dorm Food Analyzer'), findsOneWidget,
        reason: 'บันทึกสำเร็จต้องกลับหน้า Home');

    // ข้าวผัดต้องแสดงในรายการ
    expect(find.text('ข้าวผัด'), findsOneWidget,
        reason: 'อาหารที่บันทึกต้องแสดงในหน้ารวม');

    // ════════════════════════════════════════════════════════
    // 8. Theme Toggle — วน 3 สถานะ
    // ════════════════════════════════════════════════════════
    expect(find.byIcon(Icons.brightness_auto), findsOneWidget,
        reason: 'เริ่มต้นที่ system theme');

    await tester.tap(find.byIcon(Icons.brightness_auto));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.byIcon(Icons.light_mode), findsOneWidget,
        reason: 'กดครั้งที่ 1 → light mode');

    await tester.tap(find.byIcon(Icons.light_mode));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.byIcon(Icons.dark_mode), findsOneWidget,
        reason: 'กดครั้งที่ 2 → dark mode');

    await tester.tap(find.byIcon(Icons.dark_mode));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.byIcon(Icons.brightness_auto), findsOneWidget,
        reason: 'กดครั้งที่ 3 → วนกลับ system mode');
  });
}
