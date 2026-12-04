import 'package:flutter/material.dart';
import '../theme/app_colors.dart';
import '../theme/app_dimensions.dart';
import '../theme/app_text_styles.dart';

/// Judul section + tautan "Lihat semua" di kanan.
///
/// Tinggi baris 48 (area sentuh minimal). Judul berada di tengah vertikal,
/// sehingga ruang kosong 13px di atas dan bawah teks sudah menjadi jarak
/// header-ke-konten (±12px): pemanggil tidak perlu menambah SizedBox.
class SectionHeader extends StatelessWidget {
  const SectionHeader({
    super.key,
    required this.title,
    this.onSeeAll,
    this.showSeeAll = true,
  });

  final String title;
  final VoidCallback? onSeeAll;
  final bool showSeeAll;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.screenH),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: AppTouchTarget.min),
        child: Row(
          children: [
            Expanded(
              child: Text(
                title,
                style: AppTextStyles.titleMedium,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            if (showSeeAll)
              GestureDetector(
                onTap: onSeeAll,
                behavior: HitTestBehavior.opaque,
                child: Container(
                  constraints: const BoxConstraints(
                    minHeight: AppTouchTarget.min,
                    minWidth: AppTouchTarget.min,
                  ),
                  padding: const EdgeInsets.only(left: AppSpacing.md),
                  alignment: Alignment.centerRight,
                  child: Text(
                    'Lihat semua',
                    style: AppTextStyles.caption.copyWith(
                      color: AppColors.primaryMuted,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
