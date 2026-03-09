import 'dart:convert';
import 'dart:math';

import 'package:dio/dio.dart';
import '../../../core/error/failures.dart';
import 'food_remote_datasource.dart';

class FoodRemoteDataSourceImpl implements FoodRemoteDataSource {
  final Dio _dio;

  // ── OpenAI ──────────────────────────────────────────────────────────────────
  static const String _openAIBaseUrl = 'https://api.openai.com/v1';
  final List<String> _openAIKeys;
  int _openAIKeyIndex = 0;

  // ── Gemini (fallback) ───────────────────────────────────────────────────────
  static const String _geminiBaseUrl =
      'https://generativelanguage.googleapis.com/v1beta/models';
  final List<String> _geminiKeys;
  int _geminiKeyIndex = 0;

  // แจ้งเตือนเมื่อสลับ provider หรือ key
  // message = ข้อความแสดงบน SnackBar
  final void Function(String message)? _onProviderSwitch;

  // ไม่มี state ถาวร — ทุก call เริ่มจาก OpenAI เสมอ

  FoodRemoteDataSourceImpl({
    required Dio dio,
    required List<String> openAIKeys,
    List<String> geminiKeys = const [],
    void Function(String message)? onProviderSwitch,
  })  : _dio = dio,
        _openAIKeys = openAIKeys.isNotEmpty ? openAIKeys : [''],
        _geminiKeys = geminiKeys,
        _onProviderSwitch = onProviderSwitch;

  String get _currentOpenAIKey => _openAIKeys[_openAIKeyIndex];
  String get _currentGeminiKey =>
      _geminiKeys.isNotEmpty ? _geminiKeys[_geminiKeyIndex] : '';

  // สลับ OpenAI key — true ถ้ายังมี key อื่น, false ถ้าหมด
  bool _rotateOpenAIKey() {
    final next = (_openAIKeyIndex + 1) % _openAIKeys.length;
    if (next == 0 && _openAIKeys.length == 1) return false;
    _openAIKeyIndex = next;
    return true;
  }

  // สลับ Gemini key — true ถ้ายังมี key อื่น
  bool _rotateGeminiKey() {
    if (_geminiKeys.length <= 1) return false;
    _geminiKeyIndex = (_geminiKeyIndex + 1) % _geminiKeys.length;
    return true;
  }

  // ─── System prompt ──────────────────────────────────────────────────────────
  static const String _systemPrompt =
      'You are an expert Thai food nutritionist with 20+ years of experience. '
      'You MUST always respond with valid JSON only — no markdown, no extra text.\n\n'
      'Your expertise:\n'
      '- Accurate macronutrient calculation for Thai dishes: กะเพรา, ส้มตำ, ต้มยำ, แกง, ผัด, ข้าวมันไก่, ยำ, ลาบ, etc.\n'
      '- Thai cooking methods: ผัด (stir-fry/oily), ทอด (fried/crispy), ต้ม (boil/broth), ย่าง (grilled/lean), นึ่ง (steamed/light)\n'
      '- Visual assessment of ingredients, oil amount, portion size from food images\n\n'
      'JSON field "is_food":\n'
      '- Set to FALSE if the image does NOT show food or beverage (e.g. people, animals, objects, nature, text, documents)\n'
      '- Set to TRUE if the image shows any food or drink item\n'
      '- Be strict: when in doubt whether it is food, set is_food to false';

