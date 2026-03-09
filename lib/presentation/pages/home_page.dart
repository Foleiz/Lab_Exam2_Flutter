import 'dart:math';

import 'package:auto_route/auto_route.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/app_theme.dart';
import '../../core/services/settings_service.dart';
import '../../domain/entities/food.dart';
import '../../injection_container.dart';
import '../providers/food_state.dart';
import '../providers/providers.dart';
import '../widgets/food_list_item.dart';
import '../router/app_router.dart';

@RoutePage()
class HomePage extends ConsumerStatefulWidget {
  const HomePage({super.key});

  @override
  ConsumerState<HomePage> createState() => _HomePageState();
}

class _HomePageState extends ConsumerState<HomePage> {
  String _searchQuery = '';
  String? _riskFilter; // null = ทั้งหมด
  final _searchCtrl = TextEditingController();

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  void _toggleTheme() {
    final current = themeModeNotifier.value;
    final next = current == ThemeMode.system
        ? ThemeMode.light
        : current == ThemeMode.light
            ? ThemeMode.dark
            : ThemeMode.system;
    themeModeNotifier.value = next;
    getIt<SettingsService>().setThemeMode(
      next == ThemeMode.light ? 1 : next == ThemeMode.dark ? 2 : 0,
    );
  }

  // ─── Helpers ────────────────────────────────────────────────────────────────

  List<Food> _filteredFoods(List<Food> foods) {
    return foods.where((f) {
      final matchSearch = _searchQuery.isEmpty ||
          f.name.toLowerCase().contains(_searchQuery.toLowerCase());
      final matchRisk = _riskFilter == null ||
          f.riskLevel.toLowerCase() == _riskFilter!.toLowerCase();
      return matchSearch && matchRisk;
    }).toList();
  }

  /// นับวันติดต่อกันที่มีการบันทึกอาหาร
  int _computeStreak(List<Food> foods) {
    if (foods.isEmpty) return 0;
    final today = DateTime.now();
    int streak = 0;
    for (int i = 0; ; i++) {
      final day = DateTime(today.year, today.month, today.day - i);
      final has = foods.any((f) =>
          f.createdAt.year == day.year &&
          f.createdAt.month == day.month &&
          f.createdAt.day == day.day);
      if (!has) break;
      streak++;
    }
    return streak;
  }

  /// แคลอรีรวมวันนี้
  int _todayCalories(List<Food> foods) {
    final today = DateTime.now();
    return foods
        .where((f) =>
            f.createdAt.year == today.year &&
            f.createdAt.month == today.month &&
            f.createdAt.day == today.day &&
            f.analysisResult != null)
        .fold(
            0,
            (sum, f) =>
                sum +
                ((f.analysisResult!['calorie_estimate'] as num?)?.toInt() ??
                    0));
  }

  /// แคลอรีรวม 7 วันย้อนหลัง
  List<MapEntry<DateTime, int>> _weeklyCalories(List<Food> foods) {
    final today = DateTime.now();
    return List.generate(7, (i) {
      final day = DateTime(today.year, today.month, today.day - (6 - i));
      final cal = foods
          .where((f) =>
              f.createdAt.year == day.year &&
              f.createdAt.month == day.month &&
              f.createdAt.day == day.day &&
              f.analysisResult != null)
          .fold(
              0,
              (sum, f) =>
                  sum +
                  ((f.analysisResult!['calorie_estimate'] as num?)?.toInt() ??
                      0));
      return MapEntry(day, cal);
    });
  }

