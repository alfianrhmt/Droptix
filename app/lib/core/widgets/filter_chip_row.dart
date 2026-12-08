import 'package:flutter/material.dart';
import '../theme/app_colors.dart';
import '../theme/app_dimensions.dart';
import '../theme/app_text_styles.dart';

/// Data model chip filter.
class FilterChipData {
  const FilterChipData({
    required this.label,
    this.isActive = false,
    this.hasDropdown = true,
    this.onTap,
  });
  final String label;
  final bool isActive;
  final bool hasDropdown;
  final VoidCallback? onTap;
}

/// Chip filter bawaan sesuai DESIGN.md.
List<FilterChipData> defaultFilterChips({
  Set<String> activeLabels = const {},
  void Function(String)? onTap,
}) {
  final labels = ['Tanggal', 'Urutkan', 'Lokasi', 'Jenis', 'Harga'];
  final all = [
    ...labels.map((l) => FilterChipData(
          label: l,
          isActive: activeLabels.contains(l),
          onTap: () => onTap?.call(l),
        )),
    FilterChipData(
      label: 'Tersedia',
      isActive: activeLabels.contains('Tersedia'),
      hasDropdown: false,
      onTap: () => onTap?.call('Tersedia'),
    ),
  ];
  return all;
}

/// Baris chip filter horizontal bergaya gelap Biru-Teal serasi dengan Home.
class FilterChipRow extends StatelessWidget {
  const FilterChipRow({
    super.key,
    required this.chips,
  });

  final List<FilterChipData> chips;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 40,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.screenH),
        itemCount: chips.length,
        separatorBuilder: (_, _) => const SizedBox(width: AppSpacing.sm),
        itemBuilder: (context, i) => _Chip(chip: chips[i]),
      ),
    );
  }
}

class _Chip extends StatelessWidget {
  const _Chip({required this.chip});
  final FilterChipData chip;

  @override
  Widget build(BuildContext context) {
    final active = chip.isActive;
    final fg = active ? AppColors.primary : AppColors.textPrimary.withAlpha(220);

    return GestureDetector(
      onTap: chip.onTap,
      behavior: HitTestBehavior.opaque,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        height: 38,
        padding: EdgeInsets.only(
          left: AppSpacing.md + 2,
          right: chip.hasDropdown ? AppSpacing.sm + 2 : AppSpacing.md + 2,
        ),
        decoration: BoxDecoration(
          color: active
              ? AppColors.primary.withAlpha(32)
              : AppColors.surfaceHigh,
          borderRadius: BorderRadius.circular(AppRadius.full),
          border: Border.all(
            color: active
                ? AppColors.primary.withAlpha(140)
                : AppColors.hairline,
            width: 1,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              chip.label,
              style: AppTextStyles.caption.copyWith(
                fontSize: 12.5,
                fontWeight: active ? FontWeight.w600 : FontWeight.w500,
                color: fg,
              ),
            ),
            if (chip.hasDropdown) ...[
              const SizedBox(width: 2),
              Icon(
                Icons.keyboard_arrow_down_rounded,
                size: 16,
                color: active ? AppColors.primary : AppColors.textSecondary,
              ),
            ],
          ],
        ),
      ),
    );
  }
}