  // ─── Main entry ─────────────────────────────────────────────────────────────
  @override
  Future<Map<String, dynamic>> analyzeFood({
    required String foodName,
    required List<String> ingredients,
    String? imageBase64,
    int? userAge,
    double? userWeight,
    List<String>? healthConditions,
  }) async {
    // ตรวจสอบว่ามี key จริงๆ ก่อนเรียก API
    final hasGemini = _geminiKeys.any((k) => k.isNotEmpty);
    final hasOpenAI = _openAIKeys.any((k) => k.isNotEmpty);
    if (!hasGemini && !hasOpenAI) {
      throw const ServerFailure(
        message: 'ไม่มี API Key — กรุณาเพิ่ม key ใน .env แล้วรีสตาร์ทแอป',
      );
    }

    final prompt = _buildUserPrompt(
      foodName: foodName,
      ingredients: ingredients,
      userAge: userAge,
      userWeight: userWeight,
      healthConditions: healthConditions,
      hasImage: imageBase64 != null,
    );

    // ── ลอง Gemini ก่อน (reset รายวัน, ฟรี 1500 req/day) ────────────────────
    if (_geminiKeys.isNotEmpty) {
      try {
        return await _callGemini(prompt: prompt, imageBase64: imageBase64);
      } on _RateLimitExhaustedException {
        if (_openAIKeys.first.isEmpty) {
          throw ServerFailure(
              message:
                  'Gemini keys ทั้งหมดถึง rate limit – กรุณารอพรุ่งนี้หรือเพิ่ม key ใหม่');
        }
        _onProviderSwitch?.call('Gemini rate limit – สลับไปใช้ OpenAI แล้ว');
      }
    }

    // ── Fallback: ลอง OpenAI ─────────────────────────────────────────────────
    try {
      return await _callOpenAI(prompt: prompt, imageBase64: imageBase64);
    } on _RateLimitExhaustedException {
      // ทุก key หมดแล้ว — ให้ BLoC แสดง error
      throw ServerFailure(
          message:
              'API ทั้ง Gemini และ OpenAI ถึง rate limit – กรุณารอพรุ่งนี้หรือเพิ่ม key ใหม่');
    }
  }

  // ─── OpenAI call ────────────────────────────────────────────────────────────
  Future<Map<String, dynamic>> _callOpenAI({
    required String prompt,
    String? imageBase64,
  }) async {
    final rand = Random();
    int connectAttempts = 0;
    int keysAttemptedInRound = 0; // นับ key ที่ลองแล้วใน round นี้

    while (true) {
      try {
        final userContent = imageBase64 != null
            ? [
                {'type': 'text', 'text': prompt},
                {
                  'type': 'image_url',
                  'image_url': {'url': imageBase64},
                },
              ]
            : prompt;

        final body = <String, dynamic>{
          'model': 'gpt-4o-mini',
          'messages': [
            {'role': 'system', 'content': _systemPrompt},
            {'role': 'user', 'content': userContent},
          ],
          'response_format': {'type': 'json_object'},
          'max_tokens': 2048,
        };

        final response = await _dio.post(
          '$_openAIBaseUrl/chat/completions',
          options: Options(
            headers: {
              'Authorization': 'Bearer $_currentOpenAIKey',
              'Content-Type': 'application/json',
            },
            validateStatus: (_) => true,
          ),
          data: body,
        );

        if (response.statusCode == 200) {
          return _parseStructuredResponse(
              response.data['choices'][0]['message']['content'] as String);
        }

        if (response.statusCode == 429) {
          keysAttemptedInRound++;
          if (keysAttemptedInRound < _openAIKeys.length) {
            // ยังมี key อื่นที่ยังไม่ได้ลอง → rotate แล้วลอง
            _rotateOpenAIKey();
            continue;
          }
          // ลอง key ทุกตัวครบแล้วในรอบนี้ → หมดแล้วจริงๆ
          throw _RateLimitExhaustedException();
        }

        throw ServerFailure(
            message: 'OpenAI error (status ${response.statusCode})');
      } on DioException catch (e) {
        if (e.type == DioExceptionType.connectionError) {
          throw NetworkFailure(message: e.message ?? 'Network error');
        }
        if (e.type == DioExceptionType.receiveTimeout ||
            e.type == DioExceptionType.sendTimeout) {
          throw NetworkFailure(message: 'Server timeout');
        }
        if (e.response?.statusCode == 429) {
          keysAttemptedInRound++;
          if (keysAttemptedInRound < _openAIKeys.length) {
            _rotateOpenAIKey();
            continue;
          }
          throw _RateLimitExhaustedException();
        }
        connectAttempts++;
        if (connectAttempts < 2) {
          await Future.delayed(const Duration(seconds: 1) +
              Duration(milliseconds: rand.nextInt(300)));
          continue;
        }
        throw NetworkFailure(message: e.message ?? 'Network error');
      } catch (e) {
        if (e is ServerFailure || e is NetworkFailure ||
            e is _RateLimitExhaustedException) { rethrow; }
        throw GeneralFailure(message: e.toString());
      }
    }
  }

