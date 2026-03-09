import 'package:hive/hive.dart';

/// Cache สำหรับผลการวิเคราะห์อาหารจาก AI
/// TTL = 1 ชั่วโมง, เก็บสูงสุด 20 รายการ (LRU)
class AnalysisCacheService {
  static const Duration _ttl = Duration(hours: 1);
  static const int _maxEntries = 20;

  final Box _box;

  AnalysisCacheService(this._box);

  /// ดึงผลจาก cache — คืน null ถ้าไม่มีหรือหมดอายุ
  Map<String, dynamic>? get(String key) {
    final entry = _box.get(key);
    if (entry == null) return null;

    final cachedAt = entry['_cachedAt'] as int?;
    if (cachedAt == null) {
      _box.delete(key);
      return null;
    }

    final age = DateTime.now().millisecondsSinceEpoch - cachedAt;
    if (age > _ttl.inMilliseconds) {
      _box.delete(key);
      return null;
    }

    final result = Map<String, dynamic>.from(entry as Map);
    result.remove('_cachedAt');
    return result;
  }

  /// บันทึกผลลง cache พร้อม timestamp
  Future<void> set(String key, Map<String, dynamic> data) async {
    // LRU eviction: ถ้าเต็มแล้วลบรายการที่มี _cachedAt เก่าที่สุด
    if (_box.length >= _maxEntries) {
      dynamic oldestKey;
      int oldestTime = DateTime.now().millisecondsSinceEpoch;
      for (final k in _box.keys) {
        final entry = _box.get(k);
        if (entry is Map) {
          final t = entry['_cachedAt'] as int? ?? 0;
          if (t <= oldestTime) {
            oldestTime = t;
            oldestKey = k;
          }
        }
      }
      if (oldestKey != null) await _box.delete(oldestKey);
    }

    await _box.put(key, {
      ...data,
      '_cachedAt': DateTime.now().millisecondsSinceEpoch,
    });
  }

  /// ล้าง cache ทั้งหมด
  Future<void> clear() async => _box.clear();
}
