import 'package:auto_route/auto_route.dart';
import 'package:flutter/material.dart';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'dart:convert';
import 'dart:math' as math;
import 'package:dio/dio.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path_provider/path_provider.dart';
import 'package:path/path.dart' as p;
import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';
import 'package:google_mlkit_image_labeling/google_mlkit_image_labeling.dart';

import '../../domain/entities/food.dart';
import '../../injection_container.dart';
import '../providers/food_state.dart';
import '../providers/providers.dart';

@RoutePage()
class AddFoodPage extends ConsumerStatefulWidget {
  const AddFoodPage({super.key});

  @override
  ConsumerState<AddFoodPage> createState() => AddFoodPageState();
}

class AddFoodPageState extends ConsumerState<AddFoodPage>
    with SingleTickerProviderStateMixin {
  XFile? _pickedImage;
  Uint8List? _imageData;
  String? _imageDataUri;
  String? _detectedText;
  List<String> _detectedLabels = const []; // ML Kit Image Labeling results
  String? _savedImagePath; // persistent file path saved to documents dir

  final _formKey = GlobalKey<FormState>();
  final _foodNameController = TextEditingController();

  // Quick chips
  String? _selectedChip;
  final _quickFoods = const [
    'กะเพรา', 'ส้มตำ', 'ก๋วยเตี๊ยว', 'ข้าวมันไก่',
    'ผัดไทย', 'หมูแดง', 'ต้มยำ', 'แกงเขียวหวาน',
    'ข้าวผัด', 'ลาบ',
  ];


  // Inline results
  Map<String, dynamic>? _analysisResult;

  // Auto-identify state
  bool _isIdentifying = false;

  late AnimationController _pulseController;
  late Animation<double> _pulseAnimation;

  @override
  void initState() {
    super.initState();
    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 2),
    )..repeat(reverse: true);
    _pulseAnimation =
        Tween<double>(begin: 0.95, end: 1.05).animate(_pulseController);
  }

  @override
  void dispose() {
    _pulseController.dispose();
    _foodNameController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;

    // Listen for state changes
    ref.listen<FoodState>(foodProvider, (previous, state) {
      if (state is FoodOperationSuccess) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Row(children: [
              const Icon(Icons.check_circle, color: Colors.white),
              const SizedBox(width: 8),
              Text(state.message),
            ]),
            backgroundColor: Colors.green,
          ),
        );
        context.router.pop();
      } else if (state is FoodError) {
        if (state.message.contains('ไม่มี API Key')) {
          showDialog(
            context: context,
            builder: (ctx) => AlertDialog(
              icon: const Icon(Icons.key_off, color: Colors.red, size: 40),
              title: const Text('ไม่มี API Key'),
              content: const Text(
                'ยังไม่ได้ตั้งค่า API Key\n\n'
                'เปิดไฟล์ .env แล้วเพิ่ม:\n'
                'GEMINI_API_KEYS=...\n'
                'OPENAI_API_KEYS=...\n\n'
                'จากนั้นรีสตาร์ทแอป',
              ),
              actions: [
                FilledButton(
                  onPressed: () => Navigator.of(ctx).pop(),
                  child: const Text('รับทราบ'),
                ),
              ],
            ),
          );
        } else if (state.message.contains('Rate limit')) {
          showDialog(
            context: context,
            builder: (ctx) => AlertDialog(
              icon: const Icon(Icons.speed, color: Colors.orange, size: 40),
              title: const Text('จำกัดการใช้งาน API'),
              content: const Text(
                'ระบบถูกจำกัดการใช้งานชั่วคราว\nโปรดลองอีกครั้งหรือตรวจสอบโควต้า API',
              ),
              actions: [
                TextButton(
                    onPressed: () => Navigator.of(ctx).pop(),
                    child: const Text('ปิด')),
                FilledButton(
                  onPressed: () {
                    Navigator.of(ctx).pop();
                    _analyzeFood();
                  },
                  child: const Text('ลองใหม่'),
                ),
              ],
            ),
          );
        } else {
          ScaffoldMessenger.of(context).showSnackBar(SnackBar(
            content: Text('เกิดข้อผิดพลาด: ${state.message}'),
            backgroundColor: cs.error,
          ));
        }
        // Restore home page state — ไม่ให้ FoodError ค้างอยู่ใน global state
        Future.microtask(
            () => ref.read(foodProvider.notifier).loadFoods());
      } else if (state is FoodAnalysisLoaded) {
        setState(() => _analysisResult = state.analysisResult);
      } else if (state is FoodOffline) {
        setState(() => _analysisResult = state.analysisResult);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: const Row(children: [
              Icon(Icons.wifi_off, color: Colors.white, size: 18),
              SizedBox(width: 10),
              Expanded(
                child: Text(
                  'โหมดออฟไลน์ — AI ไม่สามารถเชื่อมต่อได้\nผลที่แสดงเป็นข้อมูลจาก ML Kit เท่านั้น',
                  style: TextStyle(fontSize: 13),
                ),
              ),
            ]),
            backgroundColor: Colors.blueGrey[700],
            duration: const Duration(seconds: 5),
          ),
        );
        Future.microtask(() => ref.read(foodProvider.notifier).loadFoods());
      }
    });

    return Scaffold(
      backgroundColor: cs.surface,
      body: CustomScrollView(
        slivers: [
          _buildSliverAppBar(context),
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Form(
                key: _formKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _buildImageSection(context),
                    const SizedBox(height: 20),
                    _buildFoodNameField(context),
                    const SizedBox(height: 12),
                    _buildQuickChips(context),
                    if (_detectedText != null) ...[
                      const SizedBox(height: 12),
                      _buildOcrResult(context),
                    ],
                    if (_detectedLabels.isNotEmpty) ...[
                      const SizedBox(height: 12),
                      _buildImageLabelsResult(context),
                    ],
                    const SizedBox(height: 16),
                    _buildAnalyzeButton(context),
                    const SizedBox(height: 20),
                    // Inline results appear here after analysis
                    AnimatedSwitcher(
                      duration: const Duration(milliseconds: 500),
                      transitionBuilder: (child, anim) => FadeTransition(
                        opacity: anim,
                        child: SlideTransition(
                          position: Tween<Offset>(
                            begin: const Offset(0, 0.15),
                            end: Offset.zero,
                          ).animate(anim),
                          child: child,
                        ),
                      ),
                      child: _analysisResult != null
                          ? _buildInlineResults(context, _analysisResult!)
                          : _buildTipsCard(context),
                    ),
                    const SizedBox(height: 32),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ─── Sliver AppBar ─────────────────────────────────────────────────────────
  Widget _buildSliverAppBar(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return SliverAppBar(
      expandedHeight: 110,
      floating: false,
      pinned: true,
      backgroundColor: cs.primaryContainer,
      flexibleSpace: FlexibleSpaceBar(
        title: const Text(
          'วิเคราะห์อาหาร',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
        background: Container(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [cs.primary, cs.primaryContainer],
            ),
          ),
          child: const Align(
            alignment: Alignment(0.85, 0),
            child: Icon(Icons.restaurant, size: 56, color: Colors.white24),
          ),
        ),
      ),
    );
  }

  // ─── Image Picker Section ──────────────────────────────────────────────────
  Widget _buildImageSection(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return GestureDetector(
      onTap: _pickImage,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 300),
        height: 200,
        width: double.infinity,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(20),
          gradient: _pickedImage == null
              ? LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [
                    cs.primaryContainer.withAlpha(180),
                    cs.secondaryContainer.withAlpha(180),
                  ],
                )
              : null,
          boxShadow: [
            BoxShadow(
              color: cs.primary.withAlpha(40),
              blurRadius: 16,
              offset: const Offset(0, 6),
            ),
          ],
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(20),
          child: _pickedImage != null
              ? Stack(
                  fit: StackFit.expand,
                  children: [
                    _buildImageWidget(),
                    Positioned(
                      bottom: 0,
                      left: 0,
                      right: 0,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                            vertical: 8, horizontal: 16),
                        decoration: const BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            colors: [Colors.transparent, Colors.black54],
                          ),
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(Icons.edit, color: Colors.white, size: 14),
                            const SizedBox(width: 4),
                            Flexible(
                              child: Text(
                                'เปลี่ยนรูป',
                                style: const TextStyle(
                                    color: Colors.white, fontSize: 11),
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                )
              : ScaleTransition(
                  scale: _pulseAnimation,
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Icons.add_a_photo_outlined,
                          size: 52, color: cs.primary),
                      const SizedBox(height: 10),
                      Text('แตะเพื่อถ่ายรูปอาหาร',
                          style: TextStyle(
                              color: cs.primary,
                              fontWeight: FontWeight.w600)),
                      const SizedBox(height: 4),
                      Text('รองรับ JPG, PNG',
                          style: TextStyle(
                              color: cs.onSurfaceVariant, fontSize: 12)),
                    ],
                  ),
                ),
        ),
      ),
    );
  }

  // ─── Food Name Field ───────────────────────────────────────────────────────
  Widget _buildFoodNameField(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return TextFormField(
      controller: _foodNameController,
      autovalidateMode: AutovalidateMode.onUserInteraction,
      decoration: InputDecoration(
        labelText: 'ชื่ออาหาร',
        hintText: 'เช่น ข้าวผัด, ส้มตำ, ต้มยำกุ้ง',
        prefixIcon: const Icon(Icons.fastfood_outlined),
        suffixIcon: _pickedImage == null
            ? null
            : _isIdentifying
                ? Padding(
                    padding: const EdgeInsets.all(12),
                    child: SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(
                          strokeWidth: 2, color: cs.primary),
                    ),
                  )
                : Tooltip(
                    message: 'ระบุชื่ออาหารอัตโนมัติ',
                    child: IconButton(
                      icon: Icon(Icons.auto_awesome, color: cs.primary),
                      onPressed: _identifyFoodName,
                    ),
                  ),
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
        filled: true,
        fillColor: cs.surfaceContainerLow,
      ),
      validator: (value) {
        if (value == null || value.trim().isEmpty) return null; // ช่องนี้ optional
        if (value.trim().length < 2) return 'ชื่ออาหารต้องมีอย่างน้อย 2 ตัวอักษร';
        if (value.trim().length > 100) return 'ชื่ออาหารต้องไม่เกิน 100 ตัวอักษร';
        return null;
      },
      textInputAction: TextInputAction.done,
      onChanged: (v) {
        if (_selectedChip != null && v != _selectedChip) {
          setState(() => _selectedChip = null);
        }
      },
    );
  }

  // ─── Quick Chips ───────────────────────────────────────────────────────────
  Widget _buildQuickChips(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('เลือกอาหารด่วน',
            style: Theme.of(context)
                .textTheme
                .labelMedium
                ?.copyWith(color: cs.onSurfaceVariant)),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 6,
          children: _quickFoods.map((food) {
            final selected = _selectedChip == food;
            return FilterChip(
              label: Text(food,
                  style: TextStyle(
                      fontSize: 12,
                      color: selected ? cs.onPrimary : cs.onSurface)),
              selected: selected,
              selectedColor: cs.primary,
              checkmarkColor: cs.onPrimary,
              backgroundColor: cs.surfaceContainerLow,
              side: BorderSide(
                color: selected ? cs.primary : cs.outlineVariant,
              ),
              onSelected: (val) {
                setState(() {
                  _selectedChip = val ? food : null;
                  if (val) _foodNameController.text = food;
                });
              },
            );
          }).toList(),
        ),
      ],
    );
  }


  // ─── OCR Result ────────────────────────────────────────────────────────────
  Widget _buildOcrResult(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [
            cs.secondaryContainer.withAlpha(80),
            cs.surfaceContainerLow,
          ],
        ),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: cs.secondary.withAlpha(60)),
      ),
      padding: const EdgeInsets.all(14),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: cs.secondary.withAlpha(30),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(Icons.text_snippet_outlined,
                color: cs.secondary, size: 18),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('ข้อความจากภาพ (OCR)',
                    style: Theme.of(context).textTheme.labelMedium?.copyWith(
                        fontWeight: FontWeight.bold, color: cs.secondary)),
                const SizedBox(height: 4),
                Text(_detectedText!,
                    maxLines: 3,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context)
                        .textTheme
                        .bodySmall
                        ?.copyWith(color: cs.onSurfaceVariant, height: 1.4)),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ─── ML Kit Image Labels Result ────────────────────────────────────────────
  Widget _buildImageLabelsResult(BuildContext context) {
    final cs = Theme.of(context).colorScheme;

    // map label → icon
    IconData _labelIcon(String label) {
      final l = label.toLowerCase();
      if (l.contains('food') || l.contains('cuisine') || l.contains('dish')) {
        return Icons.restaurant;
      }
      if (l.contains('fruit') || l.contains('vegetable')) return Icons.eco;
      if (l.contains('drink') || l.contains('beverage')) return Icons.local_drink;
      if (l.contains('meat') || l.contains('chicken') || l.contains('pork')) {
        return Icons.set_meal;
      }
      if (l.contains('rice') || l.contains('bread') || l.contains('noodle')) {
        return Icons.rice_bowl;
      }
      return Icons.local_offer_outlined;
    }

    final labelColors = [
      cs.primary,
      cs.secondary,
      cs.tertiary,
      Colors.teal,
      Colors.deepPurple,
      Colors.indigo,
    ];

    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            cs.primaryContainer.withAlpha(60),
            cs.surfaceContainerLow,
          ],
        ),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: cs.primary.withAlpha(50)),
      ),
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(7),
                decoration: BoxDecoration(
                  color: cs.primary.withAlpha(25),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(Icons.auto_awesome,
                    color: cs.primary, size: 16),
              ),
              const SizedBox(width: 10),
              Text('ML Kit ตรวจพบ',
                  style: Theme.of(context).textTheme.labelMedium?.copyWith(
                      fontWeight: FontWeight.bold, color: cs.primary)),
              const Spacer(),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: cs.primary.withAlpha(20),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text('${_detectedLabels.length} รายการ',
                    style: TextStyle(
                        fontSize: 10,
                        color: cs.primary,
                        fontWeight: FontWeight.w600)),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: _detectedLabels.asMap().entries.map((entry) {
              final idx = entry.key;
              final label = entry.value;
              final color = labelColors[idx % labelColors.length];
              return Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                decoration: BoxDecoration(
                  color: color.withAlpha(18),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: color.withAlpha(80)),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(_labelIcon(label), size: 13, color: color),
                    const SizedBox(width: 5),
                    Text(label,
                        style: TextStyle(
                            fontSize: 12,
                            color: color,
                            fontWeight: FontWeight.w600)),
                  ],
                ),
              );
            }).toList(),
          ),
        ],
      ),
    );
  }

  // ─── Analyze Button ────────────────────────────────────────────────────────
  Widget _buildAnalyzeButton(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final state = ref.watch(foodProvider);
    final isLoading = state is FoodLoading;
    return AnimatedContainer(
      duration: const Duration(milliseconds: 200),
      width: double.infinity,
      height: 54,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(16),
        gradient: isLoading
            ? null
            : LinearGradient(
                colors: [cs.primary, cs.tertiary],
                begin: Alignment.centerLeft,
                end: Alignment.centerRight,
              ),
        color: isLoading ? cs.surfaceContainerHighest : null,
        boxShadow: isLoading
            ? null
            : [
                BoxShadow(
                  color: cs.primary.withAlpha(80),
                  blurRadius: 12,
                  offset: const Offset(0, 4),
                )
              ],
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: isLoading ? null : _analyzeFood,
          child: Center(
            child: isLoading
                ? Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(
                            strokeWidth: 2, color: cs.primary),
                      ),
                      const SizedBox(width: 12),
                      Text('กำลังวิเคราะห์...',
                          style: TextStyle(
                              color: cs.primary,
                              fontWeight: FontWeight.bold)),
                    ],
                  )
                : const Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.psychology, color: Colors.white),
                      SizedBox(width: 10),
                      Text('วิเคราะห์ด้วย AI',
                          style: TextStyle(
                              color: Colors.white,
                              fontSize: 16,
                              fontWeight: FontWeight.bold)),
                    ],
                  ),
          ),
        ),
      ),
    );
  }

  // ─── Tips Card (shown before analysis) ────────────────────────────────────
  Widget _buildTipsCard(BuildContext context) {
    return Card(
      key: const ValueKey('tips'),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      color: Theme.of(context)
          .colorScheme
          .secondaryContainer
          .withAlpha(120),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(children: [
              const Text('💡', style: TextStyle(fontSize: 16)),
              const SizedBox(width: 6),
              Text('เคล็ดลับ',
                  style: Theme.of(context)
                      .textTheme
                      .labelLarge
                      ?.copyWith(fontWeight: FontWeight.bold)),
            ]),
            const SizedBox(height: 8),
            _tip('ถ่ายรูปให้เห็นอาหารชัดเจน ไม่มีแสงจ้า'),
            _tip('ML Kit จะตรวจจับประเภทอาหารจากรูปให้อัตโนมัติ'),
            _tip('ผลวิเคราะห์จะบันทึกลงประวัติอาหาร'),
          ],
        ),
      ),
    );
  }

  Widget _tip(String text) {
    return Padding(
      padding: const EdgeInsets.only(top: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('• ', style: TextStyle(fontSize: 12)),
          Expanded(child: Text(text, style: const TextStyle(fontSize: 12))),
        ],
      ),
    );
  }

  // ─── Inline Results (shown after analysis) ────────────────────────────────
  Widget _buildInlineResults(
      BuildContext context, Map<String, dynamic> result) {
    final cs = Theme.of(context).colorScheme;
    final isOffline = result['is_offline'] == true;
    final risk = (result['risk_level'] ?? 'Low') as String;
    final healthScore = (result['health_score'] as num?)?.toInt() ?? 50;
    final calories = (result['calorie_estimate'] as num?)?.toInt() ?? 0;
    final protein = (result['protein_g'] as num?)?.toInt() ?? 0;
    final fat = (result['fat_g'] as num?)?.toInt() ?? 0;
    final carbs = (result['carbs_g'] as num?)?.toInt() ?? 0;
    final sodium = (result['sodium_mg'] as num?)?.toInt() ?? 0;
    final pctCal = (result['daily_pct_calories'] as num?)?.toInt() ?? 0;
    final pctPro = (result['daily_pct_protein'] as num?)?.toInt() ?? 0;
    final pctFat = (result['daily_pct_fat'] as num?)?.toInt() ?? 0;
    final pctSod = (result['daily_pct_sodium'] as num?)?.toInt() ?? 0;
    final risks = (result['health_risks'] as List?)
            ?.map((e) => e.toString())
            .toList() ??
        [];
    final recommendation =
        (result['recommendation'] ?? 'ไม่มีข้อมูล').toString();

    final riskColor = risk.toLowerCase() == 'high'
        ? Colors.red
        : risk.toLowerCase() == 'medium'
            ? Colors.orange
            : Colors.green;

    final scoreColor = healthScore >= 70
        ? Colors.green
        : healthScore >= 45
            ? Colors.orange
            : Colors.red;

    return Column(
      key: const ValueKey('results'),
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // ── Offline banner ──────────────────────────────────────────────────
        if (isOffline)
          Container(
            margin: const EdgeInsets.only(bottom: 12),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: BoxDecoration(
              color: Colors.blueGrey.withAlpha(30),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: Colors.blueGrey.withAlpha(100)),
            ),
            child: const Row(
              children: [
                Icon(Icons.wifi_off, color: Colors.blueGrey, size: 18),
                SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'โหมดออฟไลน์ — AI วิเคราะห์ไม่ได้\nข้อมูลโภชนาการด้านล่างไม่ใช่ค่าจริง',
                    style: TextStyle(
                        fontSize: 12,
                        color: Colors.blueGrey,
                        height: 1.4),
                  ),
                ),
              ],
            ),
          ),
        // Header
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: [riskColor.withAlpha(30), riskColor.withAlpha(10)],
            ),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: riskColor.withAlpha(80)),
          ),
          child: Row(
            children: [
              Icon(_riskIcon(risk), color: riskColor, size: 22),
              const SizedBox(width: 8),
              Text('ผลการวิเคราะห์: ${_riskLabel(risk)}',
                  style: TextStyle(
                      fontWeight: FontWeight.bold, color: riskColor)),
              const Spacer(),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: riskColor.withAlpha(30),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(risk,
                    style: TextStyle(
                        fontSize: 12,
                        color: riskColor,
                        fontWeight: FontWeight.bold)),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),

        // Health Score Ring + Nutrition Grid
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _buildHealthScoreRing(context, healthScore, scoreColor),
            const SizedBox(width: 16),
            Expanded(child: _buildNutritionGrid(context, calories, protein, fat, carbs)),
          ],
        ),
        const SizedBox(height: 16),

        // Sodium row
        _buildStatRow(context,
            icon: Icons.water_drop_outlined,
            iconColor: Colors.blue,
            label: 'โซเดียม',
            value: '$sodium mg',
            subLabel: 'ต่อวัน $pctSod%'),
        const SizedBox(height: 16),

        // Daily % bars
        Text('% ที่แนะนำต่อวัน',
            style: Theme.of(context)
                .textTheme
                .titleSmall
                ?.copyWith(fontWeight: FontWeight.bold)),
        const SizedBox(height: 10),
        _buildDailyBar(context, 'แคลอรี่', pctCal, Colors.deepOrange),
        const SizedBox(height: 8),
        _buildDailyBar(context, 'โปรตีน', pctPro, Colors.blue),
        const SizedBox(height: 8),
        _buildDailyBar(context, 'ไขมัน', pctFat, Colors.amber[700]!),
        const SizedBox(height: 8),
        _buildDailyBar(context, 'โซเดียม', pctSod, Colors.red),
        const SizedBox(height: 16),

        // Risk chips
        if (risks.isNotEmpty) ...[
          Text('ความเสี่ยงต่อสุขภาพ',
              style: Theme.of(context)
                  .textTheme
                  .titleSmall
                  ?.copyWith(fontWeight: FontWeight.bold)),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: risks.map((r) {
              return Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                decoration: BoxDecoration(
                  color: riskColor.withAlpha(25),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: riskColor.withAlpha(100)),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.warning_amber_rounded,
                        size: 14, color: riskColor),
                    const SizedBox(width: 4),
                    Flexible(
                      child: Text(r,
                          style: TextStyle(
                              fontSize: 12,
                              color: riskColor,
                              fontWeight: FontWeight.w500)),
                    ),
                  ],
                ),
              );
            }).toList(),
          ),
          const SizedBox(height: 16),
        ],

        // Recommendation card
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: cs.primaryContainer.withAlpha(100),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: cs.primary.withAlpha(60)),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('💡', style: TextStyle(fontSize: 18)),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('คำแนะนำจาก AI',
                        style: Theme.of(context)
                            .textTheme
                            .labelLarge
                            ?.copyWith(fontWeight: FontWeight.bold)),
                    const SizedBox(height: 6),
                    Text(recommendation,
                        style: Theme.of(context)
                            .textTheme
                            .bodySmall
                            ?.copyWith(height: 1.6)),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 20),

        // Save button
        FilledButton.icon(
          onPressed: () {
            final r = _analysisResult!;
            final riskVal = (r['risk_level'] ?? 'Low') as String;
            final calVal = (r['calorie_estimate'] as num?)?.toInt() ?? 0;
            final risksList = (r['health_risks'] as List?)
                    ?.map((e) => e.toString())
                    .toList() ??
                [];
            ref.read(foodProvider.notifier).addFood(
                  _buildFoodEntity(riskVal, calVal, risksList),
                );
          },
          icon: const Icon(Icons.bookmark_add_outlined),
          label: const Text('บันทึกลงประวัติ'),
          style: FilledButton.styleFrom(
            minimumSize: const Size(double.infinity, 52),
            shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14)),
          ),
        ),
        const SizedBox(height: 8),
        OutlinedButton.icon(
          onPressed: () => setState(() => _analysisResult = null),
          icon: const Icon(Icons.refresh),
          label: const Text('วิเคราะห์ใหม่'),
          style: OutlinedButton.styleFrom(
            minimumSize: const Size(double.infinity, 48),
            shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14)),
          ),
        ),
      ],
    );
  }

  // ─── Health Score Ring ─────────────────────────────────────────────────────
  Widget _buildHealthScoreRing(BuildContext context, int score, Color color) {
    return SizedBox(
      width: 120,
      height: 120,
      child: TweenAnimationBuilder<double>(
        tween: Tween(begin: 0, end: score / 100),
        duration: const Duration(milliseconds: 1200),
        curve: Curves.easeOutCubic,
        builder: (context, value, _) {
          return Stack(
            alignment: Alignment.center,
            children: [
              SizedBox(
                width: 110,
                height: 110,
                child: CustomPaint(painter: _RingPainter(value, color)),
              ),
              Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text('${(value * 100).round()}',
                      style: TextStyle(
                          fontSize: 28,
                          fontWeight: FontWeight.bold,
                          color: color)),
                  Text('Health\nScore',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                          fontSize: 10,
                          color: Theme.of(context).colorScheme.onSurfaceVariant,
                          height: 1.2)),
                ],
              ),
            ],
          );
        },
      ),
    );
  }

  // ─── Nutrition Grid ────────────────────────────────────────────────────────
  Widget _buildNutritionGrid(BuildContext context, int cal, int pro, int fat, int carb) {
    return Column(
      children: [
        Row(
          children: [
            Expanded(child: _nutriCard(context, '🔥', '$cal', 'kcal', 'แคลอรี่', Colors.deepOrange)),
            const SizedBox(width: 8),
            Expanded(child: _nutriCard(context, '💪', '$pro', 'g', 'โปรตีน', Colors.blue)),
          ],
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(child: _nutriCard(context, '🧈', '$fat', 'g', 'ไขมัน', Colors.amber[700]!)),
            const SizedBox(width: 8),
            Expanded(child: _nutriCard(context, '🍚', '$carb', 'g', 'คาร์บ', Colors.green)),
          ],
        ),
      ],
    );
  }

  Widget _nutriCard(BuildContext context, String emoji, String value,
      String unit, String label, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 8),
      decoration: BoxDecoration(
        color: color.withAlpha(20),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withAlpha(60)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(emoji, style: const TextStyle(fontSize: 16)),
          const SizedBox(height: 4),
          Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              Flexible(
                child: Text(value,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                        color: color)),
              ),
              const SizedBox(width: 2),
              Text(unit, style: TextStyle(fontSize: 11, color: color)),
            ],
          ),
          Text(label, style: const TextStyle(fontSize: 11, color: Colors.grey)),
        ],
      ),
    );
  }

  // ─── Stat Row (for sodium) ─────────────────────────────────────────────────
  Widget _buildStatRow(
    BuildContext context, {
    required IconData icon,
    required Color iconColor,
    required String label,
    required String value,
    required String subLabel,
  }) {
    final cs = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: cs.surfaceContainerLow,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          Icon(icon, color: iconColor, size: 20),
          const SizedBox(width: 10),
          Text(label, style: const TextStyle(fontWeight: FontWeight.w500)),
          const Spacer(),
          Text(value,
              style: TextStyle(fontWeight: FontWeight.bold, color: iconColor)),
          const SizedBox(width: 8),
          Text(subLabel,
              style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant)),
        ],
      ),
    );
  }

  // ─── Daily % Progress Bar ─────────────────────────────────────────────────
  Widget _buildDailyBar(BuildContext context, String label, int pct, Color color) {
    final clamped = (pct / 100).clamp(0.0, 1.0);
    return Row(
      children: [
        SizedBox(
          width: 60,
          child: Text(label,
              style: const TextStyle(fontSize: 12),
              overflow: TextOverflow.ellipsis),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: TweenAnimationBuilder<double>(
            tween: Tween(begin: 0, end: clamped),
            duration: const Duration(milliseconds: 1000),
            curve: Curves.easeOutCubic,
            builder: (context, value, child) => ClipRRect(
              borderRadius: BorderRadius.circular(4),
              child: LinearProgressIndicator(
                value: value,
                minHeight: 10,
                backgroundColor: color.withAlpha(30),
                valueColor: AlwaysStoppedAnimation(color),
              ),
            ),
          ),
        ),
        const SizedBox(width: 8),
        SizedBox(
          width: 36,
          child: Text('$pct%',
              style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.bold,
                  color: color)),
        ),
      ],
    );
  }

  // ─── Helpers ──────────────────────────────────────────────────────────────
  IconData _riskIcon(String risk) {
    switch (risk.toLowerCase()) {
      case 'high':
        return Icons.warning_rounded;
      case 'medium':
        return Icons.info_rounded;
      default:
        return Icons.check_circle_rounded;
    }
  }

  String _riskLabel(String risk) {
    switch (risk.toLowerCase()) {
      case 'high':
        return 'ความเสี่ยงสูง';
      case 'medium':
        return 'ความเสี่ยงปานกลาง';
      default:
        return 'ความเสี่ยงต่ำ';
    }
  }

  Widget _buildImageWidget() {
    if (kIsWeb) {
      if (_imageDataUri != null) {
        return Image.network(_imageDataUri!, fit: BoxFit.cover,
            errorBuilder: (_, err, stack) {
          if (_imageData != null) {
            return Image.memory(_imageData!, fit: BoxFit.cover);
          }
          return const Icon(Icons.broken_image, size: 48, color: Colors.red);
        });
      }
      if (_imageData != null) {
        return Image.memory(_imageData!, fit: BoxFit.cover);
      }
      return Image.network(_pickedImage!.path, fit: BoxFit.cover);
    }
    if (_imageData != null) {
      return Image.memory(_imageData!, fit: BoxFit.cover);
    }
    return Image.file(File(_pickedImage!.path), fit: BoxFit.cover);
  }

  // ─── Pick Image (camera or gallery) + ML Kit ──────────────────────────────
  Future<void> _pickImage() async {
    final source = await showModalBottomSheet<ImageSource>(
      context: context,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 40, height: 4,
              margin: const EdgeInsets.only(top: 10, bottom: 16),
              decoration: BoxDecoration(
                  color: Colors.grey[300],
                  borderRadius: BorderRadius.circular(2)),
            ),
            ListTile(
              leading: const CircleAvatar(child: Icon(Icons.camera_alt)),
              title: const Text('ถ่ายรูป'),
              onTap: () => Navigator.pop(ctx, ImageSource.camera),
            ),
            ListTile(
              leading: const CircleAvatar(child: Icon(Icons.photo_library)),
              title: const Text('เลือกจากคลัง'),
              onTap: () => Navigator.pop(ctx, ImageSource.gallery),
            ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
    if (source == null) return;

    final picker = ImagePicker();
    final image = await picker.pickImage(source: source, imageQuality: 85);
    if (image == null) return;

    String? savedPath;
    // ── Step 1: Read bytes + build data URI ──────────────────────────────────
    String mime = 'image/jpeg';
    try {
      _imageData = await image.readAsBytes();
      final h = _imageData!.length < 8 ? _imageData!.length : 8;
      final hdr = _imageData!.sublist(0, h);
      if (h >= 4 &&
          hdr[0] == 0x89 &&
          hdr[1] == 0x50 &&
          hdr[2] == 0x4E &&
          hdr[3] == 0x47) {
        mime = 'image/png';
      }
      _imageDataUri = 'data:$mime;base64,${base64Encode(_imageData!)}';
    } catch (e) {
      debugPrint('Image read error: $e');
      _imageData = null;
      _imageDataUri = null;
    }

    // ── Step 2: Save to documents dir ────────────────────────────────────────
    if (!kIsWeb && _imageData != null) {
      try {
        final dir = await getApplicationDocumentsDirectory();
        final imagesDir = Directory(p.join(dir.path, 'food_images'));
        await imagesDir.create(recursive: true);
        final ext = mime == 'image/png' ? 'png' : 'jpg';
        savedPath = p.join(
            imagesDir.path, '${DateTime.now().millisecondsSinceEpoch}.$ext');
        await File(savedPath).writeAsBytes(_imageData!);
      } catch (e) {
        debugPrint('Image save error: $e');
        savedPath = null;
      }
    }

    setState(() {
      _pickedImage = image;
      _savedImagePath = savedPath;
      _analysisResult = null;
      _detectedLabels = const [];
    });

    if (!kIsWeb) {
      final inputImage = InputImage.fromFilePath(image.path);

      // ── ML Kit Text Recognition (OCR) ─────────────────────────────────────
      try {
        final recognizer = TextRecognizer();
        final recognized = await recognizer.processImage(inputImage);
        await recognizer.close();
        if (recognized.text.isNotEmpty && mounted) {
          setState(() => _detectedText = recognized.text);
          ScaffoldMessenger.of(context).showSnackBar(SnackBar(
            content: Text(
                'พบข้อความ: ${recognized.text.split(' ').take(5).join(' ')}...'),
            duration: const Duration(seconds: 2),
          ));
        }
      } catch (e) {
        debugPrint('OCR error: $e');
      }

      // ── ML Kit Image Labeling (on-device food detection) ──────────────────
      try {
        final labeler = ImageLabeler(
          options: ImageLabelerOptions(confidenceThreshold: 0.65),
        );
        final labels = await labeler.processImage(inputImage);
        await labeler.close();
        if (labels.isNotEmpty && mounted) {
          final labelTexts = labels
              .where((l) => l.confidence >= 0.65)
              .map((l) => l.label)
              .take(6)
              .toList();
          if (labelTexts.isNotEmpty) {
            setState(() => _detectedLabels = labelTexts);
          }
        }
      } catch (e) {
        debugPrint('Image labeling error: $e');
      }
    }
  }

  // ─── Auto-identify food name via Gemini ────────────────────────────────────
  Future<void> _identifyFoodName() async {
    if (_imageDataUri == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('กรุณาอัปโหลดรูปก่อน')),
      );
      return;
    }
    setState(() => _isIdentifying = true);
    try {
      final keys = (dotenv.env['GEMINI_API_KEYS'] ?? '')
          .split(',')
          .map((k) => k.trim())
          .where((k) => k.isNotEmpty)
          .toList();
      if (keys.isEmpty) throw Exception('ไม่มี Gemini API Key');

      final base64Data = _imageDataUri!.contains(',')
          ? _imageDataUri!.split(',').last
          : _imageDataUri!;
      final mimeType = _imageDataUri!.startsWith('data:image/png')
          ? 'image/png'
          : 'image/jpeg';

      final dio = getIt<Dio>();
      const url = 'https://generativelanguage.googleapis.com/v1beta/models/gemini-flash-latest:generateContent';
      final body = {
        'contents': [
          {
            'parts': [
              {'inline_data': {'mime_type': mimeType, 'data': base64Data}},
              {'text': 'อาหารในภาพนี้ชื่ออะไร? ตอบเป็นชื่ออาหารภาษาไทยสั้นๆ ไม่เกิน 4 คำ ไม่ต้องอธิบายเพิ่มเติม ตอบแค่ชื่ออาหารเท่านั้น'},
            ]
          }
        ],
        'generationConfig': {'temperature': 0.1, 'maxOutputTokens': 30},
      };
      final opts = Options(headers: {'Content-Type': 'application/json'}, validateStatus: (_) => true);

      // หมุน key ถ้า 429
      String? name;
      for (int i = 0; i < keys.length; i++) {
        final res = await dio.post('$url?key=${keys[i]}', options: opts, data: body);
        if (res.statusCode == 200) {
          final text = (res.data['candidates'] as List?)
              ?.firstOrNull?['content']?['parts']
              ?.firstOrNull?['text'] as String?;
          if (text == null) throw Exception('Gemini error: ตอบกลับผิด format');
          name = text;
          break;
        }
        if (res.statusCode == 429 && i < keys.length - 1) continue;
        if (res.statusCode == 429) {
          // key หมดทุกอัน รอ 5 วิแล้ว retry
          await Future.delayed(const Duration(seconds: 5));
          final retry = await dio.post('$url?key=${keys[0]}', options: opts, data: body);
          if (retry.statusCode == 200) {
            final text2 = (retry.data['candidates'] as List?)
                ?.firstOrNull?['content']?['parts']
                ?.firstOrNull?['text'] as String?;
            if (text2 == null) throw Exception('Gemini error: ตอบกลับผิด format');
            name = text2;
          } else {
            throw Exception('rate limit — ลองอีกครั้งสักครู่');
          }
          break;
        }
        throw Exception('Gemini error (${res.statusCode})');
      }

      if (name != null && mounted) {
        setState(() {
          _foodNameController.text = name!.trim();
          _selectedChip = null;
        });
      }
    } catch (e) {
      if (mounted) {
        final msg = _friendlyIdentifyError(e.toString());
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Row(children: [
              const Icon(Icons.wifi_off, color: Colors.white, size: 18),
              const SizedBox(width: 10),
              Expanded(child: Text(msg)),
            ]),
            backgroundColor: Colors.blueGrey[700],
            duration: const Duration(seconds: 4),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isIdentifying = false);
    }
  }

  /// แปลง exception ดิบเป็นข้อความที่ผู้ใช้เข้าใจได้
  String _friendlyIdentifyError(String raw) {
    if (raw.contains('Failed host lookup') ||
        raw.contains('SocketException') ||
        raw.contains('connection error') ||
        raw.contains('No address associated')) {
      return 'ไม่สามารถเชื่อมต่ออินเทอร์เน็ตได้\nโปรดตรวจสอบ Wi-Fi หรือมือถือแล้วลองใหม่';
    }
    if (raw.contains('rate limit') || raw.contains('ลองอีกครั้งสักครู่')) {
      return 'API ถูกใช้งานหนักเกินไป กรุณารอสักครู่แล้วลองใหม่';
    }
    if (raw.contains('429')) {
      return 'ใช้งาน API เกินโควต้า กรุณารอสักครู่';
    }
    if (raw.contains('401') || raw.contains('403')) {
      return 'API Key ไม่ถูกต้อง กรุณาตรวจสอบไฟล์ .env';
    }
    if (raw.contains('Gemini error')) {
      return 'เซิร์ฟเวอร์ AI ตอบกลับผิดพลาด กรุณาลองใหม่';
    }
    return 'ระบุชื่ออาหารไม่ได้ กรุณาลองใหม่หรือพิมพ์ชื่อด้วยตัวเอง';
  }

  void _analyzeFood() {
    if (_pickedImage == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('กรุณาอัปโหลดรูปก่อนวิเคราะห์')),
      );
      return;
    }
    // ชื่ออาหารเป็น optional — block เฉพาะกรณีพิมพ์ไว้แต่ยังไม่ถูก format
    final nameText = _foodNameController.text.trim();
    if (nameText.isNotEmpty && !(_formKey.currentState?.validate() ?? true)) return;

    final name = _foodNameController.text.trim().isNotEmpty
        ? _foodNameController.text.trim()
        : _detectedLabels.isNotEmpty
            ? _detectedLabels.first
            : _detectedText ?? 'อาหารที่ถ่ายรูป';

    ref.read(foodProvider.notifier).analyzeFood(
          foodName: name,
          ingredients: _detectedLabels, // ML Kit labels ช่วยให้ AI แม่นยำขึ้น
          imageBase64: _imageDataUri,
        );
  }

  /// ใช้ใน Integration Test เท่านั้น — inject ผลวิเคราะห์โดยไม่ต้องใช้รูปจริง
  @visibleForTesting
  void injectAnalysisForTest(Map<String, dynamic> result) {
    setState(() => _analysisResult = result);
  }

  Food _buildFoodEntity(String risk, dynamic calories, List<String> risks) {
    final name = _foodNameController.text.trim().isNotEmpty
        ? _foodNameController.text.trim()
        : _detectedText?.split('\n').first.trim() ?? 'อาหารจากรูป';
    return Food(
      name: name,
      ingredients: risks,
      calorie: calories is int ? calories : int.tryParse('$calories') ?? 0,
      riskLevel: risk,
      createdAt: DateTime.now(),
      imageUrl: _savedImagePath,
      analysisResult: _analysisResult,
    );
  }
}

// ─── Custom Ring Painter ───────────────────────────────────────────────────
class _RingPainter extends CustomPainter {
  final double progress;
  final Color color;

  _RingPainter(this.progress, this.color);

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = (size.width / 2) - 8;
    const strokeWidth = 12.0;

    final trackPaint = Paint()
      ..color = color.withAlpha(40)
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round;
    canvas.drawCircle(center, radius, trackPaint);

    final arcPaint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round;
    canvas.drawArc(
      Rect.fromCircle(center: center, radius: radius),
      -math.pi / 2,
      2 * math.pi * progress,
      false,
      arcPaint,
    );
  }

  @override
  bool shouldRepaint(_RingPainter old) =>
      old.progress != progress || old.color != color;
}
