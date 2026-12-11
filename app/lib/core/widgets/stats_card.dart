import 'package:flutter/material.dart';
import '../theme/app_colors.dart';
import '../theme/app_dimensions.dart';
import '../theme/app_text_styles.dart';

/// Kotak statistik 3 kolom: angka + label, serasi dengan kartu Droptix.
class StatsCard extends StatelessWidget {
  const StatsCard({
    super.key,
    required this.stats,
    this.padding = const EdgeInsets.symmetric(horizontal: AppSpacing.screenH),
  });

  final List<StatItem> stats;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: padding,
      child: Container(
        decoration: BoxDecoration(
          gradient: AppColors.cardGradient,
          border: Border.all(color: AppColors.hairline, width: 1),
          borderRadius: BorderRadius.circular(AppRadius.lg),
        ),
        child: IntrinsicHeight(
          child: Row(
            children: stats
                .asMap()
                .entries
                .map((e) => [
                      Expanded(child: _StatColumn(item: e.value)),
                      if (e.key < stats.length - 1)
                        const VerticalDivider(
                          color: AppColors.hairline,
                          width: 1,
                          thickness: 1,
                          indent: 14,
                          endIndent: 14,
                        ),
                    ])
                .expand((e) => e)
                .toList(),
          ),
        ),
      ),
    );
  }
}

class StatItem {
  const StatItem({
    required this.value,
    required this.label,
    this.highlight = false,
  });
  final String value;
  final String label;
  final bool highlight;
}

class _StatColumn extends StatelessWidget {
  const _StatColumn({required this.item});
  final StatItem item;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(
          vertical: AppSpacing.md + 2, horizontal: AppSpacing.sm),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(
            item.value,
            style: AppTextStyles.titleMedium.copyWith(
              color: item.highlight ? AppColors.primary : AppColors.textPrimary,
              fontWeight: FontWeight.w700,
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          const SizedBox(height: 2),
          Text(
            item.label,
            style: AppTextStyles.caption
                .copyWith(color: AppColors.textSecondary),
            textAlign: TextAlign.center,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    );
  }
}