  // ─── Gemini call ────────────────────────────────────────────────────────────
  Future<Map<String, dynamic>> _callGemini({
    required String prompt,
    String? imageBase64,
  }) async {
    final rand = Random();
    int connectAttempts = 0;
    int rateLimitRetries = 0;
    int keysAttemptedInRound = 0; // นับ key ที่ลองแล้วใน round นี้

    while (true) {
      try {
        // รวม system prompt + user prompt เป็น parts เดียว (Gemini ไม่มี system role)
        final parts = <Map<String, dynamic>>[
          {'text': '$_systemPrompt\n\n$prompt'},
        ];

        // เพิ่มรูปภาพ (Gemini ใช้ inline_data ไม่ใช่ URL)
        if (imageBase64 != null) {
          // ตัด prefix "data:image/jpeg;base64," ออก
          final base64Data = imageBase64.contains(',')
              ? imageBase64.split(',').last
              : imageBase64;
          // ตรวจจับ mime type จาก prefix
          final mimeType = imageBase64.startsWith('data:image/png')
              ? 'image/png'
              : 'image/jpeg';
          parts.insert(0, {
            'inline_data': {'mime_type': mimeType, 'data': base64Data},
          });
        }

        final body = {
          'contents': [
            {'parts': parts}
          ],
          'generationConfig': {
            'temperature': 0.1,
            'maxOutputTokens': 2048,
            'responseMimeType': 'application/json',
          },
        };

        final response = await _dio.post(
          '$_geminiBaseUrl/gemini-flash-latest:generateContent?key=$_currentGeminiKey',
          options: Options(
            headers: {'Content-Type': 'application/json'},
            validateStatus: (_) => true,
          ),
          data: body,
        );

        if (response.statusCode == 200) {
          final content = response.data['candidates'][0]['content']['parts'][0]
              ['text'] as String;
          return _parseStructuredResponse(content);
        }

        if (response.statusCode == 429) {
          keysAttemptedInRound++;
          if (keysAttemptedInRound < _geminiKeys.length) {
            // ยังมี key อื่นที่ยังไม่ได้ลอง → rotate แล้วลอง
            _rotateGeminiKey();
            continue;
          }
          // ลอง key ทุกตัวครบแล้ว → รอแล้ว retry (15 req/min limit)
          keysAttemptedInRound = 0;
          if (rateLimitRetries < 2) {
            rateLimitRetries++;
            await Future.delayed(Duration(seconds: 5 * rateLimitRetries) +
                Duration(milliseconds: rand.nextInt(1000)));
            continue;
          }
          throw _RateLimitExhaustedException();
        }

        // 503 = Gemini overloaded → สลับไป OpenAI แทน
        if (response.statusCode == 503) {
          throw _RateLimitExhaustedException();
        }
        final errMsg = response.data is Map
            ? (response.data['error']?['message'] as String? ?? '${response.statusCode}')
            : '${response.statusCode}';
        throw ServerFailure(message: 'Gemini error: $errMsg');
      } on DioException catch (e) {
        // network ไม่มีจริงๆ — ออกทันที ไม่ retry
        if (e.type == DioExceptionType.connectionError) {
          throw NetworkFailure(message: e.message ?? 'Network error');
        }
        // server ได้รับ request แล้วแต่ตอบช้า — ไม่ retry (จะยิ่งรอนาน)
        if (e.type == DioExceptionType.receiveTimeout ||
            e.type == DioExceptionType.sendTimeout) {
          throw NetworkFailure(message: 'Server timeout');
        }
        if (e.response?.statusCode == 429) {
          keysAttemptedInRound++;
          if (keysAttemptedInRound < _geminiKeys.length) {
            _rotateGeminiKey();
            continue;
          }
          keysAttemptedInRound = 0;
          if (rateLimitRetries < 2) {
            rateLimitRetries++;
            await Future.delayed(Duration(seconds: 5 * rateLimitRetries) +
                Duration(milliseconds: rand.nextInt(1000)));
            continue;
          }
          throw _RateLimitExhaustedException();
        }
        // connectTimeout (ชั่วคราว) — retry 1 ครั้งด้วย delay สั้น
        connectAttempts++;
        if (connectAttempts < 2) {
          await Future.delayed(const Duration(seconds: 1) +
              Duration(milliseconds: rand.nextInt(300)));
          continue;
        }
        throw NetworkFailure(message: e.message ?? 'Network error');
      } catch (e) {
        if (e is ServerFailure || e is NetworkFailure ||
            e is _RateLimitExhaustedException) { rethrow; }
        throw GeneralFailure(message: e.toString());
      }
    }
  }

