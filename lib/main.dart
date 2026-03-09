import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hive_flutter/hive_flutter.dart';

import 'core/app_theme.dart';
import 'core/services/settings_service.dart';
import 'injection_container.dart';
import 'presentation/router/app_router.dart';

// Global key สำหรับแสดง SnackBar จากทุกที่ในแอป
final scaffoldMessengerKey = GlobalKey<ScaffoldMessengerState>();

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // โหลด API keys จาก .env (ไม่เก็บ key ใน source code)
  await dotenv.load(fileName: '.env');

  // Initialize Hive (ใช้สำหรับ Key-Value caching + Web fallback)
  await Hive.initFlutter();

  // food_cache box — Key-Value caching สำหรับผลวิเคราะห์ AI
  final cacheBox = await Hive.openBox('food_cache');

  // foods box — เปิดเฉพาะบน web (mobile/desktop ใช้ Drift แทน)
  final foodBox = kIsWeb ? await Hive.openBox('foods') : null;

  // ── API Keys จาก .env ────────────────────────────────────────────────────
  final openAIKeys = (dotenv.env['OPENAI_API_KEYS'] ?? '')
      .split(',')
      .map((k) => k.trim())
      .where((k) => k.isNotEmpty)
      .toList();

  final geminiKeys = (dotenv.env['GEMINI_API_KEYS'] ?? '')
      .split(',')
      .map((k) => k.trim())
      .where((k) => k.isNotEmpty)
      .toList();

  await setupServiceLocator(
    cacheBox: cacheBox,
    foodBox: foodBox,
    openAIKeys: openAIKeys,
    geminiKeys: geminiKeys,
    onProviderSwitch: (message) {
      scaffoldMessengerKey.currentState
        ?..clearSnackBars()
        ..showSnackBar(
          SnackBar(
            content: Row(
              children: [
                const Icon(Icons.swap_horiz, color: Colors.white, size: 18),
                const SizedBox(width: 8),
                Flexible(child: Text(message)),
              ],
            ),
            backgroundColor: Colors.orange[800],
            behavior: SnackBarBehavior.floating,
            duration: const Duration(seconds: 4),
          ),
        );
    },
  );

  // โหลด ThemeMode ที่บันทึกไว้จาก SharedPreferences ผ่าน SettingsService
  final savedMode = getIt<SettingsService>().getThemeMode();
  themeModeNotifier.value = _intToThemeMode(savedMode);

  runApp(const ProviderScope(child: MyApp()));
}

ThemeMode _intToThemeMode(int mode) {
  switch (mode) {
    case 1:
      return ThemeMode.light;
    case 2:
      return ThemeMode.dark;
    default:
      return ThemeMode.system;
  }
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    final appRouter = getIt<AppRouter>();
    return ValueListenableBuilder<ThemeMode>(
      valueListenable: themeModeNotifier,
      builder: (_, themeMode, child) => MaterialApp.router(
        title: 'Dorm Food Analyzer',
        scaffoldMessengerKey: scaffoldMessengerKey,
        theme: lightTheme,
        darkTheme: darkTheme,
        themeMode: themeMode,
        routerConfig: appRouter.config(),
      ),
    );
  }
}
