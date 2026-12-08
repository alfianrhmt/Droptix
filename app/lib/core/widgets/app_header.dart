import 'package:flutter/material.dart';
import '../theme/app_colors.dart';
import '../theme/app_dimensions.dart';
import '../theme/app_text_styles.dart';
import 'badges.dart';

/// Header statis: wordmark "Droptix" di kiri, pil lokasi & tombol notifikasi di kanan.
/// Semua target interaktif memiliki area sentuh minimal 48x48.
class AppHeader extends StatelessWidget implements PreferredSizeWidget {
  const AppHeader({
    super.key,
    this.city = 'Surabaya',
    this.onLocationTap,
    this.onNotificationTap,
    this.unreadNotificationsCount = 0,
    this.isScrolled = false,
    this.scrollProgress,
  });

  final String city;
  final VoidCallback? onLocationTap;
  final VoidCallback? onNotificationTap;
  final int unreadNotificationsCount;
  final bool isScrolled;
  final double? scrollProgress;

  @override
  Size get preferredSize => const Size.fromHeight(56);

  @override
  Widget build(BuildContext context) {
    // Tombol lonceng 48px berisi ikon 24px: kurangi 12px di kanan agar ikon
    // tetap sejajar dengan margin konten.
    final rightPad = onNotificationTap != null
        ? AppSpacing.screenH - AppSpacing.md
        : AppSpacing.screenH;

    final progress =
        (scrollProgress ?? (isScrolled ? 1.0 : 0.0)).clamp(0.0, 1.0);
    final bgAlpha = (progress * 255).round();
    final borderAlpha = (progress * 18).round();

    return Container(
      decoration: BoxDecoration(
        color: AppColors.bg.withAlpha(bgAlpha),
        border: Border(
          bottom: BorderSide(
            color: Colors.white.withAlpha(borderAlpha),
            width: 1,
          ),
        ),
      ),
      child: SafeArea(
        bottom: false,
        child: SizedBox(
          height: preferredSize.height,
          child: Padding(
            padding: EdgeInsets.only(left: AppSpacing.screenH, right: rightPad),
            child: Row(
          children: [
            // Wordmark bergaya logo brand
            ShaderMask(
              blendMode: BlendMode.srcIn,
              shaderCallback: (bounds) => const LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  Color(0xFFE6FFFD),
                  AppColors.primary,
                  Color(0xFF2DD4BF),
                ],
              ).createShader(bounds),
              child: Text(
                'Droptix',
                style: AppTextStyles.brandLogo,
              ),
            ),
            const SizedBox(width: AppSpacing.md),
            // Pil lokasi: visual 40px, area sentuh 48px
            Expanded(
              child: Align(
                alignment: Alignment.centerRight,
                child: GestureDetector(
                  onTap: onLocationTap,
                  behavior: HitTestBehavior.opaque,
                  child: SizedBox(
                    height: AppTouchTarget.min,
                    child: Center(
                      child: Container(
                        height: 40,
                        padding: const EdgeInsets.symmetric(horizontal: 12),
                        decoration: BoxDecoration(
                          gradient: AppColors.cardGradient,
                          borderRadius: BorderRadius.circular(AppRadius.full),
                          border: Border.all(color: AppColors.hairline),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(Icons.location_on_rounded,
                                color: AppColors.primary, size: 16),
                            const SizedBox(width: AppSpacing.xs),
                            Flexible(
                              child: Text(
                                city,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: AppTextStyles.caption.copyWith(
                                  color: AppColors.textPrimary,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                            const SizedBox(width: 2),
                            const Icon(Icons.keyboard_arrow_down_rounded,
                                color: AppColors.textSecondary, size: 16),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
            if (onNotificationTap != null)
              GestureDetector(
                onTap: onNotificationTap,
                behavior: HitTestBehavior.opaque,
                child: SizedBox(
                  width: AppTouchTarget.min,
                  height: AppTouchTarget.min,
                  child: Center(
                    child: Stack(
                      clipBehavior: Clip.none,
                      children: [
                        const Icon(
                          Icons.notifications_none_rounded,
                          color: AppColors.textPrimary,
                          size: 24,
                        ),
                        if (unreadNotificationsCount > 0)
                          Positioned(
                            top: -4,
                            right: -5,
                            child: UnreadBadge(count: unreadNotificationsCount),
                          ),
                      ],
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    ),
    ),
    );
  }
}