  // ─── User prompt ────────────────────────────────────────────────────────────
  String _buildUserPrompt({
    required String foodName,
    required List<String> ingredients,
    int? userAge,
    double? userWeight,
    List<String>? healthConditions,
    bool hasImage = false,
  }) {
    final ctx = StringBuffer();
    if (userAge != null) ctx.write('User age: $userAge years. ');
    if (userWeight != null) ctx.write('Weight: ${userWeight}kg. ');
    if (healthConditions != null && healthConditions.isNotEmpty) {
      ctx.write('Health conditions: ${healthConditions.join(', ')}. ');
    }

    if (hasImage) {
      return '''
Look at the image carefully. Food name hint: "${foodName.isEmpty ? 'identify from image' : foodName}"
Additional notes: ${ingredients.isEmpty ? 'none' : ingredients.join(', ')}
${ctx.isNotEmpty ? ctx.toString() : ''}

Return this JSON. If the image is NOT food/drink, set is_food to false and fill only error field:
{
  "is_food": true or false,
  "error": "ภาพนี้ไม่ใช่รูปอาหาร กรุณาถ่ายรูปอาหารแล้วลองใหม่",
  "food_name": "ชื่ออาหารที่วิเคราะห์ได้",
  "risk_level": "Low" or "Medium" or "High",
  "health_score": 0-100,
  "calories": kcal integer,
  "protein_g": grams integer,
  "fat_g": grams integer,
  "carbs_g": grams integer,
  "sodium_mg": mg integer,
  "daily_pct_calories": % of 2000kcal,
  "daily_pct_protein": % of 50g,
  "daily_pct_fat": % of 65g,
  "daily_pct_sodium": % of 2300mg,
  "health_risks": ["ความเสี่ยงในภาษาไทย"],
  "recommendation": "คำแนะนำ 2-3 ประโยคในภาษาไทย"
}

For is_food=true: base nutrition on what you visually see (oil, ingredients, portion size, cooking method). Risk: Low(score≥65), Medium(40-64), High(<40).
''';
    } else {
      return '''
Analyze this Thai food by name and return JSON:

Food name: "${foodName.isEmpty ? 'not specified' : foodName}"
Ingredients: ${ingredients.isEmpty ? 'not specified' : ingredients.join(', ')}
${ctx.isNotEmpty ? ctx.toString() : ''}

{
  "is_food": true,
  "food_name": "ชื่ออาหาร",
  "risk_level": "Low" or "Medium" or "High",
  "health_score": 0-100,
  "calories": kcal,
  "protein_g": grams,
  "fat_g": grams,
  "carbs_g": <integer grams>,
  "sodium_mg": <integer milligrams>,
  "daily_pct_calories": <integer % of 2000kcal daily value>,
  "daily_pct_protein": <integer % of 50g daily value>,
  "daily_pct_fat": <integer % of 65g daily value>,
  "daily_pct_sodium": <integer % of 2300mg daily value>,
  "health_risks": ["Thai language risk", ...],
  "recommendation": "2-3 sentences of specific Thai language dietary advice"
}

Risk level guide: Low(score≥65), Medium(40-64), High(<40)
''';
    }
  }

