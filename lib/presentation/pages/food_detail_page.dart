import 'dart:io';
import 'dart:math';

import 'package:auto_route/auto_route.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../domain/entities/food.dart';
import '../providers/food_state.dart';
import '../providers/providers.dart';

@RoutePage()
class FoodDetailPage extends ConsumerStatefulWidget {
  final Food food;
  const FoodDetailPage({super.key, required this.food});

  @override
  ConsumerState<FoodDetailPage> createState() => _FoodDetailPageState();
}

class _FoodDetailPageState extends ConsumerState<FoodDetailPage> {
  // ── Implicit animation state ──────────────────────────────────────────────
  // เนื้อหาจะ fade-in + ขยายหลังจากหน้าโหลด
  bool _contentVisible = false;

  @override
  void initState() {
    super.initState();
    // หน่วงเล็กน้อยให้ Hero animation เสร็จก่อน แล้วค่อย animate เนื้อหา
    Future.delayed(const Duration(milliseconds: 200), () {
      if (mounted) setState(() => _contentVisible = true);
    });
  }

  Food get food => widget.food;

  @override
  Widget build(BuildContext context) {
    // Pop เมื่อลบสำเร็จ
    ref.listen<FoodState>(foodProvider, (previous, state) {
      if (state is FoodOperationSuccess) {
        context.router.pop();
      }
    });

    return Scaffold(
        backgroundColor: Theme.of(context).colorScheme.surfaceContainerLowest,
        body: CustomScrollView(
          slivers: [
            _buildSliverAppBar(context),
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 100),
                // ── AnimatedOpacity: เนื้อหา fade-in เมื่อหน้าโหลด (Implicit Animation) ──
                child: AnimatedOpacity(
                  opacity: _contentVisible ? 1.0 : 0.0,
                  duration: const Duration(milliseconds: 400),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 400),
                    transform: Matrix4.translationValues(
                        0, _contentVisible ? 0 : 30, 0),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const SizedBox(height: 16),
                        _buildHealthScoreCard(context),
                        const SizedBox(height: 16),
                        _buildNutritionGrid(context),
                        const SizedBox(height: 16),
                        _buildDailyPctSection(context),
                        const SizedBox(height: 16),
                        if (_healthRisks.isNotEmpty) ...[
                          _buildRisksCard(context),
                          const SizedBox(height: 16),
                        ],
                        _buildRecommendationCard(context),
                        const SizedBox(height: 16),
                        _buildInfoRow(context),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
        bottomNavigationBar: _buildDeleteBar(context),
      );
  }

  // ─── Sliver App Bar with Hero image ────────────────────────────────────────
  Widget _buildSliverAppBar(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final borderColor = _riskColor(food.riskLevel);
    final hasImage =
        food.imageUrl != null && food.imageUrl!.isNotEmpty && !kIsWeb;
    final heroTag =
        'food_img_${food.id ?? food.createdAt.millisecondsSinceEpoch}';

    return SliverAppBar(
      expandedHeight: hasImage ? 280 : 160,
      pinned: true,
      backgroundColor: cs.primary,
      foregroundColor: Colors.white,
      flexibleSpace: FlexibleSpaceBar(
        titlePadding: const EdgeInsets.fromLTRB(56, 0, 16, 16),
        title: Text(
          food.name.isEmpty ? 'อาหารจากรูป' : food.name,
          style: const TextStyle(
              color: Colors.white, fontWeight: FontWeight.bold, fontSize: 15),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        // ── Hero Animation: ภาพขยายจาก thumbnail ในรายการ ──────────────────
        background: hasImage
            ? Hero(
                tag: heroTag,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    Image.file(
                      File(food.imageUrl!),
                      fit: BoxFit.cover,
                      errorBuilder: (_, err, stack) =>
                          _gradientBackground(cs, borderColor),
                    ),
                    Container(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [
                            Colors.transparent,
                            Colors.black.withAlpha(160),
                          ],
                          stops: const [0.5, 1.0],
                        ),
                      ),
                    ),
                  ],
                ),
              )
            : _gradientBackground(cs, borderColor),
      ),
    );
  }

  Widget _gradientBackground(ColorScheme cs, Color borderColor) {
    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [cs.primary, borderColor.withAlpha(200)],
        ),
      ),
      child: Center(
        child: Icon(_riskIcon(food.riskLevel),
            color: Colors.white.withAlpha(80), size: 80),
      ),
    );
  }

  // ─── Health Score Card ──────────────────────────────────────────────────────
  Widget _buildHealthScoreCard(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final isOffline = food.analysisResult?['is_offline'] == true;
    final score = (food.analysisResult?['health_score'] as num?)?.toInt() ?? 0;
    final color = isOffline ? Colors.grey : _scoreColor(score);
    final riskColor = _riskColor(food.riskLevel);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (isOffline)
          Container(
            width: double.infinity,
            margin: const EdgeInsets.only(bottom: 12),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: BoxDecoration(
              color: Colors.grey.withAlpha(30),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: Colors.grey.withAlpha(80)),
            ),
            child: Row(
              children: [
                const Icon(Icons.wifi_off, color: Colors.grey, size: 18),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'โหมดออฟไลน์ — ข้อมูลโภชนาการไม่สามารถวิเคราะห์ได้\nกรุณาเชื่อมต่ออินเทอร์เน็ตเพื่อผลลัพธ์ที่ถูกต้อง',
                    style: TextStyle(fontSize: 12, color: Colors.grey[700]),
                  ),
                ),
              ],
            ),
          ),
        Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: cs.surface,
            borderRadius: BorderRadius.circular(20),
            boxShadow: [
              BoxShadow(
                  color: color.withAlpha(30), blurRadius: 12, offset: const Offset(0, 4))
            ],
          ),
          child: Row(
            children: [
              // Score ring
              SizedBox(
                width: 90,
                height: 90,
                child: CustomPaint(
                  painter: _RingPainter(isOffline ? 0 : score / 100, color),
                  child: Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text(isOffline ? 'N/A' : '$score',
                            style: TextStyle(
                                fontSize: isOffline ? 16 : 26,
                                fontWeight: FontWeight.bold,
                                color: color)),
                        if (!isOffline)
                          Text('/100',
                              style: TextStyle(fontSize: 10, color: Colors.grey[500])),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 20),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('คะแนนสุขภาพ',
                        style: Theme.of(context).textTheme.labelMedium?.copyWith(
                            color: cs.onSurfaceVariant)),
                    const SizedBox(height: 4),
                    Text(
                      isOffline
                          ? 'ไม่มีข้อมูล (ออฟไลน์)'
                          : score >= 70
                              ? 'อาหารดีต่อสุขภาพ'
                              : score >= 45
                                  ? 'ควรรับประทานพอดี'
                                  : 'ควรลดการบริโภค',
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.bold, color: color),
                    ),
                    const SizedBox(height: 10),
                    Container(
                      padding:
                          const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
                      decoration: BoxDecoration(
                        color: riskColor.withAlpha(20),
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(color: riskColor.withAlpha(80)),
                      ),
                      child: Text(
                        _riskLabel(food.riskLevel),
                        style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.bold,
                            color: riskColor),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  // ─── Nutrition Grid ─────────────────────────────────────────────────────────
  Widget _buildNutritionGrid(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final r = food.analysisResult ?? {};
    final cal = (r['calorie_estimate'] as num?)?.toInt() ?? 0;
    final pro = (r['protein_g'] as num?)?.toInt() ?? 0;
    final fat = (r['fat_g'] as num?)?.toInt() ?? 0;
    final carb = (r['carbs_g'] as num?)?.toInt() ?? 0;
    final sodium = (r['sodium_mg'] as num?)?.toInt() ?? 0;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: cs.surface,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
              color: Colors.black.withAlpha(10),
              blurRadius: 8,
              offset: const Offset(0, 3))
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('สารอาหาร',
              style: Theme.of(context)
                  .textTheme
                  .titleSmall
                  ?.copyWith(fontWeight: FontWeight.bold)),
          const SizedBox(height: 14),
          Row(
            children: [
              _nutriCell(context, '🔥', '$cal', 'kcal', Colors.deepOrange),
              _nutriCell(context, '🥩', '${pro}g', 'โปรตีน', Colors.blue),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              _nutriCell(context, '🧈', '${fat}g', 'ไขมัน', Colors.amber[700]!),
              _nutriCell(context, '🍚', '${carb}g', 'คาร์บ', Colors.purple),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              _nutriCell(
                  context, '🧂', '${sodium}mg', 'โซเดียม', Colors.teal),
              Expanded(child: Container()),
            ],
          ),
        ],
      ),
    );
  }

  Widget _nutriCell(
      BuildContext context, String emoji, String value, String label, Color color) {
    final cs = Theme.of(context).colorScheme;
    return Expanded(
      child: Container(
        margin: const EdgeInsets.only(right: 8),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          color: color.withAlpha(15),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: color.withAlpha(40)),
        ),
        child: Row(
          children: [
            Text(emoji, style: const TextStyle(fontSize: 20)),
            const SizedBox(width: 8),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(value,
                    style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                        color: color)),
                Text(label,
                    style: TextStyle(
                        fontSize: 11, color: cs.onSurfaceVariant)),
              ],
            ),
          ],
        ),
      ),
    );
  }

  // ─── Daily % Section ────────────────────────────────────────────────────────
  Widget _buildDailyPctSection(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final r = food.analysisResult ?? {};
    final pctCal = (r['daily_pct_calories'] as num?)?.toInt() ?? 0;
    final pctPro = (r['daily_pct_protein'] as num?)?.toInt() ?? 0;
    final pctFat = (r['daily_pct_fat'] as num?)?.toInt() ?? 0;
    final pctSod = (r['daily_pct_sodium'] as num?)?.toInt() ?? 0;

    if (pctCal == 0 && pctPro == 0 && pctFat == 0 && pctSod == 0) {
      return const SizedBox.shrink();
    }

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: cs.surface,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
              color: Colors.black.withAlpha(10),
              blurRadius: 8,
              offset: const Offset(0, 3))
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('% ปริมาณต่อวัน (DV)',
              style: Theme.of(context)
                  .textTheme
                  .titleSmall
                  ?.copyWith(fontWeight: FontWeight.bold)),
          const SizedBox(height: 14),
          _pctBar(context, 'พลังงาน', pctCal, Colors.deepOrange),
          _pctBar(context, 'โปรตีน', pctPro, Colors.blue),
          _pctBar(context, 'ไขมัน', pctFat, Colors.amber[700]!),
          _pctBar(context, 'โซเดียม', pctSod, Colors.teal),
        ],
      ),
    );
  }

  Widget _pctBar(
      BuildContext context, String label, int pct, Color color) {
    final cs = Theme.of(context).colorScheme;
    final clamped = (pct / 100).clamp(0.0, 1.0);
    final isHigh = pct > 60;

    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(label,
                  style: TextStyle(fontSize: 13, color: cs.onSurfaceVariant)),
              Text('$pct%',
                  style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.bold,
                      color: isHigh ? Colors.red : color)),
            ],
          ),
          const SizedBox(height: 5),
          ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: LinearProgressIndicator(
              value: clamped,
              backgroundColor: color.withAlpha(20),
              valueColor:
                  AlwaysStoppedAnimation(isHigh ? Colors.red : color),
              minHeight: 8,
            ),
          ),
        ],
      ),
    );
  }

  // ─── Health Risks ───────────────────────────────────────────────────────────
  List<String> get _healthRisks {
    final raw = food.analysisResult?['health_risks'];
    if (raw is List) return raw.map((e) => e.toString()).toList();
    return [];
  }

  Widget _buildRisksCard(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: cs.surface,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
              color: Colors.black.withAlpha(10),
              blurRadius: 8,
              offset: const Offset(0, 3))
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.warning_amber_rounded,
                  color: Colors.orange[700], size: 18),
              const SizedBox(width: 6),
              Text('ความเสี่ยง',
                  style: Theme.of(context)
                      .textTheme
                      .titleSmall
                      ?.copyWith(fontWeight: FontWeight.bold)),
            ],
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: _healthRisks
                .map((r) => Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 12, vertical: 6),
                      decoration: BoxDecoration(
                        color: Colors.red.withAlpha(15),
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(color: Colors.red.withAlpha(60)),
                      ),
                      child: Text(r,
                          style: const TextStyle(
                              fontSize: 12,
                              color: Colors.red,
                              fontWeight: FontWeight.w600)),
                    ))
                .toList(),
          ),
        ],
      ),
    );
  }

  // ─── Recommendation ─────────────────────────────────────────────────────────
  Widget _buildRecommendationCard(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final rec =
        food.analysisResult?['recommendation']?.toString() ?? 'ไม่มีข้อมูล';

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        gradient: LinearGradient(colors: [
          cs.primaryContainer.withAlpha(80),
          cs.secondaryContainer.withAlpha(60),
        ]),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: cs.primary.withAlpha(40)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.lightbulb_outline, color: cs.primary, size: 18),
              const SizedBox(width: 6),
              Text('คำแนะนำ',
                  style: Theme.of(context)
                      .textTheme
                      .titleSmall
                      ?.copyWith(
                          fontWeight: FontWeight.bold, color: cs.primary)),
            ],
          ),
          const SizedBox(height: 10),
          Text(rec,
              style: Theme.of(context)
                  .textTheme
                  .bodyMedium
                  ?.copyWith(height: 1.6, color: cs.onSurfaceVariant)),
        ],
      ),
    );
  }

  // ─── Info row (ingredients + date) ─────────────────────────────────────────
  Widget _buildInfoRow(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final date = food.createdAt;
    final dateStr =
        '${date.day}/${date.month}/${date.year} ${date.hour}:${date.minute.toString().padLeft(2, '0')}';

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: cs.surface,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
              color: Colors.black.withAlpha(10),
              blurRadius: 8,
              offset: const Offset(0, 3))
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (food.ingredients.isNotEmpty) ...[
            Text('ส่วนผสม',
                style: Theme.of(context)
                    .textTheme
                    .titleSmall
                    ?.copyWith(fontWeight: FontWeight.bold)),
            const SizedBox(height: 8),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: food.ingredients
                  .map((i) => Chip(
                        label: Text(i,
                            style: const TextStyle(fontSize: 12)),
                        padding: EdgeInsets.zero,
                        materialTapTargetSize:
                            MaterialTapTargetSize.shrinkWrap,
                        backgroundColor:
                            cs.secondaryContainer.withAlpha(80),
                      ))
                  .toList(),
            ),
            const SizedBox(height: 12),
          ],
          Row(
            children: [
              Icon(Icons.schedule, size: 14, color: cs.onSurfaceVariant),
              const SizedBox(width: 4),
              Text('บันทึกเมื่อ $dateStr',
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: cs.onSurfaceVariant)),
            ],
          ),
        ],
      ),
    );
  }

  // ─── Delete bottom bar ──────────────────────────────────────────────────────
  Widget _buildDeleteBar(BuildContext context) {
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
        child: Builder(
          builder: (ctx) => FilledButton.icon(
            style: FilledButton.styleFrom(
              backgroundColor: Colors.red,
              minimumSize: const Size(double.infinity, 50),
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14)),
            ),
            onPressed: () => _confirmDelete(context),
            icon: const Icon(Icons.delete_outline),
            label: const Text('ลบรายการนี้'),
          ),
        ),
      ),
    );
  }

  void _confirmDelete(BuildContext context) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        icon: const Icon(Icons.delete_outline, color: Colors.red, size: 36),
        title: const Text('ยืนยันการลบ'),
        content: Text(
            'ต้องการลบ "${food.name.isEmpty ? 'อาหารนี้' : food.name}" ใช่ไหม?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('ยกเลิก'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Colors.red),
            onPressed: () {
              Navigator.pop(ctx);
              if (food.id != null) {
                ref.read(foodProvider.notifier).deleteFood(food.id!);
              }
            },
            child: const Text('ลบ'),
          ),
        ],
      ),
    );
  }

  // ─── Helpers ────────────────────────────────────────────────────────────────
  Color _riskColor(String level) {
    switch (level.toLowerCase()) {
      case 'high':
        return Colors.red;
      case 'medium':
        return Colors.orange;
      case 'low':
        return Colors.green;
      default:
        return Colors.grey;
    }
  }

  Color _scoreColor(int score) {
    if (score >= 70) return Colors.green;
    if (score >= 45) return Colors.orange;
    return Colors.red;
  }

  String _riskLabel(String level) {
    switch (level.toLowerCase()) {
      case 'high':
        return 'เสี่ยงสูง';
      case 'medium':
        return 'ปานกลาง';
      case 'low':
        return 'เสี่ยงต่ำ';
      default:
        return 'ไม่ทราบ';
    }
  }

  IconData _riskIcon(String level) {
    switch (level.toLowerCase()) {
      case 'high':
        return Icons.warning_rounded;
      case 'medium':
        return Icons.info_rounded;
      case 'low':
        return Icons.check_circle_rounded;
      default:
        return Icons.fastfood_rounded;
    }
  }
}

// ─── Ring Painter ─────────────────────────────────────────────────────────────
class _RingPainter extends CustomPainter {
  final double progress;
  final Color color;
  _RingPainter(this.progress, this.color);

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = min(size.width, size.height) / 2 - 6;
    final bgPaint = Paint()
      ..color = color.withAlpha(30)
      ..strokeWidth = 8
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;
    final fgPaint = Paint()
      ..color = color
      ..strokeWidth = 8
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;
    canvas.drawCircle(center, radius, bgPaint);
    canvas.drawArc(
      Rect.fromCircle(center: center, radius: radius),
      -pi / 2,
      2 * pi * progress,
      false,
      fgPaint,
    );
  }

  @override
  bool shouldRepaint(_RingPainter old) =>
      old.progress != progress || old.color != color;
}
