import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// ValueNotifier สำหรับควบคุม ThemeMode ทั่วทั้งแอป
final ValueNotifier<ThemeMode> themeModeNotifier =
    ValueNotifier(ThemeMode.system);

// ── Seed colors ───────────────────────────────────────────────────────────────
const _lightSeed = Color(0xFF5E35B1); // deep purple 600
const _darkSeed  = Color(0xFF7986CB); // indigo 300 — สว่างพอบนพื้นเข้ม

// ── Light Theme ───────────────────────────────────────────────────────────────
final ThemeData lightTheme = ThemeData(
  useMaterial3: true,
  colorScheme: ColorScheme.fromSeed(
    seedColor: _lightSeed,
    brightness: Brightness.light,
    surface: const Color(0xFFF5F3FF),       // lavender tint แทน white ล้วน
    surfaceContainerLowest: const Color(0xFFFBF9FF),
    surfaceContainerLow:    const Color(0xFFEFECF8),
    surfaceContainer:       const Color(0xFFE9E5F4),
  ),
  scaffoldBackgroundColor: const Color(0xFFF0EDF9),
  cardTheme: CardThemeData(
    color: const Color(0xFFFBF9FF),
    elevation: 0,
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
  ),
  appBarTheme: const AppBarTheme(
    systemOverlayStyle: SystemUiOverlayStyle.dark,
  ),
);

// ── Dark Theme ────────────────────────────────────────────────────────────────
final ThemeData darkTheme = ThemeData(
  useMaterial3: true,
  colorScheme: ColorScheme.fromSeed(
    seedColor: _darkSeed,
    brightness: Brightness.dark,
    surface: const Color(0xFF1C1B2E),       // navy deep — ไม่ดำสนิท
    surfaceContainerLowest: const Color(0xFF141327),
    surfaceContainerLow:    const Color(0xFF232237),
    surfaceContainer:       const Color(0xFF2A2940),
  ),
  scaffoldBackgroundColor: const Color(0xFF141327),
  cardTheme: CardThemeData(
    color: const Color(0xFF1C1B2E),
    elevation: 0,
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
  ),
  appBarTheme: const AppBarTheme(
    systemOverlayStyle: SystemUiOverlayStyle.light,
  ),
);