  // ─── Build ──────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    ref.listen<FoodState>(foodProvider, (previous, state) {
      if (state is FoodOperationSuccess) {
        ref.read(foodProvider.notifier).loadFoods();
      }
    });

    final state = ref.watch(foodProvider);

    return Scaffold(
      body: CustomScrollView(
        slivers: [
          _buildSliverAppBar(context, state),
          if (state is FoodLoading || state is FoodInitial)
            SliverFillRemaining(child: _buildLoadingState(context))
          else if (state is FoodLoaded)
            ..._buildLoadedContent(context, state.foods)
          else if (state is FoodEmptyState)
            SliverFillRemaining(child: _buildEmptyState(context))
          else if (state is FoodError)
            SliverFillRemaining(
                child: _buildErrorState(context, state.message)),
        ],
      ),
      floatingActionButton: _buildFab(context),
    );
  }

  // ─── Sliver AppBar ─────────────────────────────────────────────────────────

  Widget _buildSliverAppBar(BuildContext context, FoodState state) {
    final cs = Theme.of(context).colorScheme;
    final foods = state is FoodLoaded ? state.foods : <Food>[];
    final streak = _computeStreak(foods);
    final todayCal = _todayCalories(foods);

    return SliverAppBar(
      expandedHeight: 210,
      floating: false,
      pinned: true,
      backgroundColor: cs.primary,
      foregroundColor: Colors.white,
      actions: [
        // 🔥 Streak badge
        if (streak > 0)
          Padding(
            padding: const EdgeInsets.only(right: 2),
            child: Center(
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: Colors.deepOrange.withAlpha(200),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Text('🔥', style: TextStyle(fontSize: 12)),
                    const SizedBox(width: 2),
                    Text('$streak วัน',
                        style: const TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.bold,
                            color: Colors.white)),
                  ],
                ),
              ),
            ),
          ),
        ValueListenableBuilder<ThemeMode>(
          valueListenable: themeModeNotifier,
          builder: (_, mode, child) => IconButton(
            icon: Icon(mode == ThemeMode.light
                ? Icons.light_mode
                : mode == ThemeMode.dark
                    ? Icons.dark_mode
                    : Icons.brightness_auto),
            tooltip: 'เปลี่ยนธีม',
            onPressed: _toggleTheme,
          ),
        ),
        IconButton(
          icon: const Icon(Icons.refresh),
          tooltip: 'รีเฟรช',
          onPressed: () => ref.read(foodProvider.notifier).loadFoods(),
        ),
      ],
      flexibleSpace: FlexibleSpaceBar(
        titlePadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        title: const Text(
          'Dorm Food Analyzer',
          style: TextStyle(
              fontWeight: FontWeight.bold, fontSize: 16, color: Colors.white),
        ),
        background: _buildAppBarBackground(context, cs, foods, todayCal),
      ),
    );
  }

  Widget _buildAppBarBackground(BuildContext context, ColorScheme cs,
      List<Food> foods, int todayCal) {
    final total = foods.length;
    final highCount =
        foods.where((f) => f.riskLevel.toLowerCase() == 'high').length;
    final medCount =
        foods.where((f) => f.riskLevel.toLowerCase() == 'medium').length;
    final lowCount =
        foods.where((f) => f.riskLevel.toLowerCase() == 'low').length;
    const dailyGoal = 2000;
    final calPct = (todayCal / dailyGoal).clamp(0.0, 1.0);

    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [cs.primary, cs.tertiary],
        ),
      ),
      child: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 60),
          child: Row(
            children: [
              // วงแหวน calorie วันนี้
              SizedBox(
                width: 80,
                height: 80,
                child: CustomPaint(
                  painter: _CalRingPainter(calPct, Colors.white),
                  child: Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text('$todayCal',
                            style: const TextStyle(
                                color: Colors.white,
                                fontSize: 13,
                                fontWeight: FontWeight.bold)),
                        const Text('kcal',
                            style: TextStyle(
                                color: Colors.white70, fontSize: 9)),
                        Text('/${dailyGoal.toString()}',
                            style: const TextStyle(
                                color: Colors.white54, fontSize: 8)),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text('$total รายการทั้งหมด',
                        style: const TextStyle(
                            color: Colors.white,
                            fontSize: 18,
                            fontWeight: FontWeight.bold)),
                    const Text('ประวัติการวิเคราะห์อาหาร',
                        style:
                            TextStyle(color: Colors.white70, fontSize: 11)),
                    if (total > 0) ...[
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          _appBarStat(
                              '$highCount', 'เสี่ยงสูง', Colors.red[300]!),
                          const SizedBox(width: 6),
                          _appBarStat(
                              '$medCount', 'ปานกลาง', Colors.orange[300]!),
                          const SizedBox(width: 6),
                          _appBarStat(
                              '$lowCount', 'เสี่ยงต่ำ', Colors.green[300]!),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _appBarStat(String count, String label, Color color) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 6),
        decoration: BoxDecoration(
          color: Colors.white.withAlpha(25),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: Colors.white30),
        ),
        child: Column(
          children: [
            Text(count,
                style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.bold,
                    color: color)),
            Text(label,
                style:
                    const TextStyle(fontSize: 9, color: Colors.white70)),
          ],
        ),
      ),
    );
  }

  // ─── Loaded Content ────────────────────────────────────────────────────────

  List<Widget> _buildLoadedContent(BuildContext context, List<Food> foods) {
    final weekData = _weeklyCalories(foods);
    final filtered = _filteredFoods(foods);
    final analysisData = foods
        .where((f) => f.analysisResult != null)
        .map((f) =>
            (f.analysisResult!['health_score'] as num?)?.toInt() ?? 0)
        .toList();
    final avgScore = analysisData.isEmpty
        ? null
        : (analysisData.reduce((a, b) => a + b) / analysisData.length)
            .round();

    return [
      // กราฟ weekly
      SliverToBoxAdapter(child: _buildWeeklyChart(context, weekData)),
      // Average score card
      if (avgScore != null)
        SliverToBoxAdapter(child: _buildAvgScoreCard(context, avgScore)),
      // Search + filter
      SliverToBoxAdapter(child: _buildSearchAndFilter(context)),
      // รายการอาหาร
      SliverPadding(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 100),
        sliver: filtered.isEmpty
            ? SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.all(32),
                  child: Center(
                    child: Column(
                      children: [
                        Icon(Icons.search_off,
                            size: 48, color: Colors.grey[400]),
                        const SizedBox(height: 12),
                        Text('ไม่พบอาหารที่ค้นหา',
                            style: TextStyle(color: Colors.grey[600])),
                      ],
                    ),
                  ),
                ),
              )
            : SliverList(
                delegate: SliverChildBuilderDelegate(
                  (context, index) => FoodListItem(
                    food: filtered[index],
                    onDelete: (id) =>
                        ref.read(foodProvider.notifier).deleteFood(id),
                    onTap: () => context.router
                        .push(FoodDetailRoute(food: filtered[index])),
                  ),
                  childCount: filtered.length,
                ),
              ),
      ),
    ];
  }

  // ─── Weekly Bar Chart ───────────────────────────────────────────────────────

  Widget _buildWeeklyChart(
      BuildContext context, List<MapEntry<DateTime, int>> weekData) {
    final cs = Theme.of(context).colorScheme;
    final maxCal = weekData.map((e) => e.value).fold(0, max);
    final dayLabels = ['จ', 'อ', 'พ', 'พฤ', 'ศ', 'ส', 'อา'];
    final today = DateTime.now();

    if (maxCal == 0) return const SizedBox.shrink();

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: cs.surface,
          borderRadius: BorderRadius.circular(16),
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
                Icon(Icons.bar_chart, color: cs.primary, size: 18),
                const SizedBox(width: 6),
                Text('แคลอรีรายสัปดาห์ (7 วัน)',
                    style: Theme.of(context)
                        .textTheme
                        .titleSmall
                        ?.copyWith(fontWeight: FontWeight.bold)),
                const Spacer(),
                Text('เป้า 2000 kcal/วัน',
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: cs.onSurfaceVariant, fontSize: 10)),
              ],
            ),
            const SizedBox(height: 16),
            SizedBox(
              height: 110,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: weekData.asMap().entries.map((entry) {
                  final idx = entry.key;
                  final cal = entry.value.value;
                  final date = entry.value.key;
                  final isToday = date.year == today.year &&
                      date.month == today.month &&
                      date.day == today.day;
                  final barH =
                      maxCal > 0 ? (cal / maxCal) * 75.0 : 0.0;
                  final isOver = cal > 2000;
                  final barColor = isToday
                      ? cs.primary
                      : isOver
                          ? Colors.red[300]!
                          : cs.primaryContainer;

                  return Expanded(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        if (cal > 0)
                          Text('$cal',
                              style: TextStyle(
                                  fontSize: 7,
                                  fontWeight: isToday
                                      ? FontWeight.bold
                                      : FontWeight.normal,
                                  color: isToday
                                      ? cs.primary
                                      : cs.onSurfaceVariant)),
                        const SizedBox(height: 2),
                        AnimatedContainer(
                          duration:
                              Duration(milliseconds: 400 + idx * 60),
                          curve: Curves.easeOut,
                          height: barH,
                          margin: const EdgeInsets.symmetric(horizontal: 3),
                          decoration: BoxDecoration(
                            color: barColor,
                            borderRadius: BorderRadius.circular(5),
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          dayLabels[(date.weekday - 1) % 7],
                          style: TextStyle(
                              fontSize: 10,
                              fontWeight: isToday
                                  ? FontWeight.bold
                                  : FontWeight.normal,
                              color: isToday
                                  ? cs.primary
                                  : cs.onSurfaceVariant),
                        ),
                      ],
                    ),
                  );
                }).toList(),
              ),
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                _chartLegend(cs.primary, 'วันนี้'),
                const SizedBox(width: 12),
                _chartLegend(cs.primaryContainer, 'วันอื่น'),
                const SizedBox(width: 12),
                _chartLegend(Colors.red[300]!, 'เกินเป้า'),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _chartLegend(Color color, String label) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
            width: 10,
            height: 10,
            decoration:
                BoxDecoration(color: color, borderRadius: BorderRadius.circular(3))),
        const SizedBox(width: 4),
        Text(label,
            style: const TextStyle(fontSize: 10, color: Colors.grey)),
      ],
    );
  }

  // ─── Search + Filter ────────────────────────────────────────────────────────

  Widget _buildSearchAndFilter(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
      child: Column(
        children: [
          TextField(
            controller: _searchCtrl,
            onChanged: (v) => setState(() => _searchQuery = v),
            decoration: InputDecoration(
              hintText: 'ค้นหาอาหาร...',
              prefixIcon: const Icon(Icons.search, size: 20),
              suffixIcon: _searchQuery.isNotEmpty
                  ? IconButton(
                      icon: const Icon(Icons.clear, size: 18),
                      onPressed: () {
                        _searchCtrl.clear();
                        setState(() => _searchQuery = '');
                      },
                    )
                  : null,
              border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12)),
              filled: true,
              fillColor: cs.surfaceContainerLow,
              contentPadding:
                  const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              isDense: true,
            ),
          ),
          const SizedBox(height: 8),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                _filterChip(context, null, 'ทั้งหมด', Icons.list),
                const SizedBox(width: 6),
                _filterChip(
                    context, 'Low', 'เสี่ยงต่ำ', Icons.check_circle,
                    Colors.green),
                const SizedBox(width: 6),
                _filterChip(
                    context, 'Medium', 'ปานกลาง', Icons.info,
                    Colors.orange),
                const SizedBox(width: 6),
                _filterChip(
                    context, 'High', 'เสี่ยงสูง', Icons.warning,
                    Colors.red),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _filterChip(BuildContext context, String? value, String label,
      IconData icon,
      [Color? color]) {
    final isSelected = _riskFilter == value;
    final cs = Theme.of(context).colorScheme;
    final chipColor = color ?? cs.primary;

    return FilterChip(
      label: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon,
              size: 14,
              color: isSelected ? Colors.white : chipColor),
          const SizedBox(width: 4),
          Text(label,
              style: TextStyle(
                  fontSize: 12,
                  color: isSelected ? Colors.white : null)),
        ],
      ),
      selected: isSelected,
      onSelected: (_) => setState(() => _riskFilter = value),
      backgroundColor: cs.surfaceContainerLow,
      selectedColor: chipColor,
      showCheckmark: false,
      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 0),
    );
  }

  // ─── Avg Score Card ─────────────────────────────────────────────────────────

  Widget _buildAvgScoreCard(BuildContext context, int score) {
    final cs = Theme.of(context).colorScheme;
    final color = score >= 70
        ? Colors.green
        : score >= 45
            ? Colors.orange
            : Colors.red;

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 0),
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: [color.withAlpha(20), cs.surfaceContainerLow],
          ),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: color.withAlpha(60)),
        ),
        child: Row(
          children: [
            Container(
              width: 52,
              height: 52,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: color.withAlpha(30),
                border: Border.all(color: color, width: 2),
              ),
              child: Center(
                child: Text('$score',
                    style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                        color: color)),
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('คะแนนสุขภาพเฉลี่ย',
                      style: Theme.of(context)
                          .textTheme
                          .labelMedium
                          ?.copyWith(
                              color: color,
                              fontWeight: FontWeight.bold)),
                  const SizedBox(height: 2),
                  Text(
                      score >= 70
                          ? 'อาหารที่บันทึกมีคุณภาพดี'
                          : score >= 45
                              ? 'ควรระวังอาหารที่มีความเสี่ยงสูง'
                              : 'ควรปรับปรุงการเลือกอาหาร',
                      style: Theme.of(context)
                          .textTheme
                          .bodySmall
                          ?.copyWith(color: cs.onSurfaceVariant)),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ─── Empty State ───────────────────────────────────────────────────────────

  Widget _buildEmptyState(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              padding: const EdgeInsets.all(32),
              decoration: BoxDecoration(
                gradient: LinearGradient(colors: [
                  cs.primaryContainer.withAlpha(100),
                  cs.secondaryContainer.withAlpha(80),
                ]),
                shape: BoxShape.circle,
              ),
              child:
                  Icon(Icons.restaurant_menu, size: 72, color: cs.primary),
            ),
            const SizedBox(height: 28),
            Text('ยังไม่มีประวัติอาหาร',
                style: Theme.of(context)
                    .textTheme
                    .titleLarge
                    ?.copyWith(fontWeight: FontWeight.bold)),
            const SizedBox(height: 10),
            Text(
              'ถ่ายรูปอาหารและให้ AI วิเคราะห์\nสารอาหารและความเสี่ยงต่อสุขภาพ',
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  color: Colors.grey[600], height: 1.5),
            ),
            const SizedBox(height: 32),
            FilledButton.icon(
              onPressed: () => context.router.push(const AddFoodRoute()),
              icon: const Icon(Icons.add_a_photo_outlined),
              label: const Text('วิเคราะห์อาหารแรก'),
              style: FilledButton.styleFrom(
                minimumSize: const Size(220, 52),
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14)),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ─── Loading State ─────────────────────────────────────────────────────────

  Widget _buildLoadingState(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          SizedBox(
            width: 56,
            height: 56,
            child: CircularProgressIndicator(
              strokeWidth: 3,
              color: cs.primary,
            ),
          ),
          const SizedBox(height: 20),
          Text(
            'กำลังโหลดข้อมูล...',
            style: Theme.of(context)
                .textTheme
                .titleMedium
                ?.copyWith(color: cs.onSurfaceVariant),
          ),
          const SizedBox(height: 6),
          Text(
            'อ่านข้อมูลอาหารจากฐานข้อมูล',
            style: Theme.of(context)
                .textTheme
                .bodySmall
                ?.copyWith(color: cs.onSurfaceVariant.withAlpha(150)),
          ),
        ],
      ),
    );
  }

  // ─── Error State ───────────────────────────────────────────────────────────

  Widget _buildErrorState(BuildContext context, String message) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.error_outline, size: 64, color: Colors.red[400]),
            const SizedBox(height: 16),
            Text('เกิดข้อผิดพลาด',
                style: Theme.of(context)
                    .textTheme
                    .titleLarge
                    ?.copyWith(fontWeight: FontWeight.bold)),
            const SizedBox(height: 8),
            Text(message,
                textAlign: TextAlign.center,
                style: Theme.of(context)
                    .textTheme
                    .bodyMedium
                    ?.copyWith(color: Colors.grey[600])),
            const SizedBox(height: 24),
            FilledButton.icon(
              onPressed: () =>
                  ref.read(foodProvider.notifier).loadFoods(),
              icon: const Icon(Icons.refresh),
              label: const Text('ลองใหม่'),
            ),
          ],
        ),
      ),
    );
  }

  // ─── FAB ──────────────────────────────────────────────────────────────────

  Widget _buildFab(BuildContext context) {
    return FloatingActionButton.extended(
      onPressed: () => context.router.push(const AddFoodRoute()),
      icon: const Icon(Icons.add_a_photo_outlined),
      label: const Text('วิเคราะห์อาหาร'),
    );
  }
}

// ─── Calorie Ring Painter ──────────────────────────────────────────────────────

class _CalRingPainter extends CustomPainter {
  final double progress;
  final Color color;
  _CalRingPainter(this.progress, this.color);

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = min(size.width, size.height) / 2 - 5;
    final bg = Paint()
      ..color = color.withAlpha(50)
      ..strokeWidth = 6
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;
    final fg = Paint()
      ..color = progress >= 1.0 ? Colors.red[300]! : color
      ..strokeWidth = 6
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;
    canvas.drawCircle(center, radius, bg);
    canvas.drawArc(
      Rect.fromCircle(center: center, radius: radius),
      -pi / 2,
      2 * pi * progress.clamp(0.0, 1.0),
      false,
      fg,
    );
  }

  @override
  bool shouldRepaint(_CalRingPainter old) =>
      old.progress != progress || old.color != color;
}
