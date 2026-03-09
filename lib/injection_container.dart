import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:get_it/get_it.dart';
import 'package:hive/hive.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'core/services/analysis_cache_service.dart';
import 'core/services/settings_service.dart';
import 'data/datasources/local/food_drift_datasource_impl.dart';
import 'data/datasources/local/food_local_datasource.dart';
import 'data/datasources/local/food_local_datasource_impl.dart';
import 'data/datasources/remote/food_remote_datasource.dart';
import 'data/datasources/remote/food_remote_datasource_impl.dart';
import 'data/local/app_database.dart';
import 'data/repositories/food_repository_impl.dart';
import 'domain/repositories/food_repository.dart';
import 'domain/usecases/add_food.dart';
import 'domain/usecases/analyze_food.dart';
import 'domain/usecases/delete_food.dart';
import 'domain/usecases/get_foods.dart';
import 'presentation/router/app_router.dart';

final getIt = GetIt.instance;

Future<void> setupServiceLocator({
  required Box cacheBox,
  required List<String> openAIKeys,
  List<String> geminiKeys = const [],
  void Function(String message)? onProviderSwitch,
  // foodBox ใช้เฉพาะ web (Drift ไม่รองรับ web)
  Box? foodBox,
}) async {
  // External
  getIt.registerSingleton<SharedPreferences>(
    await SharedPreferences.getInstance(),
  );

  // Settings (SharedPreferences wrapper — stores themeMode)
  getIt.registerSingleton<SettingsService>(
    SettingsService(getIt<SharedPreferences>()),
  );

  // Analysis cache (Hive food_cache — Key-Value caching)
  getIt.registerSingleton<AnalysisCacheService>(
    AnalysisCacheService(cacheBox),
  );

  // Dio
  final dio = Dio(BaseOptions(
    connectTimeout: const Duration(seconds: 8),   // เชื่อมต่อไม่ได้ใน 8s = offline
    sendTimeout:    const Duration(seconds: 20),  // ส่งรูป base64 อาจใหญ่
    receiveTimeout: const Duration(seconds: 20),  // รอ AI ตอบกลับ 20s พอ
    contentType: 'application/json',
  ));

  dio.interceptors.add(InterceptorsWrapper(
    onRequest: (options, handler) => handler.next(options),
    onResponse: (response, handler) => handler.next(response),
    onError: (err, handler) => handler.next(err),
  ));

  getIt.registerSingleton<Dio>(dio);

  // Local Data Source:
  //   - Mobile/Desktop → Drift ORM (SQLite) — Main Database
  //   - Web            → Hive (Drift Native ไม่รองรับ web)
  if (kIsWeb) {
    getIt.registerSingleton<FoodLocalDataSource>(
      FoodLocalDataSourceImpl(box: foodBox!),
    );
  } else {
    final db = AppDatabase();
    getIt.registerSingleton<AppDatabase>(db);
    getIt.registerSingleton<FoodLocalDataSource>(
      FoodDriftDataSourceImpl(db),
    );
  }

  getIt.registerSingleton<FoodRemoteDataSource>(
    FoodRemoteDataSourceImpl(
      dio: getIt<Dio>(),
      openAIKeys: openAIKeys,
      geminiKeys: geminiKeys,
      onProviderSwitch: onProviderSwitch,
    ),
  );

  // Repository
  getIt.registerSingleton<FoodRepository>(
    FoodRepositoryImpl(
      localDataSource: getIt<FoodLocalDataSource>(),
      remoteDataSource: getIt<FoodRemoteDataSource>(),
      cacheService: getIt<AnalysisCacheService>(),
    ),
  );

  // Use Cases
  getIt.registerSingleton<AddFood>(AddFood(getIt<FoodRepository>()));
  getIt.registerSingleton<GetFoods>(GetFoods(getIt<FoodRepository>()));
  getIt.registerSingleton<AnalyzeFood>(AnalyzeFood(getIt<FoodRepository>()));
  getIt.registerSingleton<DeleteFood>(DeleteFood(getIt<FoodRepository>()));

  // Router
  getIt.registerSingleton<AppRouter>(AppRouter());
}
