import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../../domain/entities/food.dart';

class FoodListItem extends StatelessWidget {
  final Food food;
  final Function(int) onDelete;
  final VoidCallback? onTap;

  const FoodListItem({
    super.key,
    required this.food,
    required this.onDelete,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final borderColor = _borderColor(food.riskLevel);
    final cs = Theme.of(context).colorScheme;

    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 300),
        margin: const EdgeInsets.only(bottom: 14),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(20),
          color: cs.surface,
          boxShadow: [
            BoxShadow(
              color: borderColor.withAlpha(40),
              blurRadius: 12,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(20),
          child: Column(
            children: [
              // Colored top strip
              Container(height: 5, color: borderColor),
              Padding(
                padding: const EdgeInsets.all(12),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // ── Image / placeholder ──
                    _buildImageThumbnail(context, borderColor),
                    const SizedBox(width: 12),
                    // ── Content ──
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          // Name + risk badge
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Expanded(
                                child: Text(
                                  food.name.isEmpty ? 'อาหารจากรูป' : food.name,
                                  style: Theme.of(context)
                                      .textTheme
                                      .titleSmall
                                      ?.copyWith(fontWeight: FontWeight.bold),
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                              const SizedBox(width: 6),
                              _riskBadge(context, food.riskLevel, borderColor),
                            ],
                          ),
                          const SizedBox(height: 6),
                          // Calorie + date
                          Row(
                            children: [
                              if (food.analysisResult?['is_offline'] == true) ...[
                                const Icon(Icons.wifi_off,
                                    size: 12, color: Colors.blueGrey),
                                const SizedBox(width: 3),
                                const Text('ออฟไลน์',
                                    style: TextStyle(
                                        fontSize: 11,
                                        color: Colors.blueGrey,
                                        fontWeight: FontWeight.w500)),
                                const SizedBox(width: 10),
                              ] else if (food.calorie != null && food.calorie! > 0) ...[
                                Icon(Icons.local_fire_department,
                                    size: 13, color: Colors.deepOrange[400]),
                                const SizedBox(width: 2),
                                Text('${food.calorie} kcal',
                                    style: TextStyle(
                                        fontSize: 12,
                                        color: Colors.deepOrange[400],
                                        fontWeight: FontWeight.w600)),
                                const SizedBox(width: 10),
                              ],
                              Icon(Icons.schedule,
                                  size: 12, color: Colors.grey[500]),
                              const SizedBox(width: 3),
                              Text(_formatDate(food.createdAt),
                                  style: TextStyle(
                                      fontSize: 11, color: Colors.grey[500])),
                            ],
                          ),
                          // Risk chips
                          if (food.ingredients.isNotEmpty) ...[
                            const SizedBox(height: 6),
                            Wrap(
                              spacing: 4,
                              runSpacing: 4,
                              children: food.ingredients
                                  .take(3)
                                  .map((r) => Container(
                                        padding: const EdgeInsets.symmetric(
                                            horizontal: 7, vertical: 2),
                                        decoration: BoxDecoration(
                                          color:
                                              borderColor.withAlpha(18),
                                          borderRadius:
                                              BorderRadius.circular(6),
                                          border: Border.all(
                                              color:
                                                  borderColor.withAlpha(60)),
                                        ),
                                        child: Text(r,
                                            style: TextStyle(
                                                fontSize: 10,
                                                color: borderColor)),
                                      ))
                                  .toList(),
                            ),
                          ],
                        ],
                      ),
                    ),
                    // ── Delete ──
                    IconButton(
                      icon: Icon(Icons.delete_outline,
                          color: Colors.red[400], size: 20),
                      onPressed: () => _showDeleteDialog(context),
                      splashRadius: 18,
                      padding: EdgeInsets.zero,
                      constraints: const BoxConstraints(),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ─── Image thumbnail (80×80) with Hero animation ──────────────────────────
  Widget _buildImageThumbnail(BuildContext context, Color borderColor) {
    final hasImage = food.imageUrl != null && food.imageUrl!.isNotEmpty;
    final heroTag = 'food_img_${food.id ?? food.createdAt.millisecondsSinceEpoch}';

    return Hero(
      tag: heroTag,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(12),
        child: SizedBox(
          width: 80,
          height: 80,
          child: hasImage && !kIsWeb
              ? Image.file(
                  File(food.imageUrl!),
                  fit: BoxFit.cover,
                  errorBuilder: (_, err, stack) =>
                      _placeholder(context, borderColor),
                )
              : _placeholder(context, borderColor),
        ),
      ),
    );
  }

  Widget _placeholder(BuildContext context, Color borderColor) {
    return Container(
      color: borderColor.withAlpha(20),
      child: Icon(
        _riskIcon(food.riskLevel),
        color: borderColor,
        size: 32,
      ),
    );
  }

  // ─── Risk badge ───────────────────────────────────────────────────────────
  Widget _riskBadge(BuildContext context, String level, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: color.withAlpha(20),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: color.withAlpha(80)),
      ),
      child: Text(
        _riskLabel(level),
        style: TextStyle(
            fontSize: 10, fontWeight: FontWeight.bold, color: color),
      ),
    );
  }

  // ─── Helpers ──────────────────────────────────────────────────────────────
  Color _borderColor(String level) {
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

  String _formatDate(DateTime date) {
    return '${date.day}/${date.month}/${date.year} '
        '${date.hour}:${date.minute.toString().padLeft(2, '0')}';
  }

  void _showDeleteDialog(BuildContext context) {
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
              if (food.id != null) onDelete(food.id!);
              Navigator.pop(ctx);
            },
            child: const Text('ลบ'),
          ),
        ],
      ),
    );
  }
}