  // ─── Parse response ─────────────────────────────────────────────────────────
  Map<String, dynamic> _parseStructuredResponse(String content) {
    try {
      final jsonMatch = RegExp(r'\{[\s\S]*\}').firstMatch(content);
      if (jsonMatch != null) {
        final json =
            jsonDecode(jsonMatch.group(0)!) as Map<String, dynamic>;

        final isFood = json['is_food'];
        if (isFood == false || json['not_food'] == true) {
          throw ServerFailure(
              message: json['error']?.toString() ??
                  'ภาพนี้ไม่ใช่รูปอาหาร กรุณาถ่ายรูปอาหารแล้วลองใหม่');
        }

        return {
          'risk_level': json['risk_level'] ?? 'Low',
          'health_score': (json['health_score'] as num?)?.toInt() ?? 50,
          'calorie_estimate': (json['calories'] as num?)?.toInt() ?? 0,
          'protein_g': (json['protein_g'] as num?)?.toInt() ?? 0,
          'fat_g': (json['fat_g'] as num?)?.toInt() ?? 0,
          'carbs_g': (json['carbs_g'] as num?)?.toInt() ?? 0,
          'sodium_mg': (json['sodium_mg'] as num?)?.toInt() ?? 0,
          'daily_pct_calories':
              (json['daily_pct_calories'] as num?)?.toInt() ?? 0,
          'daily_pct_protein':
              (json['daily_pct_protein'] as num?)?.toInt() ?? 0,
          'daily_pct_fat': (json['daily_pct_fat'] as num?)?.toInt() ?? 0,
          'daily_pct_sodium':
              (json['daily_pct_sodium'] as num?)?.toInt() ?? 0,
          'health_risks': (json['health_risks'] as List?)
                  ?.map((e) => e.toString())
                  .toList() ??
              [],
          'recommendation':
              json['recommendation']?.toString() ?? 'ไม่มีข้อมูล',
          if (json['food_name'] != null)
            'food_identified': json['food_name'].toString()
          else if (json['food_identified'] != null)
            'food_identified': json['food_identified'].toString(),
        };
      }
    } on ServerFailure {
      rethrow;
    } catch (_) {}

    return {
      'risk_level': _extractRiskLevel(content),
      'health_score': 50,
      'calorie_estimate': _extractCalories(content),
      'protein_g': 0,
      'fat_g': 0,
      'carbs_g': 0,
      'sodium_mg': 0,
      'daily_pct_calories': 0,
      'daily_pct_protein': 0,
      'daily_pct_fat': 0,
      'daily_pct_sodium': 0,
      'health_risks': _extractHealthRisks(content),
      'recommendation': content,
    };
  }

  String _extractRiskLevel(String content) {
    if (content.contains('High') || content.contains('สูง')) return 'High';
    if (content.contains('Medium') || content.contains('ปานกลาง')) {
      return 'Medium';
    }
    return 'Low';
  }

  List<String> _extractHealthRisks(String content) {
    final risks = <String>[];
    if (content.toLowerCase().contains('fat') || content.contains('ไขมัน')) {
      risks.add('ไขมันสูง');
    }
    if (content.toLowerCase().contains('sodium') ||
        content.contains('โซเดียม')) {
      risks.add('โซเดียมสูง');
    }
    if (content.toLowerCase().contains('sugar') ||
        content.contains('น้ำตาล')) {
      risks.add('น้ำตาลสูง');
    }
    return risks.isNotEmpty ? risks : ['ไม่พบความเสี่ยงที่ชัดเจน'];
  }

  int _extractCalories(String content) {
    final regex = RegExp(r'(\d+)\s*(cal|kcal|แคลอรี่)');
    final match = regex.firstMatch(content);
    return int.tryParse(match?.group(1) ?? '0') ?? 0;
  }
}

// ── internal exception ────────────────────────────────────────────────────────
class _RateLimitExhaustedException implements Exception {}
